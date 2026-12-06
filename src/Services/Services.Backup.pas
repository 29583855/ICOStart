unit Services.Backup;

interface

uses
  System.SysUtils, System.IOUtils, System.JSON, System.Zip,
  Infrastructure.ProfileStore, Domain.Model;

type
  EBackupValidation = class(Exception);

  TBackupService = class
  private
    FStore: TProfileStore;
    procedure ValidateArchive(const ArchivePath: string);
    procedure ValidateContents(const Zip: TZipFile);
  public
    constructor Create(const Store: TProfileStore);
    procedure ExportToFile(const Destination: string; const Profile: TProfile);
    procedure ImportFromFile(const Source: string; const Profile: TProfile);
  end;

implementation

uses
  System.Classes, System.Hash, System.DateUtils, Infrastructure.PlatformFiles,
  System.Generics.Collections, System.RegularExpressions
  {$IFDEF MSWINDOWS}, Services.VStart6{$ENDIF};

const
  MaxArchiveBytes = 128 * 1024 * 1024;
  MaxProfileBytes = 10 * 1024 * 1024;
  MaxAssetBytes = 32 * 1024 * 1024;
  MaxUncompressedBytes = 128 * 1024 * 1024;
  MaxEntries = 512;

// 2026-11-14：二进制资源以内容摘要校验，不进行有损文本转换。
function BytesHash(const Value: TBytes): string;
var
  Hash: THashSHA2;
begin
  Hash := THashSHA2.Create;
  Hash.Update(Value);
  Result := LowerCase(Hash.HashAsString);
end;

// 2026-11-14：资源条目只允许摘要文件名，拒绝路径穿越、绝对路径和可执行脚本。
function IsAssetName(const Name: string): Boolean;
begin
  Result := TRegEx.IsMatch(Name,
    '^assets/[0-9a-f]{64}\.(png|jpg|jpeg|bmp|ico|exe|dll|icl|lnk)$');
end;

// 2026-11-14：JSON 根对象拥有独立生命周期，损坏数据提供明确异常。
function ParseObject(const Bytes: TBytes): TJSONObject;
var
  Value: TJSONValue;
begin
  Value := TJSONObject.ParseJSONValue(TEncoding.UTF8.GetString(Bytes));
  if not (Value is TJSONObject) then
  begin
    Value.Free;
    raise EBackupValidation.Create('备份 JSON 不是有效对象。');
  end;
  Result := TJSONObject(Value);
end;

// 2026-11-14：把备份引用重新映射到本机资源目录，禁止未声明的资源引用。
procedure ResolveAssetReferences(const Profile: TProfile; const Names: TDictionary<string, string>);
  procedure Resolve(var Value: string);
  var
    Path: string;
  begin
    if not Value.StartsWith('@backup/') then Exit;
    if not Names.TryGetValue(Copy(Value, 9, MaxInt), Path) then
      raise EBackupValidation.Create('配置引用了缺失的备份资源：' + Value);
    Value := Path;
  end;
begin
  Resolve(Profile.CustomBackgroundPath);
  for var Item in Profile.Items do
  begin
    Resolve(Item.IconPath);
    Resolve(Item.Target);
  end;
  for var Category in Profile.Categories do Resolve(Category.IconName);
end;

// 2026-11-14：服务只管理指定配置存储，不访问原参考程序数据。
constructor TBackupService.Create(const Store: TProfileStore);
begin
  inherited Create;
  FStore := Store;
end;

// 2026-11-14：先验证条目白名单、尺寸、重复名称、摘要和模型，再允许任何恢复写入。
procedure TBackupService.ValidateArchive(const ArchivePath: string);
var
  Zip: TZipFile;
begin
  if not TFile.Exists(ArchivePath) then raise EBackupValidation.Create('备份文件不存在。');
  if TFile.GetSize(ArchivePath) > MaxArchiveBytes then
    raise EBackupValidation.Create('备份文件超过 128MB 限制。');
  Zip := TZipFile.Create;
  try
    Zip.Open(ArchivePath, zmRead);
    ValidateContents(Zip);
  finally
    Zip.Free;
  end;
