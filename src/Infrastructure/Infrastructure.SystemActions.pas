unit Infrastructure.SystemActions;

interface

type
  TSystemAction = (saShutdown, saRestart, saLogoff, saLock, saSleep, saHibernate,
    saMonitorOff);
  TSystemActionMethod = (samExitWindows, samLock, samSuspend, samMonitor);

  TSystemActionRequest = record
    Method: TSystemActionMethod;
    ExitFlags: Cardinal;
    Hibernate: Boolean;
    RequiresShutdownPrivilege: Boolean;
  end;

  TSystemActionInfo = record
    RequiresConfirmation: Boolean;
    IsAvailable: Boolean;
    UnavailableReason: string;
    AuditEventId: string;
  end;

function SystemActionCaption(const Action: TSystemAction): string;
function SystemActionTarget(const Action: TSystemAction): string;
function TrySystemActionTarget(const Target: string; out Action: TSystemAction): Boolean;
function BuildSystemActionRequest(const Action: TSystemAction): TSystemActionRequest;
function GetSystemActionInfo(const Action: TSystemAction): TSystemActionInfo;
function CanExecuteSystemAction(const Action: TSystemAction; const Confirmed: Boolean): Boolean;
function TryExecuteSystemAction(const Action: TSystemAction;
  const Confirmed: Boolean; out ErrorText: string): Boolean;

implementation

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils;

function PowerSuspendAllowed: Byte; stdcall;
  external 'powrprof.dll' name 'IsPwrSuspendAllowed';
function PowerHibernateAllowed: Byte; stdcall;
  external 'powrprof.dll' name 'IsPwrHibernateAllowed';
function PowerSetSuspendState(Hibernate, ForceCritical, DisableWakeEvent: Byte): Byte;
  stdcall; external 'powrprof.dll' name 'SetSuspendState';

// 2026-11-14：动作名称集中管理，睡眠和休眠具有不同文案及独立标识。
function SystemActionCaption(const Action: TSystemAction): string;
begin
  case Action of
    saShutdown: Result := '关机';
    saRestart: Result := '重启';
    saLogoff: Result := '注销';
    saLock: Result := '锁定';
    saSleep: Result := '睡眠';
    saHibernate: Result := '休眠';
    saMonitorOff: Result := '关闭显示器';
  end;
end;

// 2026-11-14：持久化使用稳定目标，避免用中文菜单文字分派系统动作。
function SystemActionTarget(const Action: TSystemAction): string;
const
  Targets: array[TSystemAction] of string = ('system:shutdown', 'system:restart',
    'system:logoff', 'system:lock', 'system:sleep', 'system:hibernate', 'system:monitoroff');
begin
  Result := Targets[Action];
end;

// 2026-11-14：所有入口共用目标解析，保留既有 system:sleep 的睡眠含义。
function TrySystemActionTarget(const Target: string; out Action: TSystemAction): Boolean;
var
  Candidate: TSystemAction;
begin
  for Candidate := Low(TSystemAction) to High(TSystemAction) do
    if SameText(Target, SystemActionTarget(Candidate)) then
    begin
      Action := Candidate;
      Exit(True);
    end;
  Result := False;
end;

// 2026-11-14：先构建可测试的请求，再执行 WinAPI；不强制结束未保存程序。
function BuildSystemActionRequest(const Action: TSystemAction): TSystemActionRequest;
begin
  Result := Default(TSystemActionRequest);
  case Action of
    saShutdown, saRestart, saLogoff:
      begin
        Result.Method := samExitWindows;
        case Action of
          saShutdown: Result.ExitFlags := EWX_POWEROFF;
          saRestart: Result.ExitFlags := EWX_REBOOT;
          saLogoff: Result.ExitFlags := EWX_LOGOFF;
        end;
        Result.RequiresShutdownPrivilege := Action <> saLogoff;
      end;
    saLock: Result.Method := samLock;
    saSleep, saHibernate:
      begin
        Result.Method := samSuspend;
        Result.Hibernate := Action = saHibernate;
        Result.RequiresShutdownPrivilege := True;
      end;
    saMonitorOff: Result.Method := samMonitor;
  end;
end;

