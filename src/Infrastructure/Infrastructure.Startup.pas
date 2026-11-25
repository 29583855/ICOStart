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
      (Trim(Registry.ReadString(FValueName)) <> '');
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
  finally
    Registry.Free;
  end;
end;

procedure TStartupManager.Disable;
var
  Registry: TRegistry;
begin
  Registry := TRegistry.Create(KEY_WRITE);
  try
    Registry.RootKey := HKEY_CURRENT_USER;
    if Registry.OpenKey(FRegistryPath, False) and Registry.ValueExists(FValueName) then
      Registry.DeleteValue(FValueName);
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
