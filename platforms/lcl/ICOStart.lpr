program ICOStart;

{$mode objfpc}{$H+}{$codepage utf8}

uses
  Interfaces, Forms, Launcher;

begin
  RequireDerivedFormResource := False;
  Application.Initialize;
  Application.Title := 'ICOStart';
  Application.CreateForm(TLauncher, MainWindow);
  Application.Run;
end.
