program ICOStart;

{$mode objfpc}{$H+}{$codepage utf8}
{$ifdef darwin}{$linkframework UserNotifications}{$endif}

uses
  Interfaces, Forms, SysUtils, Launcher;

begin
  RequireDerivedFormResource := False;
  Application.Initialize;
  Application.Title := 'ICOStart';
  try
    Application.CreateForm(TLauncher, MainWindow);
  except
    on E: Exception do
    begin
      WriteLn(StdErr, E.ClassName, ': ', E.Message);
      if GetEnvironmentVariable('ICOSTART_GUI_TEST') = '1' then Halt(1);
      raise;
    end;
  end;
  Application.Run;
end.
