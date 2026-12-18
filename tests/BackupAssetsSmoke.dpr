program BackupAssetsSmoke;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.IOUtils, System.JSON, System.Zip, System.Hash, System.Types,
  System.Classes, Vcl.Graphics, Domain.Model, Infrastructure.ProfileStore, Services.Backup;

// 2026-11-14：校验备份的可移植性及失败后的内存、磁盘状态。
procedure Check(const Condition: Boolean; const MessageText: string);
begin
  if not Condition then raise Exception.Create(MessageText);
end;

// 2026-11-14：构造资源篡改归档，检验摘要对二进制资源的保护。
procedure MakeBrokenArchive(const Source, Destination: string);
var
  Input, Output: TZipFile;
  Bytes: TBytes;
  Name: string;
begin
  Input := TZipFile.Create;
  Output := TZipFile.Create;
  try
    Input.Open(Source, zmRead);
    Output.Open(Destination, zmWrite);
    for Name in Input.FileNames do
    begin
      Input.Read(Name, Bytes);
      if Name.StartsWith('assets/') then Bytes[0] := Bytes[0] xor $FF;
      Output.Add(Bytes, Name);
    end;
  finally
    Output.Free;
    Input.Free;
  end;
end;

var
  Root, ImagePath, ArchivePath, BrokenPath, OriginalDisk, OldTarget: string;
  Store: TProfileStore;
  Profile, Reloaded: TProfile;
  Service: TBackupService;
  Bitmap: TBitmap;
  Zip: TZipFile;
  Json, Manifest: TJSONObject;
  Bytes: TBytes;
  Rejected: Boolean;
  AssetDirectoryCount: Integer;
  LockedProfile: TFileStream;
