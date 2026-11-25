unit Infrastructure.SystemLinks;

interface

uses
  System.Generics.Collections;

type
  TSystemLinkRisk = (slrSafeLink, slrConfirmationRequired, slrUnsupported);
  TSystemLinkKind = (slkLaunch, slkPower, slkVolume, slkScreenSaver, slkUnavailable);

  TSystemLink = record
    Section: string;
    Caption: string;
    Command: string;
    IconKey: string;
    Risk: TSystemLinkRisk;
    Id: string;
    Kind: TSystemLinkKind;
    Target: string;
    Arguments: string;
    UnavailableReason: string;
  end;

function LoadSystemLinks(const FileName: string): TArray<TSystemLink>;
function IsSafeSystemLink(const Link: TSystemLink): Boolean;
function TryMapModernSettings(const LegacyCommand: string; out Uri: string): Boolean;
function SystemLinksResourcePath: string;
function FindSystemLink(const Target: string; out Link: TSystemLink): Boolean;

implementation

uses
  System.SysUtils, System.IOUtils, System.Classes;

// 2026-11-14：程序与测试使用同一份自带目录，不依赖用户的原始 VStart6 文件夹。
function SystemLinksResourcePath: string;
var
  Folder, Candidate: string;
  I: Integer;
begin
  Folder := ExtractFilePath(ParamStr(0));
  for I := 0 to 5 do
  begin
    Candidate := TPath.Combine(Folder, 'resources\System\SysLink.zh-cn.vs');
    if TFile.Exists(Candidate) then Exit(Candidate);
    Folder := TPath.GetDirectoryName(ExcludeTrailingPathDelimiter(Folder));
  end;
  raise Exception.Create('缺少系统功能资源 resources\System\SysLink.zh-cn.vs。');
end;

// 2026-11-14：保留原始命令，转换为明确的目标及参数；参数型旧功能明确不可用。
procedure ResolveSystemLink(var Link: TSystemLink);
var
  Command, ProgramText: string;
  SpaceIndex: Integer;
begin
  Link.Id := 'systemlink:' + LowerCase(ExtractFileName(Link.IconKey));
  if SameText(Link.Command, '#EmptyRecycle') then Link.Id := 'systemlink:emptyrecycle';
  Link.Kind := slkUnavailable;
  Link.Target := '';
  Link.Arguments := '';
  Link.UnavailableReason := '此旧版功能尚未完成参数和目标选择流程，当前不可用。';
  Command := Link.Command;
  if Command.StartsWith('*') or Command.StartsWith('?') or
    SameText(Command, 'explorer.exe') or SameText(Command, 'cmd.exe') then
  begin
    Link.Kind := slkLaunch;
    if Command.StartsWith('?') then
    begin
      Link.Target := 'control.exe';
      Link.Arguments := Copy(Command, 2, MaxInt);
      if SameText(Command, '?nusrmgr.cpl') then
        Link.Arguments := '/name Microsoft.UserAccounts'
      else if SameText(Command, '?access.cpl') then
        Link.Arguments := '/name Microsoft.EaseOfAccessCenter'
      else if SameText(Command, '?hdwwiz.cpl') then
      begin
        Link.Target := 'mmc.exe';
        Link.Arguments := 'devmgmt.msc';
      end
      else if SameText(Command, '?main.cpl @1,,1') then
        Link.Arguments := 'keyboard';
    end
    else
    begin
      ProgramText := Command;
      if ProgramText.StartsWith('*') then Delete(ProgramText, 1, 1);
      SpaceIndex := Pos(' ', ProgramText);
      if SpaceIndex = 0 then Link.Target := ProgramText
      else
      begin
        Link.Target := Copy(ProgramText, 1, SpaceIndex - 1);
        Link.Arguments := Trim(Copy(ProgramText, SpaceIndex + 1, MaxInt));
      end;
    end;
  end
  else if SameText(Command, '#FolderOption') then
  begin
    Link.Kind := slkLaunch;
    Link.Target := 'control.exe';
    Link.Arguments := '/name Microsoft.FolderOptions';
  end
  else if SameText(Command, '#IE') then
    Link.UnavailableReason := 'Internet Explorer 已退役；不把其他浏览器冒充旧版 IE。'
  else if SameText(Command, '#ShutDown') then Link.Target := 'system:shutdown'
  else if SameText(Command, '#ReBoot') then Link.Target := 'system:restart'
  else if SameText(Command, '#LogOut') then Link.Target := 'system:logoff'
  else if SameText(Command, '#LockMe') then Link.Target := 'system:lock'
  else if SameText(Command, '#Suspend') then Link.Target := 'system:sleep'
  else if SameText(Command, '#Dormancy') then Link.Target := 'system:hibernate'
  else if SameText(Command, '#MonitorOff') then Link.Target := 'system:monitoroff'
  else if SameText(Command, '#ScreenSavers') then
  begin
    Link.Kind := slkScreenSaver;
    Link.Target := 'system:screensaver';
  end
  else if Command.StartsWith('>1') then
  begin
    Link.Kind := slkVolume;
    Link.Target := Command;
  end;
  if Link.Target.StartsWith('system:') and (Link.Kind = slkUnavailable) then
    Link.Kind := slkPower;
  if Link.Kind <> slkUnavailable then Link.UnavailableReason := '';
  if Link.Kind = slkUnavailable then Link.Risk := slrUnsupported
  else if Link.Kind in [slkPower, slkScreenSaver] then Link.Risk := slrConfirmationRequired
  else Link.Risk := slrSafeLink;