end;

// 2026-12-06：验证当前打开的归档，恢复时从同一文件句柄提取已核验的数据。
procedure TBackupService.ValidateContents(const Zip: TZipFile);
var
  Manifest, ProfileJson, AssetHashes: TJSONObject;
  Bytes: TBytes;
  Header: TZipHeader;
  Name: string;
  Version, Index: Integer;
  Total: UInt64;
  Seen, References: TDictionary<string, string>;
  Draft: TProfile;
begin
  Seen := TDictionary<string, string>.Create;
  References := TDictionary<string, string>.Create;
  Manifest := nil;
  ProfileJson := nil;
  Draft := nil;
  try
    try
      if (Zip.FileCount < 2) or (Zip.FileCount > MaxEntries) then
        raise EBackupValidation.Create('备份条目数量不正确。');
      Total := 0;
      for Index := 0 to Zip.FileCount - 1 do
      begin
        Header := Zip.FileInfo[Index];
        Name := Zip.FileNames[Index];
        if (Name <> 'manifest.json') and (Name <> 'profile.json') and not IsAssetName(Name) then
          raise EBackupValidation.Create('备份包含不安全或未知的文件名。');
        if Seen.ContainsKey(LowerCase(Name)) then
          raise EBackupValidation.Create('备份包含重复文件名。');
        Seen.Add(LowerCase(Name), Name);
        if Header.IsEncrypted then raise EBackupValidation.Create('不支持加密 ZIP。');
        if Header.UncompressedSize64 > MaxAssetBytes then
          raise EBackupValidation.Create('单个备份条目超过 32MB 限制。');
        Inc(Total, Header.UncompressedSize64);
        if Total > MaxUncompressedBytes then
          raise EBackupValidation.Create('备份解压数据超过 128MB 限制。');
      end;
      if (Zip.IndexOf('manifest.json') < 0) or (Zip.IndexOf('profile.json') < 0) then
        raise EBackupValidation.Create('备份缺少配置或清单。');
      Zip.Read('manifest.json', Bytes);
      if Length(Bytes) > MaxProfileBytes then raise EBackupValidation.Create('备份清单过大。');
      Manifest := ParseObject(Bytes);
      if Manifest.GetValue<string>('format', '') <> 'icostart-backup' then
        raise EBackupValidation.Create('不是 ICOStart 原生备份。');
      Version := Manifest.GetValue<Integer>('formatVersion', 0);
      if (Version <> 1) and (Version <> 2) then
        raise EBackupValidation.Create('不支持的备份版本。');
      if (Version = 1) and (Zip.FileCount <> 2) then
        raise EBackupValidation.Create('版本 1 备份包含额外条目。');
      Zip.Read('profile.json', Bytes);
      if Length(Bytes) > MaxProfileBytes then raise EBackupValidation.Create('配置超过 10MB 限制。');
      if not SameText(BytesHash(Bytes), Manifest.GetValue<string>('profileSha256', '')) then
        raise EBackupValidation.Create('配置摘要校验失败。');
      ProfileJson := ParseObject(Bytes);
      if ProfileJson.GetValue<Integer>('schemaVersion', 1) > 1 then
        raise EBackupValidation.Create('配置版本高于当前程序支持范围。');
      AssetHashes := Manifest.GetValue<TJSONObject>('assets', nil);
      if Version = 2 then
      begin
        if not Assigned(AssetHashes) then raise EBackupValidation.Create('备份缺少资源清单。');
        if AssetHashes.Count <> Zip.FileCount - 2 then
          raise EBackupValidation.Create('资源清单和归档数量不匹配。');
        for var Pair in AssetHashes do
        begin
          Name := Pair.JsonString.Value;
          if not IsAssetName(Name) or References.ContainsKey(Name) or (Zip.IndexOf(Name) < 0) then
            raise EBackupValidation.Create('资源清单名称无效、重复或缺失。');
          Zip.Read(Name, Bytes);
          if not SameText(BytesHash(Bytes), Pair.JsonValue.Value) or
            not SameText(Copy(Name, 8, 64), BytesHash(Bytes)) then
            raise EBackupValidation.Create('资源摘要校验失败：' + Name);
          References.Add(Name, Name);
        end;
      end;
      Draft := TProfile.Create;
      Draft.FromJson(ProfileJson);
      ResolveAssetReferences(Draft, References);
      Draft.Validate;
    except
      on E: EBackupValidation do raise;
      on E: Exception do raise EBackupValidation.Create('备份验证失败：' + E.Message);
    end;
  finally
    Draft.Free;
    ProfileJson.Free;
    Manifest.Free;
    References.Free;
    Seen.Free;
  end;
