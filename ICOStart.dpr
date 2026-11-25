program ICOStart;

uses
  System.SysUtils, System.IOUtils,
  Vcl.Forms,
  Winapi.Windows, Winapi.Messages,
  App.MainForm in 'src\App\App.MainForm.pas',
  Services.Backup in 'src\Services\Services.Backup.pas',
  Infrastructure.Logging in 'src\Infrastructure\Infrastructure.Logging.pas',
  Infrastructure.Startup in 'src\Infrastructure\Infrastructure.Startup.pas',
  Infrastructure.SystemActions in 'src\Infrastructure\Infrastructure.SystemActions.pas';

{$R ICOStart.res}

var
  ExistingICOStartWindow: HWND;

function FindICOStartWindowProc(const WindowHandle: HWND; const Param: LPARAM): BOOL; stdcall;
var
  WindowCaption: array[0..255] of Char;
begin
  Result := True;
  if GetWindowText(WindowHandle, WindowCaption, Length(WindowCaption)) = 0 then Exit;
  if SameText(WindowCaption, 'ICOStart') then
  begin
    ExistingICOStartWindow := WindowHandle;
    Result := False;
  end;
end;

function FindExistingICOStartWindow: HWND;
begin
  Result := FindWindow('ICOStart.MainWindow', nil);
  if Result = 0 then Result := FindWindow(nil, 'ICOStart');
  if Result <> 0 then Exit;
  ExistingICOStartWindow := 0;
  EnumWindows(@FindICOStartWindowProc, 0);
  Result := ExistingICOStartWindow;
end;

begin
  try
    var Mutex := CreateMutex(nil, True, 'Local\ICOStart.SingleInstance');
    if Mutex = 0 then RaiseLastOSError;
    if GetLastError = ERROR_ALREADY_EXISTS then
    begin
      var Command: string;
      if ParamCount > 0 then Command := ParamStr(1) else Command := '--show';
var Target := FindExistingICOStartWindow;
       if Target <> 0 then
       begin
         var CopyData: TCOPYDATASTRUCT;
         var IgnoredResult: DWORD_PTR;
         FillChar(CopyData, SizeOf(CopyData), 0);
         CopyData.cbData := DWORD((Length(Command) + 1) * SizeOf(Char));
         CopyData.lpData := PChar(Command);
         PostMessage(Target, WM_APP + 418, 0, 0);
         SendMessageTimeout(Target, WM_COPYDATA, 0, LPARAM(@CopyData),
           SMTO_ABORTIFHUNG, 1200, @IgnoredResult);
       end;
       CloseHandle(Mutex);
      Exit;
    end;
    Application.Initialize;
    Application.MainFormOnTaskbar := False;
    SetProcessDPIAware;
    Application.CreateForm(TMainForm, MainForm);
    if ParamCount > 0 then MainForm.ProcessStartupCommand(ParamStr(1));
    Application.Run;
    CloseHandle(Mutex);
  except
    on E: Exception do
    begin
      LogException('APP-START-001', E);
      MessageBox(0, PChar(E.Message), 'ICOStart ???????', MB_ICONERROR or MB_OK);
    end;
  end;
end.
