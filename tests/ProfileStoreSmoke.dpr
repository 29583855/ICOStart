program ProfileStoreSmoke;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.IOUtils,
  Domain.Model in 'src\Domain\Domain.Model.pas',
  Infrastructure.ProfileStore in 'src\Infrastructure\Infrastructure.ProfileStore.pas',
  Infrastructure.Logging in 'src\Infrastructure\Infrastructure.Logging.pas';

var
  Store: TProfileStore;
  Profile: TProfile;
  ProfileFile, Root: string;
  VersionRejected: Boolean;
begin
  Root := TPath.Combine(TPath.GetTempPath, 'ICOStart-ProfileStoreSmoke');
  if TDirectory.Exists(Root) then TDirectory.Delete(Root, True);
  Store := TProfileStore.Create(Root);
  try
    Profile := Store.Load;
    try
      Store.Save(Profile);
      ProfileFile := TPath.Combine(Store.Root, 'profile.json');
      TFile.WriteAllText(ProfileFile, '{invalid', TEncoding.UTF8);
    finally
      Profile.Free;
    end;
    Profile := Store.Load;
    try
      if Profile.Categories.Count = 0 then
        raise Exception.Create('Corrupt profile did not restore defaults.');
      if Length(TDirectory.GetFiles(Store.Root, 'profile.corrupt.*.json')) = 0 then
        raise Exception.Create('Corrupt profile was not preserved.');
    finally
      Profile.Free;
    end;
    TFile.WriteAllText(ProfileFile, '{"schemaVersion":99}', TEncoding.UTF8);
    VersionRejected := False;
    try
      Profile := Store.Load;
      Profile.Free;
    except
      on E: EProfileVersionError do VersionRejected := True;
    end;
    if not VersionRejected then
      raise Exception.Create('Unsupported schema was not rejected.');
    if not TFile.Exists(ProfileFile) then
      raise Exception.Create('Unsupported schema profile was not preserved.');
    TFile.WriteAllText(TPath.Combine(Root, 'not-a-directory'), 'fixture', TEncoding.UTF8);
    var FailingStore := TProfileStore.Create(TPath.Combine(Root, 'not-a-directory', 'profile-root'));
    try
      Profile := TProfile.Create;
      try
        Profile.EnsureDefaults;
        try
          FailingStore.Save(Profile);
          raise Exception.Create('Save failure injection was not rejected.');
        except
          on E: EProfileStoreError do
            if Pos('PROFILE-SAVE-001', E.Message) = 0 then raise;
        end;
      finally
        Profile.Free;
      end;
    finally
      FailingStore.Free;
    end;
    Writeln('Profile store smoke test passed.');
  finally
    Store.Free;
    if TDirectory.Exists(Root) then TDirectory.Delete(Root, True);
  end;
end.
