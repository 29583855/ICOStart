program WindowMoveSmoke;

{$APPTYPE CONSOLE}
{$R '..\ICOStart.res'}

uses
  Winapi.Windows, Winapi.Messages, System.SysUtils, System.Types, System.IOUtils,
  Vcl.Forms, App.MainForm;

// 2026-12-18：验证主窗真实消息处理，失败时向命令行报告断言。
procedure Check(const Condition: Boolean; const Reason: string);
begin
  if not Condition then raise Exception.Create(Reason);
end;

// 2026-12-18：模拟系统移动循环，确认拖动中的矩形未经吸附修改。
procedure MoveToX(const Panel: TMainForm; const X: Integer);
var
  Proposed: TRect;
begin
  Panel.Perform(WM_ENTERSIZEMOVE, 0, 0);
  Proposed := Rect(X, Panel.Top, X + Panel.Width, Panel.Top + Panel.Height);
  Panel.Perform(WM_MOVING, 0, LPARAM(@Proposed));
  Check((Proposed.Left = X) and (Proposed.Top = Panel.Top), 'Drag rectangle changed');
  Panel.BoundsRect := Proposed;
  Panel.Perform(WM_EXITSIZEMOVE, 0, 0);
end;

// 2026-12-18：在临时配置下检查重启贴边、短拖、反向吸附和调整宽度。
procedure CheckWindowMove;
var
  Panel: TMainForm;
  Area: TRect;
  Gap, Origin: Integer;
begin
  Application.Initialize;
  Area := Screen.PrimaryMonitor.WorkareaRect;
  Origin := Area.Left;
  Panel := TMainForm.Create(nil);
  try
    Gap := MulDiv(6, GetDpiForWindow(Panel.Handle), 96);
    Panel.SetBounds(Origin + 100, Area.Top + 60, 480, 400);
    MoveToX(Panel, Origin + Gap);
    Check(Panel.Left = Origin, 'Approach did not snap on release');
  finally
    Panel.Free;
  end;
  Panel := TMainForm.Create(nil);
  try
    Check(Panel.Left = Origin, 'Startup lost docked position');
    Check(Panel.Perform(WM_NCHITTEST, 0, MakeLParam(Origin + 80, Panel.Top + Gap * 3)) =
      HTCAPTION, 'Title cannot move');
    Check(Panel.Perform(WM_NCHITTEST, 0, MakeLParam(Origin + 80, Panel.Top + 1)) =
      HTTOP, 'Top resize lost');
    MoveToX(Panel, Origin + Gap);
    Check(Panel.Left = Origin + Gap, 'Short drag snapped back');
  finally
    Panel.Free;
  end;
  Panel := TMainForm.Create(nil);
  try
    Check(Panel.Left = Origin + Gap, 'Startup lost detached position');
    Panel.Perform(WM_ENTERSIZEMOVE, 0, 0);
    Panel.SetBounds(Origin + 1, Panel.Top, Panel.Width + Gap - 1, Panel.Height);
    Panel.Perform(WM_EXITSIZEMOVE, 0, 0);
    Check(Panel.Left = Origin + 1, 'Resize triggered snap');
  finally
    Panel.Free;
  end;
end;

var
  TestRoot: string;
begin
  try
    TestRoot := TPath.Combine(TPath.GetTempPath, 'ICOStart-move-' + TGUID.NewGuid.ToString);
    TDirectory.CreateDirectory(TestRoot);
    try
      if not SetEnvironmentVariable('LOCALAPPDATA', PChar(TestRoot)) then RaiseLastOSError;
      CheckWindowMove;
    finally
      TDirectory.Delete(TestRoot, True);
    end;
    Writeln('PASS WindowMoveSmoke: title hit, moving, release, restart and resizing');
  except
    on E: Exception do
    begin
      Writeln(E.Message);
      Halt(1);
    end;
  end;
end.
