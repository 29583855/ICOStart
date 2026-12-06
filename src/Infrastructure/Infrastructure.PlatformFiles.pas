unit Infrastructure.PlatformFiles;

interface

function DefaultProfileDirectory: string;
function DefaultAssetDirectory: string;
function DefaultLogDirectory: string;
procedure CommitSiblingFile(const Source, Destination: string);

implementation

uses
  System.SysUtils, System.IOUtils
  {$IFDEF MSWINDOWS}, Winapi.Windows{$ENDIF};

// 2026-12-06：忽略相对的环境目录，避免把用户配置意外写入当前工作目录。
function EnvironmentDirectory(const VariableName, Fallback: string): string;
begin
  Result := GetEnvironmentVariable(VariableName);
  if (Result = '') or not TPath.IsPathRooted(Result) then
    Result := Fallback;
end;

// 2026-12-06：保留 Windows 配置位置，其他桌面使用各自的用户配置目录。
function DefaultProfileDirectory: string;
var
  Base: string;
begin
  {$IF Defined(MSWINDOWS)}
  Base := EnvironmentDirectory('LOCALAPPDATA', TPath.GetHomePath);
  {$ELSEIF Defined(MACOS)}
  Base := TPath.Combine(TPath.GetHomePath, 'Library/Application Support');
  {$ELSE}
  Base := EnvironmentDirectory('XDG_CONFIG_HOME', TPath.Combine(TPath.GetHomePath, '.config'));
  {$ENDIF}
  Result := TPath.Combine(TPath.Combine(TPath.Combine(Base, 'ICOStart'), 'profiles'), 'default');
end;

// 2026-12-06：Linux 将还原的资源写到用户数据目录，与文本配置分开。
function DefaultAssetDirectory: string;
begin
  {$IFDEF LINUX}
  Result := TPath.Combine(EnvironmentDirectory('XDG_DATA_HOME',
    TPath.Combine(TPath.GetHomePath, '.local/share')), 'ICOStart/profiles/default/assets');
  {$ELSE}
  Result := TPath.Combine(DefaultProfileDirectory, 'assets');
  {$ENDIF}
end;

// 2026-12-06：日志归入各桌面的用户状态或日志目录。
function DefaultLogDirectory: string;
begin
  {$IF Defined(MSWINDOWS)}
  Result := TPath.Combine(EnvironmentDirectory('LOCALAPPDATA', TPath.GetHomePath), 'ICOStart\logs');
  {$ELSEIF Defined(MACOS)}
  Result := TPath.Combine(TPath.GetHomePath, 'Library/Logs/ICOStart');
  {$ELSE}
  Result := TPath.Combine(EnvironmentDirectory('XDG_STATE_HOME',
    TPath.Combine(TPath.GetHomePath, '.local/state')), 'ICOStart/logs');
  {$ENDIF}
end;

// 2026-12-06：提交同目录临时文件，替换失败时保留原有配置或备份。
procedure CommitSiblingFile(const Source, Destination: string);
begin
  {$IFDEF MSWINDOWS}
  if not MoveFileEx(PChar(Source), PChar(Destination),
    MOVEFILE_REPLACE_EXISTING or MOVEFILE_WRITE_THROUGH) then
    RaiseLastOSError;
  {$ELSE}
  if not RenameFile(Source, Destination) then
    RaiseLastOSError;
  {$ENDIF}
end;

end.
