unit Infrastructure.Shortcuts;

interface

uses
  System.SysUtils;

type
  TShortcutInfo = record
    Target: string;
    Arguments: string;
    WorkingDirectory: string;
    IconPath: string;
    IconIndex: Integer;
  end;

function TryResolveShortcut(const FileName: string; out Info: TShortcutInfo): Boolean;
function TryResolveInternetShortcut(const FileName: string; out Url: string): Boolean;
procedure CreateApplicationShortcut(const FileName, Target, Arguments: string);

implementation

uses
  Winapi.Windows, Winapi.ActiveX, Winapi.ShlObj, System.Win.ComObj, System.IniFiles;

function TryResolveShortcut(const FileName: string; out Info: TShortcutInfo): Boolean;
var
  ShellLink: IShellLinkW;
  PersistFile: IPersistFile;
  FindData: TWin32FindDataW;
  Target, Arguments, WorkingDirectory, IconPath: array[0..MAX_PATH - 1] of WideChar;
  IconIndex: Integer;
  ComResult: HRESULT;
begin
  Result := False;
  FillChar(Info, SizeOf(Info), 0);
  if not SameText(ExtractFileExt(FileName), '.lnk') then Exit;
  ComResult := CoInitializeEx(nil, COINIT_APARTMENTTHREADED);
  try
    if Failed(CoCreateInstance(CLSID_ShellLink, nil, CLSCTX_INPROC_SERVER,
      IShellLinkW, ShellLink)) then Exit;
    PersistFile := ShellLink as IPersistFile;
    if Failed(PersistFile.Load(PWideChar(FileName), STGM_READ)) then Exit;
    FillChar(FindData, SizeOf(FindData), 0);
    if Failed(ShellLink.GetPath(Target, Length(Target), FindData, SLGP_RAWPATH)) then Exit;
    ShellLink.GetArguments(Arguments, Length(Arguments));
    ShellLink.GetWorkingDirectory(WorkingDirectory, Length(WorkingDirectory));
    ShellLink.GetIconLocation(IconPath, Length(IconPath), IconIndex);
    Info.Target := Target;
    Info.Arguments := Arguments;
    Info.WorkingDirectory := WorkingDirectory;
    Info.IconPath := IconPath;
    Info.IconIndex := IconIndex;
    Result := Info.Target <> '';
  finally
    if Succeeded(ComResult) then CoUninitialize;
  end;
end;

function TryResolveInternetShortcut(const FileName: string; out Url: string): Boolean;
var
  Ini: TMemIniFile;
begin
  Result := False;
  Url := '';
  if not SameText(ExtractFileExt(FileName), '.url') then Exit;
  Ini := TMemIniFile.Create(FileName, TEncoding.UTF8);
  try
    Url := Trim(Ini.ReadString('InternetShortcut', 'URL', ''));
    Result := Url <> '';
  finally
    Ini.Free;
  end;
end;

procedure CreateApplicationShortcut(const FileName, Target, Arguments: string);
var
  ShellLink: IShellLinkW;
  PersistFile: IPersistFile;
  ComResult: HRESULT;
begin
  if (Trim(FileName) = '') or (Trim(Target) = '') then
    raise Exception.Create('Shortcut path and target are required.');
  ForceDirectories(ExtractFileDir(FileName));
  ComResult := CoInitializeEx(nil, COINIT_APARTMENTTHREADED);
  try
    OleCheck(CoCreateInstance(CLSID_ShellLink, nil, CLSCTX_INPROC_SERVER,
      IShellLinkW, ShellLink));
    OleCheck(ShellLink.SetPath(PWideChar(Target)));
    OleCheck(ShellLink.SetArguments(PWideChar(Arguments)));
    OleCheck(ShellLink.SetWorkingDirectory(PWideChar(ExtractFileDir(Target))));
    OleCheck(ShellLink.SetIconLocation(PWideChar(Target), 0));
    PersistFile := ShellLink as IPersistFile;
    OleCheck(PersistFile.Save(PWideChar(FileName), True));
  finally
    if Succeeded(ComResult) then CoUninitialize;
  end;
end;

end.
