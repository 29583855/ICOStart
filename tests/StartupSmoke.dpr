program StartupSmoke;

uses
  Winapi.Windows, System.SysUtils, System.Win.Registry,
  Infrastructure.Startup in 'src\Infrastructure\Infrastructure.Startup.pas';

const
  TestKey = '\Software\ICOStart.Tests\StartupSmoke';
  TestValue = 'ICOStartStartupSmoke';

var
  Manager: TStartupManager;
  Registry: TRegistry;
begin
  Manager := TStartupManager.Create(TestKey, TestValue, '"C:\Fixture\ICOStart.exe" --tray');
  try
    if Manager.IsEnabled then
      raise Exception.Create('Test startup value must not exist before the test.');
    Manager.Enable;
    if not Manager.IsEnabled then
      raise Exception.Create('Startup enable did not persist the test value.');
    Registry := TRegistry.Create(KEY_READ);
    try
      Registry.RootKey := HKEY_CURRENT_USER;
      if (not Registry.OpenKeyReadOnly(TestKey)) or
         (Registry.ReadString(TestValue) <> '"C:\Fixture\ICOStart.exe" --tray') then
        raise Exception.Create('Startup command is not correct.');
    finally
      Registry.Free;
    end;
    Manager.Disable;
    if Manager.IsEnabled then
      raise Exception.Create('Startup disable did not remove the test value.');
    Manager.Repair;
    if not Manager.IsEnabled then
      raise Exception.Create('Startup repair did not restore the test value.');
  finally
    Manager.Free;
    Registry := TRegistry.Create(KEY_WRITE);
    try
      Registry.RootKey := HKEY_CURRENT_USER;
      if Registry.OpenKey(TestKey, False) then
        Registry.DeleteValue(TestValue);
    finally
      Registry.Free;
    end;
  end;
  Writeln('PASS');
end.
