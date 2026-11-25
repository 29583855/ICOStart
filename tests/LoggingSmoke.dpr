program LoggingSmoke;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.IOUtils, System.Zip,
  Infrastructure.Logging in 'src\Infrastructure\Infrastructure.Logging.pas';

var
  Files: TArray<string>;
  FileName, Content, PackageFile: string;
  Archive: TZipFile;
begin
  LogEvent(llInfo, 'TEST-LOG-001', 'logging smoke test');
  Files := TDirectory.GetFiles(LogDirectory, '*.log');
  if Length(Files) = 0 then
    raise Exception.Create('Log file was not created.');
  FileName := Files[High(Files)];
  Content := TFile.ReadAllText(FileName, TEncoding.UTF8);
  if Pos('TEST-LOG-001 logging smoke test', Content) = 0 then
    raise Exception.Create('Expected log event was not found.');
  PackageFile := TPath.Combine(TPath.GetTempPath, 'ICOStart-LoggingSmoke.zip');
  if TFile.Exists(PackageFile) then TFile.Delete(PackageFile);
  ExportDiagnosticPackage(PackageFile);
  Archive := TZipFile.Create;
  try
    Archive.Open(PackageFile, zmRead);
    if Archive.IndexOf('environment.txt') < 0 then
      raise Exception.Create('Diagnostic environment summary was not exported.');
  finally
    Archive.Free;
    if TFile.Exists(PackageFile) then TFile.Delete(PackageFile);
  end;
  Writeln('Logging smoke test passed.');
end.