end;

function ClassifyRisk(const Command: string): TSystemLinkRisk;
var
  Value: string;
begin
  Value := Trim(Command);
  if (Value = '') or Value.StartsWith('#') or Value.StartsWith('>') then
    Exit(slrConfirmationRequired);
  if Value.StartsWith('*') then
    Exit(slrSafeLink);
  if Value.StartsWith('?') then
    Exit(slrSafeLink);
  if SameText(Value, 'Explorer.exe') or SameText(Value, 'cmd.exe') then
    Exit(slrSafeLink);
  Result := slrUnsupported;
end;

// 2026-11-14：自动识别资源 BOM，读取四组全部条目及原始标识。
function LoadSystemLinks(const FileName: string): TArray<TSystemLink>;
var
  Lines: TStringList;
  CurrentSection: string;
  Line, RawLine: string;
  Parts: TArray<string>;
  Links: TList<TSystemLink>;
  Link: TSystemLink;
begin
  if not TFile.Exists(FileName) then
    raise Exception.Create('System link resource does not exist.');
  Lines := TStringList.Create;
  Links := TList<TSystemLink>.Create;
  try
    Lines.LoadFromFile(FileName, TEncoding.UTF8);
    for RawLine in Lines do
    begin
      Line := Trim(RawLine);
      if Line = '' then Continue;
      if Line.StartsWith('+') then
      begin
        CurrentSection := Copy(Line, 2, MaxInt);
        Continue;
      end;
      Parts := Line.Split(['|']);
      if Length(Parts) <> 3 then Continue;
      Link := Default(TSystemLink);
      Link.Section := CurrentSection;
      Link.Caption := Trim(Parts[0]);
      Link.Command := Trim(Parts[1]);
      Link.IconKey := Trim(Parts[2]);
      Link.Risk := ClassifyRisk(Link.Command);
      ResolveSystemLink(Link);
      Links.Add(Link);
    end;
    Result := Links.ToArray;
  finally
    Links.Free;
    Lines.Free;
  end;
end;

// 2026-11-14：添加、热键和启动共用稳定目录 ID，找不到时不会执行原始脚本。
function FindSystemLink(const Target: string; out Link: TSystemLink): Boolean;
var
  Candidate: TSystemLink;
begin
  Link := Default(TSystemLink);
  for Candidate in LoadSystemLinks(SystemLinksResourcePath) do
    if SameText(Candidate.Id, Target) then
    begin
      Link := Candidate;
      Exit(True);
    end;
  Result := False;
end;

function IsSafeSystemLink(const Link: TSystemLink): Boolean;
begin
  Result := Link.Risk = slrSafeLink;
end;

// 2026-11-14：仅保留语义相符的现代页面映射，键盘不再误跳鼠标页面。
function TryMapModernSettings(const LegacyCommand: string; out Uri: string): Boolean;
var
  Command: string;
begin
  Command := LowerCase(Trim(LegacyCommand));
  Uri := '';
  if Pos('appwiz.cpl', Command) > 0 then Uri := 'ms-settings:appsfeatures'
  else if Pos('powercfg.cpl', Command) > 0 then Uri := 'ms-settings:powersleep'
  else if Pos('ncpa.cpl', Command) > 0 then Uri := 'ms-settings:network-status'
  else if (Pos('main.cpl', Command) > 0) and (Pos('@1', Command) = 0) then Uri := 'ms-settings:mouse'
  else if Pos('timedate.cpl', Command) > 0 then Uri := 'ms-settings:dateandtime'
  else if Pos('sysdm.cpl', Command) > 0 then Uri := 'ms-settings:about'
  else if Pos('desk.cpl', Command) > 0 then Uri := 'ms-settings:display'
  else if Pos('mmsys.cpl', Command) > 0 then Uri := 'ms-settings:sound'
  else if Pos('intl.cpl', Command) > 0 then Uri := 'ms-settings:regionlanguage';
  Result := Uri <> '';
end;

end.
