program SystemActionsSmoke;

uses
  System.SysUtils,
  Infrastructure.SystemActions in 'src\Infrastructure\Infrastructure.SystemActions.pas';

var
  Action: TSystemAction;
  Info: TSystemActionInfo;
begin
  for Action := Low(TSystemAction) to High(TSystemAction) do
  begin
    Info := GetSystemActionInfo(Action);
    if not Info.RequiresConfirmation then
      raise Exception.Create('System action must require confirmation.');
    if CanExecuteSystemAction(Action, False) then
      raise Exception.Create('System action is executable without confirmation.');
    if (Info.AuditEventId = '') then
      raise Exception.Create('System action lacks an audit event identifier.');
    if Info.IsAvailable and (not CanExecuteSystemAction(Action, True)) then
      raise Exception.Create('Available confirmed system action was rejected.');
  end;
  Writeln('PASS');
end.
