program RestorePointSmoke;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.IOUtils,
  Domain.Model in 'src\Domain\Domain.Model.pas',
  Infrastructure.ProfileStore in 'src\Infrastructure\Infrastructure.ProfileStore.pas',
  Infrastructure.Logging in 'src\Infrastructure\Infrastructure.Logging.pas';

var
  Root: string;
  Store: TProfileStore;
  Profile: TProfile;
  I: Integer;
begin
  Root := TPath.Combine(TPath.GetTempPath, 'ICOStart-RestorePointSmoke');
  if TDirectory.Exists(Root) then TDirectory.Delete(Root, True);
  Store := TProfileStore.Create(Root);
  try
    Profile := Store.Load;
    try
      for I := 1 to 22 do
      begin
        Profile.PanelLeft := I;
        Store.Save(Profile);
        Sleep(2);
      end;
    finally
      Profile.Free;
    end;
    if Length(TDirectory.GetFiles(TPath.Combine(Root, 'backups'), 'profile-*.json')) <> 20 then
      raise Exception.Create('Restore point retention did not keep exactly 20 files.');
    Writeln('Restore point smoke test passed.');
  finally
    Store.Free;
    if TDirectory.Exists(Root) then TDirectory.Delete(Root, True);
  end;
end.
