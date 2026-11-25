program BackupSmoke;

uses
  System.SysUtils, System.IOUtils, System.Zip,
  Domain.Model in 'src\Domain\Domain.Model.pas',
  Infrastructure.ProfileStore in 'src\Infrastructure\Infrastructure.ProfileStore.pas',
  Services.Backup in 'src\Services\Services.Backup.pas';

var
  Store: TProfileStore;
  Profile: TProfile;
  Service: TBackupService;
  BackupPath, TempRoot: string;
  Zip: TZipFile;
begin
  TempRoot := TPath.Combine(TPath.GetTempPath, 'icostart-backup-smoke-' +
    TGUID.NewGuid.ToString);
  Store := TProfileStore.Create(TempRoot);
  Profile := Store.Load;
  Service := TBackupService.Create(Store);
  try
    Profile.ThemeId := 'wood';
    Profile.AutoHide := False;
    Profile.PathRoots.AddOrSetValue('fixture-app', 'C:\Fixture\App');
    Profile.Items[0].PathMode := 'relative';
    Profile.Items[0].BaseId := 'fixture-app';
    Profile.Items[0].Target := 'bin\tool.exe';
    Store.Save(Profile);
    BackupPath := TPath.Combine(TempRoot, 'backup.icostart-backup');
    Service.ExportToFile(BackupPath, Profile);
    if not TFile.Exists(BackupPath) then
      raise Exception.Create('备份文件未创建。');
    Profile.ThemeId := 'dark-glass';
    Profile.AutoHide := True;
    Profile.PathRoots.Clear;
    Profile.Items.Clear;
    Profile.EnsureDefaults;
    Store.Save(Profile);
    Service.ImportFromFile(BackupPath, Profile);
    if (Profile.ThemeId <> 'wood') or Profile.AutoHide or
       (Profile.Items.Count <> 1) or
       (Profile.Items[0].Target <> 'bin\tool.exe') or
       (Profile.Items[0].PathMode <> 'relative') or
       (Profile.Items[0].BaseId <> 'fixture-app') or
       (Profile.PathRoots['fixture-app'] <> 'C:\Fixture\App') then
      raise Exception.Create('备份导入后 profile 语义不一致。');
    if Length(TDirectory.GetFiles(TPath.Combine(Store.Root, 'backups'), 'profile-*.json')) = 0 then
      raise Exception.Create('导入前恢复点未创建。');
    TFile.WriteAllText(BackupPath, '损坏备份', TEncoding.UTF8);
    try
      Profile.ThemeId := 'dark-glass';
    Profile.AutoHide := True;
    Profile.PathRoots.Clear;
    Profile.Items.Clear;
    Profile.EnsureDefaults;
    Store.Save(Profile);
    Service.ImportFromFile(BackupPath, Profile);
    if (Profile.ThemeId <> 'wood') or Profile.AutoHide or
       (Profile.Items.Count <> 1) or
       (Profile.Items[0].Target <> 'bin\tool.exe') or
       (Profile.Items[0].PathMode <> 'relative') or
       (Profile.Items[0].BaseId <> 'fixture-app') or
       (Profile.PathRoots['fixture-app'] <> 'C:\Fixture\App') then
      raise Exception.Create('备份导入后 profile 语义不一致。');
      raise Exception.Create('损坏备份未被拒绝。');
    except
      on E: EBackupValidation do;
    end;
    Zip := TZipFile.Create;
    try
      Zip.Open(BackupPath, zmWrite);
      Zip.Add(TEncoding.UTF8.GetBytes('unexpected'), '../unexpected.txt');
    finally
      Zip.Free;
    end;
    try
      Profile.ThemeId := 'dark-glass';
    Profile.AutoHide := True;
    Profile.PathRoots.Clear;
    Profile.Items.Clear;
    Profile.EnsureDefaults;
    Store.Save(Profile);
    Service.ImportFromFile(BackupPath, Profile);
    if (Profile.ThemeId <> 'wood') or Profile.AutoHide or
       (Profile.Items.Count <> 1) or
       (Profile.Items[0].Target <> 'bin\tool.exe') or
       (Profile.Items[0].PathMode <> 'relative') or
       (Profile.Items[0].BaseId <> 'fixture-app') or
       (Profile.PathRoots['fixture-app'] <> 'C:\Fixture\App') then
      raise Exception.Create('备份导入后 profile 语义不一致。');
      raise Exception.Create('带有额外条目的备份未被拒绝。');
    except
      on E: EBackupValidation do;
    end;
    Writeln('PASS ' + BackupPath);
  finally
    Service.Free;
    Profile.Free;
    Store.Free;
  end;
end.