// 2026-11-14：按本机电源能力声明可用性，不把未实现动作标为可执行。
function GetSystemActionInfo(const Action: TSystemAction): TSystemActionInfo;
begin
  Result := Default(TSystemActionInfo);
  Result.RequiresConfirmation := True;
  Result.AuditEventId := 'SYSTEM-ACTION-' + IntToStr(Ord(Action) + 1);
  Result.IsAvailable := True;
  case Action of
    saSleep: Result.IsAvailable := PowerSuspendAllowed <> 0;
    saHibernate: Result.IsAvailable := PowerHibernateAllowed <> 0;
  end;
  if not Result.IsAvailable then
    Result.UnavailableReason := '当前系统或电源策略不支持' + SystemActionCaption(Action) + '。';
end;

// 2026-11-14：确认状态和本机能力必须同时满足。
function CanExecuteSystemAction(const Action: TSystemAction; const Confirmed: Boolean): Boolean;
var
  Info: TSystemActionInfo;
begin
  Info := GetSystemActionInfo(Action);
  Result := Info.IsAvailable and (not Info.RequiresConfirmation or Confirmed);
end;

// 2026-11-14：临时启用关机权限并保存旧状态，执行完成后由调用方恢复。
function EnableShutdownPrivilege(out Token: THandle;
  out Previous: TTokenPrivileges; out ErrorText: string): Boolean;
var
  Required: TTokenPrivileges;
  ReturnLength: Cardinal;
begin
  Result := False;
  Token := 0;
  Previous := Default(TTokenPrivileges);
  if not OpenProcessToken(GetCurrentProcess, TOKEN_ADJUST_PRIVILEGES or TOKEN_QUERY, Token) then
  begin
    ErrorText := SysErrorMessage(GetLastError);
    Exit;
  end;
  Required := Default(TTokenPrivileges);
  Required.PrivilegeCount := 1;
  if not LookupPrivilegeValue(nil, 'SeShutdownPrivilege', Required.Privileges[0].Luid) then
  begin
    ErrorText := SysErrorMessage(GetLastError);
    Exit;
  end;
  Required.Privileges[0].Attributes := SE_PRIVILEGE_ENABLED;
  SetLastError(ERROR_SUCCESS);
  Result := AdjustTokenPrivileges(Token, False, Required, SizeOf(Previous), Previous, ReturnLength);
  Result := Result and (GetLastError = ERROR_SUCCESS);
  if not Result then ErrorText := '无法启用系统电源权限：' + SysErrorMessage(GetLastError);
end;

// 2026-11-14：统一执行确认后的动作；只报告请求结果，不声称已经完成关机。
function TryExecuteSystemAction(const Action: TSystemAction;
  const Confirmed: Boolean; out ErrorText: string): Boolean;
var
  Info: TSystemActionInfo;
  Request: TSystemActionRequest;
  Token: THandle;
  Previous: TTokenPrivileges;
  MessageResult: DWORD_PTR;
  ReturnLength: Cardinal;
begin
  Result := False;
  ErrorText := '';
  if not Confirmed then
  begin
    ErrorText := '操作尚未确认。';
    Exit;
  end;
  Info := GetSystemActionInfo(Action);
  if not Info.IsAvailable then
  begin
    ErrorText := Info.UnavailableReason;
    Exit;
  end;
  Request := BuildSystemActionRequest(Action);
  Token := 0;
  Previous := Default(TTokenPrivileges);
  try
    if Request.RequiresShutdownPrivilege and
      not EnableShutdownPrivilege(Token, Previous, ErrorText) then Exit;
    SetLastError(ERROR_SUCCESS);
    case Request.Method of
      samExitWindows: Result := ExitWindowsEx(Request.ExitFlags, 0);
      samLock: Result := LockWorkStation;
      samSuspend: Result := PowerSetSuspendState(Ord(Request.Hibernate), 0, 0) <> 0;
      samMonitor: Result := SendMessageTimeout(HWND_BROADCAST, WM_SYSCOMMAND,
        SC_MONITORPOWER, 2, SMTO_ABORTIFHUNG, 2000, @MessageResult) <> 0;
    end;
    if not Result then
    begin
      ErrorText := SysErrorMessage(GetLastError);
      if GetLastError = ERROR_SUCCESS then ErrorText := '系统拒绝或未响应操作请求。';
    end;
  finally
    if Token <> 0 then
    begin
      AdjustTokenPrivileges(Token, False, Previous, 0, nil, ReturnLength);
      CloseHandle(Token);
    end;
  end;
end;

end.
