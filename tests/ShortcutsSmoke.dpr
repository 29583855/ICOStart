program ShortcutsSmoke;

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, System.SysUtils, System.IOUtils,
  Infrastructure.Shortcuts in 'src\Infrastructure\Infrastructure.Shortcuts.pas';

var
  Root, LinkFile, UrlFile, ScriptFile: string;
  Info: TShortcutInfo;
  Url: string;
  I: Integer;
begin
  Root := TPath.Combine(TPath.GetTempPath, 'ICOStart-ShortcutsSmoke');
  if TDirectory.Exists(Root) then TDirectory.Delete(Root, True);
  TDirectory.CreateDirectory(Root);
  LinkFile := TPath.Combine(Root, 'notepad-test.lnk');
  UrlFile := TPath.Combine(Root, 'site.url');
  ScriptFile := TPath.Combine(Root, 'create-link.ps1');
  TFile.WriteAllText(ScriptFile,
    '$w=New-Object -ComObject WScript.Shell' + sLineBreak +
    '$l=$w.CreateShortcut("' + LinkFile + '")' + sLineBreak +
    '$l.TargetPath="$env:WINDIR\System32\notepad.exe"' + sLineBreak +
    '$l.Arguments="/A"' + sLineBreak +
    '$l.WorkingDirectory="$env:WINDIR"' + sLineBreak +
    '$l.Save()', TEncoding.UTF8);
  if TFile.Exists(LinkFile) then TFile.Delete(LinkFile);
  if WinExec(PAnsiChar(AnsiString('powershell -NoProfile -ExecutionPolicy Bypass -File "' + ScriptFile + '"')), SW_HIDE) <= 31 then
    raise Exception.Create('Could not create temporary shortcut.');
  for I := 1 to 30 do
  begin
    if TFile.Exists(LinkFile) and TryResolveShortcut(LinkFile, Info) then Break;
    Sleep(100);
  end;
  if not TFile.Exists(LinkFile) or not TryResolveShortcut(LinkFile, Info) then
    raise Exception.Create('Shortcut did not resolve.');
  if not SameText(ExtractFileName(Info.Target), 'notepad.exe') then
    raise Exception.Create('Shortcut target was incorrect.');
  if Info.Arguments <> '/A' then
    raise Exception.Create('Shortcut arguments were incorrect.');
  TFile.WriteAllText(UrlFile, '[InternetShortcut]' + sLineBreak + 'URL=https://example.com/', TEncoding.UTF8);
  if not TryResolveInternetShortcut(UrlFile, Url) or (Url <> 'https://example.com/') then
    raise Exception.Create('Internet shortcut did not resolve.');
  TDirectory.Delete(Root, True);
  Writeln('Shortcuts smoke test passed.');
end.
