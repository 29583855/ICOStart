program VStart6BackupSmoke;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.IOUtils, Domain.Model, Infrastructure.ProfileStore,
  Services.Backup;

// 2026-12-06：在独立配置中核对实物备份、快捷方式、自有备份往返和损坏恢复。
procedure Verify;
var
  Root, Native, Broken: string;
  Store: TProfileStore;
  Service: TBackupService;
  Profile, Reloaded: TProfile;
  Links, Args, Dirs: Integer;
  Rejected: Boolean;
begin
  Root := TPath.Combine(TPath.GetTempPath, 'ICOStart-vbk6-' + TGUID.NewGuid.ToString);
  Store := TProfileStore.Create(Root);
  Service := TBackupService.Create(Store);
  Profile := Store.Load;
  try
    Service.ImportFromFile(ExpandFileName(ParamStr(1)), Profile);
    if (Profile.Categories.Count <> StrToInt(ParamStr(2))) or
      (Profile.Items.Count <> StrToInt(ParamStr(3))) then raise Exception.Create('记录数量不匹配');
    Links := 0;
    Args := 0;
    Dirs := 0;
    for var Item in Profile.Items do
    begin
      if Item.Target.StartsWith(Root) then
      begin
        if not TFile.Exists(Item.Target) then raise Exception.Create('缺少快捷方式');
        Inc(Links);
      end;
      if Item.WorkingDirectory <> '' then Inc(Dirs);
      if Item.Arguments <> '' then Inc(Args);
    end;
    if (Links <> StrToInt(ParamStr(4))) or (Dirs <> StrToInt(ParamStr(5))) or
      (Args <> StrToInt(ParamStr(6))) then raise Exception.Create('启动字段数量不匹配');
    Native := TPath.Combine(Root, 'copy.icostart-backup');
    Service.ExportToFile(Native, Profile);
    for var Item in Profile.Items do
      if Item.Target.StartsWith(Root) and TFile.Exists(Item.Target) then TFile.Delete(Item.Target);
    Service.ImportFromFile(Native, Profile);
    Broken := TPath.Combine(Root, 'broken.vbk6');
    TFile.WriteAllText(Broken, 'broken');
    Rejected := False;
    try
      Service.ImportFromFile(Broken, Profile);
    except
      on E: Exception do Rejected := True;
    end;
    Reloaded := Store.Load;
    try
      if not Rejected or (Reloaded.Items.Count <> StrToInt(ParamStr(3))) or
        (Profile.Items.Count <> Reloaded.Items.Count) then raise Exception.Create('恢复回滚失败');
      for var Item in Reloaded.Items do
        if Item.Target.StartsWith(Root) and not TFile.Exists(Item.Target) then raise Exception.Create('快捷方式往返失败');
    finally
      Reloaded.Free;
    end;
    Writeln('PASS ', ExtractFileName(ParamStr(1)), ' categories=', Profile.Categories.Count,
      ' items=', Profile.Items.Count, ' cachedLinks=', Links, ' workingDirs=', Dirs, ' arguments=', Args);
  finally
    Profile.Free;
    Service.Free;
    Store.Free;
    TDirectory.Delete(Root, True);
  end;
end;

begin
  try
    Verify;
  except
    on E: Exception do
    begin
      Writeln(E.ClassName, ': ', E.Message);
      ExitCode := 1;
    end;
  end;
end.
