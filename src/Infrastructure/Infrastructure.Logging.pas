unit Infrastructure.Logging;

interface

uses
  System.SysUtils;

type
  TLogLevel = (llInfo, llWarning, llError);

procedure LogEvent(const Level: TLogLevel; const EventId, MessageText: string);
procedure LogException(const EventId: string; const Error: Exception);
function LogDirectory: string;
procedure ExportDiagnosticPackage(const FileName: string);

implementation

uses
  System.IOUtils, System.DateUtils, System.SyncObjs, System.Zip, System.Classes,
  Infrastructure.PlatformFiles;

var
  LogLock: TCriticalSection;

function RedactText(const Value: string): string;
var
  HomePath: string;
begin
  Result := Value;
  HomePath := TPath.GetHomePath;
  if HomePath <> '' then
    Result := StringReplace(Result, HomePath, '%USERPROFILE%', [rfReplaceAll, rfIgnoreCase]);
end;

procedure PruneLogs;
var
  FileName: string;
  Cutoff: TDateTime;
begin
  Cutoff := IncDay(Date, -14);
  for FileName in TDirectory.GetFiles(LogDirectory, '*.log') do
    if TFile.GetLastWriteTime(FileName) < Cutoff then
      TFile.Delete(FileName);
end;

function LogDirectory: string;
begin
  Result := DefaultLogDirectory;
  TDirectory.CreateDirectory(Result);
end;

function LevelText(const Level: TLogLevel): string;
begin
  case Level of
    llInfo: Result := 'INFO';
    llWarning: Result := 'WARN';
  else
    Result := 'ERROR';
  end;
end;

procedure LogEvent(const Level: TLogLevel; const EventId, MessageText: string);
var
  FileName, Line: string;
begin
  FileName := TPath.Combine(LogDirectory, FormatDateTime('yyyymmdd', TTimeZone.Local.ToUniversalTime(Now)) + '.log');
  Line := Format('%s [%s] %s %s', [DateToISO8601(TTimeZone.Local.ToUniversalTime(Now), True),
    LevelText(Level), EventId, MessageText]) + sLineBreak;
  LogLock.Acquire;
  try
    TFile.AppendAllText(FileName, RedactText(Line), TEncoding.UTF8);
    PruneLogs;
  finally
    LogLock.Release;
  end;
end;

procedure ExportDiagnosticPackage(const FileName: string);
var
  Archive: TZipFile;
  LogFile, SummaryFile: string;
  Summary: TStringList;
  Architecture: string;
begin
  LogLock.Acquire;
  try
    SummaryFile := TPath.Combine(TPath.GetTempPath, TGUID.NewGuid.ToString + '.txt');
    Summary := TStringList.Create;
    try
      Summary.Add('ICOStart diagnostic package');
      Summary.Add('createdUtc=' + DateToISO8601(TTimeZone.Local.ToUniversalTime(Now), True));
      Summary.Add('os=' + TOSVersion.ToString);
      {$IFDEF CPUARM64}
      Architecture := 'arm64';
      {$ELSE}
      if SizeOf(Pointer) = 8 then Architecture := 'x64' else Architecture := 'x86';
      {$ENDIF}
      Summary.Add('processArchitecture=' + Architecture);
      Summary.Add('content=logs-and-environment-only');
      Summary.SaveToFile(SummaryFile, TEncoding.UTF8);
      Archive := TZipFile.Create;
      try
        Archive.Open(FileName, zmWrite);
        Archive.Add(SummaryFile, 'environment.txt');
        for LogFile in TDirectory.GetFiles(LogDirectory, '*.log') do
          Archive.Add(LogFile, 'logs/' + ExtractFileName(LogFile));
      finally
        Archive.Free;
      end;
    finally
      Summary.Free;
      if TFile.Exists(SummaryFile) then TFile.Delete(SummaryFile);
    end;
  finally
    LogLock.Release;
  end;
end;

procedure LogException(const EventId: string; const Error: Exception);
begin
  LogEvent(llError, EventId, Error.ClassName + ': ' + Error.Message);
end;

initialization
  LogLock := TCriticalSection.Create;

finalization
  LogLock.Free;

end.