begin
  try
    Root := TPath.Combine(TPath.GetTempPath, 'icostart-assets-' + TGUID.NewGuid.ToString);
    TDirectory.CreateDirectory(Root);
    Store := TProfileStore.Create(TPath.Combine(Root, 'profile'));
    Profile := Store.Load;
    Service := TBackupService.Create(Store);
    try
      ImagePath := TPath.Combine(Root, '测试图片.bmp');
      Bitmap := TBitmap.Create;
      try
        Bitmap.SetSize(12, 12);
        Bitmap.Canvas.Brush.Color := $00123456;
        Bitmap.Canvas.FillRect(Rect(0, 0, 12, 12));
        Bitmap.SaveToFile(ImagePath);
      finally
        Bitmap.Free;
      end;
      Profile.CustomBackgroundPath := ImagePath;
      Profile.SkinMode := 'picture';
      Profile.WindowAlpha := 177;
      Profile.Items[0].IconPath := ImagePath;
      Store.Save(Profile);
      ArchivePath := TPath.Combine(Root, 'resources.icostart-backup');
      Service.ExportToFile(ArchivePath, Profile);
      Check(Profile.CustomBackgroundPath = ImagePath, '导出修改了源配置');
      Zip := TZipFile.Create;
      try
        Zip.Open(ArchivePath, zmRead);
        Check(Zip.FileCount = 3, '共享图片资源没有去重');
      finally
        Zip.Free;
      end;
      TFile.Move(ImagePath, ImagePath + '.moved');
      Service.ImportFromFile(ArchivePath, Profile);
      Check(TFile.Exists(Profile.CustomBackgroundPath), '原图移走后恢复失败');
      Check(Profile.CustomBackgroundPath = Profile.Items[0].IconPath, '共享图标引用不一致');
      Check(THashSHA2.GetHashStringFromFile(Profile.CustomBackgroundPath) =
        THashSHA2.GetHashStringFromFile(ImagePath + '.moved'), '恢复资源内容不同');
      Reloaded := Store.Load;
      try
        Check((Reloaded.WindowAlpha = 177) and (Reloaded.SkinMode = 'picture') and
          TFile.Exists(Reloaded.CustomBackgroundPath), '重启后资源或皮肤字段丢失');
      finally
        Reloaded.Free;
      end;
      OriginalDisk := TFile.ReadAllText(TPath.Combine(Store.Root, 'profile.json'));
      OldTarget := Profile.CustomBackgroundPath;
      BrokenPath := TPath.Combine(Root, 'tampered.icostart-backup');
      MakeBrokenArchive(ArchivePath, BrokenPath);
      Rejected := False;
      try
        Service.ImportFromFile(BrokenPath, Profile);
      except
        on E: EBackupValidation do Rejected := True;
      end;
      Check(Rejected, '篡改资源未拒绝');
      Check((Profile.CustomBackgroundPath = OldTarget) and
        (OriginalDisk = TFile.ReadAllText(TPath.Combine(Store.Root, 'profile.json'))), '失败恢复改变了现有配置');

      // 使用正确摘要但无效分类引用，确保业务校验发生在提交之前。
      Zip := TZipFile.Create;
      Json := Profile.ToJson;
      Manifest := TJSONObject.Create;
      try
        TJSONObject(Json.GetValue<TJSONArray>('items').Items[0]).RemovePair('categoryId').Free;
        TJSONObject(Json.GetValue<TJSONArray>('items').Items[0]).AddPair('categoryId', 'missing');
        Bytes := TEncoding.UTF8.GetBytes(Json.ToJSON);
        Manifest.AddPair('format', 'icostart-backup');
        Manifest.AddPair('formatVersion', TJSONNumber.Create(1));
        Manifest.AddPair('profileSha256', THashSHA2.GetHashString(Json.ToJSON));
        Zip.Open(BrokenPath, zmWrite);
        Zip.Add(Bytes, 'profile.json');
        Zip.Add(TEncoding.UTF8.GetBytes(Manifest.ToJSON), 'manifest.json');
      finally
        Manifest.Free;
        Json.Free;
        Zip.Free;
      end;
      Rejected := False;
      try
        Service.ImportFromFile(BrokenPath, Profile);
      except
        on E: EBackupValidation do Rejected := True;
      end;
      Check(Rejected, '业务引用错误未拒绝');
      Check((Profile.CustomBackgroundPath = OldTarget) and
        (OriginalDisk = TFile.ReadAllText(TPath.Combine(Store.Root, 'profile.json'))), '业务校验失败改变了配置');

      // 2026-11-14：制造配置提交失败，确保原文件及内存保留，失败产生的资源目录被移除。
      AssetDirectoryCount := Length(TDirectory.GetDirectories(TPath.Combine(Store.Root, 'assets')));
      // 2026-12-06：保持目标文件打开，令 Windows 拒绝最终替换，独立于临时文件命名。
      LockedProfile := TFileStream.Create(TPath.Combine(Store.Root, 'profile.json'),
        fmOpenRead or fmShareDenyWrite);
      Rejected := False;
      try
        try
          Service.ImportFromFile(ArchivePath, Profile);
        except
          on E: EProfileStoreError do Rejected := True;
        end;
      finally
        LockedProfile.Free;
      end;
      Check(Length(TDirectory.GetFiles(Store.Root, 'profile.json.*.tmp')) = 0, '提交失败遗留临时文件');
      Check(Rejected, '提交失败未上报');
      Check((Profile.CustomBackgroundPath = OldTarget) and
        (OriginalDisk = TFile.ReadAllText(TPath.Combine(Store.Root, 'profile.json'))) and
        (AssetDirectoryCount = Length(TDirectory.GetDirectories(TPath.Combine(Store.Root, 'assets')))),
        '提交失败破坏现有配置或遗留资源');

      // 2026-11-14：构造旧版双文件备份，验证v1读取兼容。
      Zip := TZipFile.Create;
      Json := Profile.ToJson;
      Manifest := TJSONObject.Create;
      try
        Manifest.AddPair('format', 'icostart-backup');
        Manifest.AddPair('formatVersion', TJSONNumber.Create(1));
        Manifest.AddPair('profileSha256', THashSHA2.GetHashString(Json.ToJSON));
        Zip.Open(BrokenPath, zmWrite);
        Zip.Add(TEncoding.UTF8.GetBytes(Json.ToJSON), 'profile.json');
        Zip.Add(TEncoding.UTF8.GetBytes(Manifest.ToJSON), 'manifest.json');
      finally
        Manifest.Free;
        Json.Free;
        Zip.Free;
      end;
      Service.ImportFromFile(BrokenPath, Profile);
      Check((Profile.WindowAlpha = 177) and (Profile.CustomBackgroundPath = OldTarget), 'v1备份兼容失败');
      Writeln('PASS: portable assets, deduplication, reload, tamper rejection, atomic validation, save failure rollback, v1 compatibility');
      Writeln('Evidence root: ', Root);
    finally
      Service.Free;
      Profile.Free;
      Store.Free;
    end;
  except
    on E: Exception do
    begin
      Writeln('FAIL: ', E.Message);
      Halt(1);
    end;
  end;
end.
