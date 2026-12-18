unit Infrastructure.Startup;

interface

type
  TStartupManager = class
  private
    FRegistryPath: string;
    FValueName: string;
    FCommand: string;
  public
    constructor Create(const RegistryPath: string =
      '\Software\Microsoft\Windows\CurrentVersion\Run';
      const ValueName: string = 'ICOStart'; const Command: string = '');
    function IsEnabled: Boolean;
    procedure Enable;
    procedure Disable;
    procedure Repair;
  end;

function IsStartupEnabled: Boolean;
procedure EnableStartup;
procedure DisableStartup;
procedure RepairStartup;

implementation

uses
  Winapi.Windows, System.SysUtils, System.Win.Registry;

function StartupCommand: string;
begin
  Result := '"' + ParamStr(0) + '" --tray';
end;

// 2026-12-18：比较启动命令中的程序路径，避免旧路径或空值被误判为已启用。
function StartupCommandMatches(const Actual, Expected: string): Boolean;
var
  ActualPath, ExpectedPath: string;
begin
  ActualPath := Trim(Actual);
  ExpectedPath := Trim(Expected);
  if (ActualPath <> '') and (ActualPath[1] = '"') then
  begin
    Delete(ActualPath, 1, 1);
    if Pos('"', ActualPath) > 0 then
      ActualPath := Copy(ActualPath, 1, Pos('"', ActualPath) - 1);
  end
  else
    ActualPath := ExtractFileName(ActualPath);
  if (ExpectedPath <> '') and (ExpectedPath[1] = '"') then
  begin
    Delete(ExpectedPath, 1, 1);
    if Pos('"', ExpectedPath) > 0 then
      ExpectedPath := Copy(ExpectedPath, 1, Pos('"', ExpectedPath) - 1);
  end;
  Result := (ActualPath <> '') and (ExpectedPath <> '') and
    SameText(ExpandFileName(ActualPath), ExpandFileName(ExpectedPath));
end;

constructor TStartupManager.Create(const RegistryPath, ValueName, Command: string);
begin
  inherited Create;
  FRegistryPath := RegistryPath;
  FValueName := ValueName;
  if Command = '' then
    FCommand := StartupCommand
  else
    FCommand := Command;
end;

function TStartupManager.IsEnabled: Boolean;
var
  Registry: TRegistry;
begin
  Registry := TRegistry.Create(KEY_READ);
  try
    Registry.RootKey := HKEY_CURRENT_USER;
    Result := Registry.OpenKeyReadOnly(FRegistryPath) and
      Registry.ValueExists(FValueName) and
      StartupCommandMatches(Registry.ReadString(FValueName), FCommand);
  finally
    Registry.Free;
  end;
end;

procedure TStartupManager.Enable;
var
  Registry: TRegistry;
begin
  Registry := TRegistry.Create(KEY_WRITE);
  try
    Registry.RootKey := HKEY_CURRENT_USER;
    if not Registry.OpenKey(FRegistryPath, True) then
      raise Exception.Create('Unable to open the current-user startup registry key.');
    Registry.WriteString(FValueName, FCommand);
    Registry.CloseKey;
    if not IsEnabled then
      raise Exception.Create('Startup registration could not be verified.');
  finally
    Registry.Free;
  end;
end;

procedure TStartupManager.Disable;
var
  Registry: TRegistry;
begin
  Registry := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    Registry.RootKey := HKEY_CURRENT_USER;
    if Registry.OpenKey(FRegistryPath, False) and Registry.ValueExists(FValueName) then
      Registry.DeleteValue(FValueName);
    Registry.CloseKey;
    if IsEnabled then
      raise Exception.Create('Startup registration could not be removed.');
  finally
    Registry.Free;
  end;
end;

procedure TStartupManager.Repair;
begin
  Enable;
end;

function IsStartupEnabled: Boolean;
var
  Manager: TStartupManager;
begin
  Manager := TStartupManager.Create;
  try
    Result := Manager.IsEnabled;
  finally
    Manager.Free;
  end;
end;

procedure EnableStartup;
var
  Manager: TStartupManager;
begin
  Manager := TStartupManager.Create;
  try
    Manager.Enable;
  finally
    Manager.Free;
  end;
end;

procedure DisableStartup;
var
  Manager: TStartupManager;
begin
  Manager := TStartupManager.Create;
  try
    Manager.Disable;
  finally
    Manager.Free;
  end;
end;

procedure RepairStartup;
var
  Manager: TStartupManager;
begin
  Manager := TStartupManager.Create;
  try
    Manager.Repair;
  finally
    Manager.Free;
  end;
end;

end.