end;

// 2026-11-14：在副本中改写资源引用，保留用户源配置；缺失文件明确报错而非生成残缺备份。
procedure TBackupService.ExportToFile(const Destination: string; const Profile: TProfile);
var
  Json, Manifest, Assets: TJSONObject;
  Draft: TProfile;
  Zip: TZipFile;
  TempPath: string;
  ProfileBytes: TBytes;
  Total: UInt64;
  procedure AddResource(var Path: string);
  var
    Bytes: TBytes;
    Name, Extension: string;
  begin
    if Path = '' then Exit;
    if not TFile.Exists(Path) then
    begin
      // 内置栏目图标名称不代表外部文件。
      if (Pos('\', Path) = 0) and (Pos('/', Path) = 0) and (ExtractFileExt(Path) = '') then Exit;
      raise EBackupValidation.Create('资源文件不存在：' + Path);
    end;
    Extension := LowerCase(ExtractFileExt(Path));
    if not TRegEx.IsMatch(Extension, '^\.(png|jpg|jpeg|bmp|ico|exe|dll|icl|lnk)$') then
      raise EBackupValidation.Create('不支持的资源类型：' + Path);
    if TFile.GetSize(Path) > MaxAssetBytes then
      raise EBackupValidation.Create('资源超过 32MB 限制：' + Path);
    Bytes := TFile.ReadAllBytes(Path);
    Name := 'assets/' + BytesHash(Bytes) + Extension;
    if not Assigned(Assets.GetValue(Name)) then
    begin
      Inc(Total, Length(Bytes));
      if (Total > MaxUncompressedBytes - MaxProfileBytes) or (Assets.Count >= MaxEntries - 2) then
        raise EBackupValidation.Create('备份资源总量超过限制。');
      Zip.Add(Bytes, Name);
      Assets.AddPair(Name, BytesHash(Bytes));
    end;
    Path := '@backup/' + Name;
  end;
begin
  if Destination = '' then raise EBackupValidation.Create('未指定备份文件。');
  TempPath := Destination + '.' + TGUID.NewGuid.ToString + '.tmp';
  TDirectory.CreateDirectory(ExtractFileDir(ExpandFileName(Destination)));
  Draft := TProfile.Create;
  Zip := TZipFile.Create;
  Manifest := TJSONObject.Create;
  Assets := TJSONObject.Create;
  Manifest.AddPair('assets', Assets);
  try
    Json := Profile.ToJson;
    try
      Draft.FromJson(Json);
    finally
      Json.Free;
    end;
    Zip.Open(TempPath, zmWrite);
    Total := 0;
    AddResource(Draft.CustomBackgroundPath);
    for var Item in Draft.Items do
    begin
      AddResource(Item.IconPath);
      // 2026-12-06：将导入到本机资源目录的快捷方式随配置一起迁移。
      if SameText(ExtractFileExt(Item.Target), '.lnk') and
        Item.Target.StartsWith(IncludeTrailingPathDelimiter(FStore.AssetRoot), {$IFDEF MSWINDOWS}True{$ELSE}False{$ENDIF}) then
        AddResource(Item.Target);
    end;
    for var Category in Draft.Categories do AddResource(Category.IconName);
    Json := Draft.ToJson;
    try
      ProfileBytes := TEncoding.UTF8.GetBytes(Json.Format(2));
    finally
      Json.Free;
    end;
    Manifest.AddPair('format', 'icostart-backup');
    Manifest.AddPair('formatVersion', TJSONNumber.Create(2));
    Manifest.AddPair('createdAtUtc', DateToISO8601(TTimeZone.Local.ToUniversalTime(Now), True));
    Manifest.AddPair('profileSha256', BytesHash(ProfileBytes));
    Zip.Add(ProfileBytes, 'profile.json');
    Zip.Add(TEncoding.UTF8.GetBytes(Manifest.Format(2)), 'manifest.json');
    Zip.Close;
    ValidateArchive(TempPath);
    CommitSiblingFile(TempPath, Destination);
  finally
    Zip.Free;
    Manifest.Free;
    Draft.Free;
    if TFile.Exists(TempPath) then TFile.Delete(TempPath);
  end;
end;

// 2026-11-14：校验后恢复到独立资源目录；先保存已验证草稿，再更新内存，失败保留原配置。
procedure TBackupService.ImportFromFile(const Source: string; const Profile: TProfile);
var
  Zip: TZipFile;
  Bytes: TBytes;
  Json, OldJson, DraftJson: TJSONObject;
  Draft: TProfile;
  Names: TDictionary<string, string>;
  AssetRoot, Name, Path: string;
  Committed: Boolean;
begin
  AssetRoot := TPath.Combine(FStore.AssetRoot, TGUID.NewGuid.ToString);
  Zip := TZipFile.Create;
  Draft := TProfile.Create;
  Names := TDictionary<string, string>.Create;
  Json := nil;
  OldJson := Profile.ToJson;
  Committed := False;
  try
    if SameText(ExtractFileExt(Source), '.vbk6') then
      {$IFDEF MSWINDOWS}
      ReadVStart6(Source, AssetRoot, Draft)
      {$ELSE}
      raise EBackupValidation.Create('请在 Windows 版 ICOStart 中恢复 .vbk6，再导出 .icostart-backup 并在本机恢复。')
      {$ENDIF}
    else
    begin
      try
        if TFile.GetSize(Source) > MaxArchiveBytes then
          raise EBackupValidation.Create('备份文件超过 128MB 限制。');
        Zip.Open(Source, zmRead);
        ValidateContents(Zip);
      except
        on E: EBackupValidation do raise;
        on E: Exception do raise EBackupValidation.Create('无法读取备份：' + E.Message);
      end;
      Zip.Read('profile.json', Bytes);
      Json := ParseObject(Bytes);
      Draft.FromJson(Json);
      for Name in Zip.FileNames do
        if IsAssetName(Name) then
        begin
          TDirectory.CreateDirectory(AssetRoot);
          Path := TPath.Combine(AssetRoot, Copy(Name, 8, MaxInt));
          Zip.Read(Name, Bytes);
          TFile.WriteAllBytes(Path, Bytes);
          Names.Add(Name, Path);
        end;
      ResolveAssetReferences(Draft, Names);
    end;
    Draft.Validate;
    DraftJson := Draft.ToJson;
    try
      FStore.Save(Draft);
      try
        Profile.FromJson(DraftJson);
      except
        Profile.FromJson(OldJson);
        FStore.Save(Profile);
        raise;
      end;
    finally
      DraftJson.Free;
    end;
    Committed := True;
  finally
    OldJson.Free;
    Json.Free;
    Names.Free;
    Draft.Free;
    Zip.Free;
    if not Committed and TDirectory.Exists(AssetRoot) then TDirectory.Delete(AssetRoot, True);
  end;
end;

end.
