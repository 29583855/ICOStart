unit Launcher;

{$mode objfpc}{$H+}{$codepage utf8}

interface

uses
  Classes, SysUtils, Forms, Controls, StdCtrls, ExtCtrls, Dialogs, ComCtrls,
  fpjson, jsonparser, LCLIntf, LazUTF8, Clipbrd, BaseUnix, Process
  {$ifdef darwin}, Graphics, Menus, Math, Types, LCLType{$endif};

type
  TLauncher = class(TForm)
  private
    Tabs: TTabControl;
    Categories: TStringList;
    Entries: TListBox;
    Search: TEdit;
    Up: TButton;
    Profile: TJSONObject;
    Folder, StorePath: string;
    {$ifdef darwin}
    {$I macpanel-fields.inc}
    {$endif}
    procedure Rebuild;
    procedure RefreshList(Sender: TObject);
    procedure ChangeCategory(Sender: TObject);
    procedure ActivateItem(Sender: TObject);
    procedure GoUp(Sender: TObject);
    procedure AddFile(Sender: TObject);
    procedure BindFile(Sender: TObject);
    procedure ImportData(Sender: TObject);
    procedure ExportData(Sender: TObject);
    procedure SaveDraft(Draft: TJSONObject);
    procedure Smoke(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

var
  MainWindow: TLauncher;

implementation

const
  PlatformKey = {$ifdef darwin}'macos'{$else}'linux'{$endif};

// 2026-12-06：读取完整配置并检查栏目、项目的基本结构，保留扩展字段。
function ReadProfile(const Path: string): TJSONObject;
var
  Stream: TFileStream;
  Data: TJSONData;
  Key: string;
  Rows: TJSONArray;
  I: Integer;
begin
  Stream := TFileStream.Create(Path, fmOpenRead or fmShareDenyWrite);
  try
    if Stream.Size > 10 * 1024 * 1024 then raise Exception.Create('配置超过 10 MB');
    Data := GetJSON(Stream);
    try
      Result := Data as TJSONObject;
      if Result.Get('schemaVersion', 1) <> 1 then raise Exception.Create('配置版本不兼容');
      for Key in ['categories', 'items'] do
      begin
        Rows := Result.Arrays[Key];
        for I := 0 to Rows.Count - 1 do
          if (Rows.Objects[I].Get('id', '') = '') or (Rows.Objects[I].Get('name', '') = '') then
            raise Exception.Create('栏目或项目缺少名称或 ID');
      end;
      Data := nil;
    finally
      Data.Free;
    end;
  finally
    Stream.Free;
  end;
end;

// 2026-12-06：创建本机绑定对象，遇到已有的非对象字段时报告格式错误。
function ChildObject(Parent: TJSONObject; const Key: string): TJSONObject;
begin
  if Parent.Find(Key) = nil then Parent.Add(Key, TJSONObject.Create);
  Result := Parent.Objects[Key];
end;

// 2026-12-06：优先显示当前系统的路径，未绑定时显示原始目标。
function TargetOf(Item: TJSONObject): string;
var
  Bound: TJSONData;
begin
  Result := Item.Get('target', '');
  Bound := Item.FindPath('legacyMetadata.icostartDesktopBindings.' + PlatformKey + '.target');
  if Bound <> nil then Result := Bound.AsString;
end;

// 2026-12-06：为普通条目和栏目做稳定排序，序号相同时保留配置顺序。
procedure InsertSorted(Strings: TStrings; Row: TJSONObject);
var
  Index: Integer;
begin
  Index := Strings.Count;
  while (Index > 0) and (TJSONObject(Strings.Objects[Index - 1]).Get('sortOrder', 0) >
    Row.Get('sortOrder', 0)) do Dec(Index);
  Strings.InsertObject(Index, Row.Get('name', ''), Row);
end;

// 2026-12-06：初始化原生窗口、用户配置与各操作入口。
constructor TLauncher.Create(AOwner: TComponent);
var
  {$ifndef darwin}Bar: TPanel;{$endif}
  Base: string;
  Timer: TTimer;

  {$ifndef darwin}
  // 2026-12-06：在底部栏创建按文字宽度排列的操作按钮。
  function Button(const Title: string; Handler: TNotifyEvent): TButton;
  begin
    Result := TButton.Create(Self);
    Result.Parent := Bar;
    Result.AutoSize := True;
    Result.Caption := Title;
    Result.OnClick := Handler;
  end;
  {$endif}

begin
  inherited CreateNew(AOwner);
  Caption := 'ICOStart';
  Position := poScreenCenter;
  {$ifdef darwin}
  InitMacPanel;
  {$else}
  SetBounds(0, 0, 620, 410);
  Constraints.MinWidth := 520;
  Constraints.MinHeight := 240;
  Bar := TPanel.Create(Self);
  Bar.Parent := Self;
  Bar.Align := alBottom;
  Bar.Height := 44;
  Bar.ChildSizing.Layout := cclLeftToRightThenTopToBottom;
  Bar.ChildSizing.ControlsPerLine := 6;
  Bar.ChildSizing.HorizontalSpacing := 4;
  Search := TEdit.Create(Self);
  Search.Parent := Bar;
  Search.Width := 146;
  Search.TextHint := '搜索名称或路径';
  Search.OnChange := @RefreshList;
  Up := Button('上一级', @GoUp);
  Button('添加', @AddFile);
  Button('重新定位', @BindFile);
  Button('导入', @ImportData);
  Button('导出备份', @ExportData);
  Tabs := TTabControl.Create(Self);
  Tabs.Parent := Self;
  Tabs.Align := alClient;
  Entries := TListBox.Create(Self);
  Entries.Parent := Tabs;
  Entries.Align := alClient;
  Entries.OnDblClick := @ActivateItem;
  {$endif}
  {$ifdef darwin}
  Base := GetUserDir + 'Library/Application Support';
  {$else}
  Base := GetEnvironmentVariable('XDG_CONFIG_HOME');
  if (Base = '') or (Base[1] <> '/') then Base := GetUserDir + '.config';
  {$endif}
  StorePath := IncludeTrailingPathDelimiter(Base) + 'ICOStart/profiles/default/profile.json';
  if FileExists(StorePath) then Profile := ReadProfile(StorePath)
  else Profile := GetJSON('{"schemaVersion":1,"categories":[{"id":"default","name":"常用"}],"items":[]}') as TJSONObject;
  Categories := TStringList.Create;
  Rebuild;
  Tabs.OnChange := @ChangeCategory;
  if GetEnvironmentVariable('ICOSTART_GUI_TEST') = '1' then
  begin
    Timer := TTimer.Create(Self);
    Timer.Enabled := False;
    Timer.Interval := 500;
    Timer.OnTimer := @Smoke;
    Timer.Enabled := True;
  end;
end;

// 2026-12-06：配置对象统一管理各栏目和项目数据。
destructor TLauncher.Destroy;
begin
  {$ifdef darwin}FreeMacPanel;{$endif}
  if Assigned(Tabs) then Tabs.OnChange := nil;
  if Assigned(Search) then Search.OnChange := nil;
  Categories.Free;
  FreeAndNil(Profile);
  inherited Destroy;
end;

// 2026-12-06：按配置顺序重建标签并选择保存的栏目。
procedure TLauncher.Rebuild;
var
  Rows: TJSONArray;
  I, Selected: Integer;
begin
  Rows := Profile.Arrays['categories'];
  Categories.Clear;
  Tabs.OnChange := nil;
  Tabs.Tabs.BeginUpdate;
  try
    for I := 0 to Rows.Count - 1 do InsertSorted(Categories, Rows.Objects[I]);
    Tabs.Tabs.Clear;
    Selected := 0;
    for I := 0 to Categories.Count - 1 do
    begin
      Tabs.Tabs.Add(Categories[I]);
      if TJSONObject(Categories.Objects[I]).Get('id', '') = Profile.Get('lastCategoryId', '') then Selected := I;
    end;
  finally
    Tabs.Tabs.EndUpdate;
  end;
  if Categories.Count > 0 then Tabs.TabIndex := Selected;
  Tabs.OnChange := @ChangeCategory;
  ChangeCategory(nil);
end;

// 2026-12-06：切换栏目后返回根目录并清空搜索。
procedure TLauncher.ChangeCategory(Sender: TObject);
begin
  Folder := '';
  Search.Clear;
  RefreshList(nil);
end;

// 2026-12-06：浏览直接子项，键入关键词后在整个当前栏目内搜索。
procedure TLauncher.RefreshList(Sender: TObject);
var
  Rows: TJSONArray;
  Row: TJSONObject;
  Category, Query: string;
  I: Integer;
begin
  {$ifdef darwin}Page := 0; Hover := -1; Surface.Invalidate;{$endif}
  Entries.Clear;
  Up.Enabled := Folder <> '';
  if Tabs.TabIndex < 0 then Exit;
  Category := TJSONObject(Categories.Objects[Tabs.TabIndex]).Get('id', '');
  Query := UTF8LowerCase(Trim(Search.Text));
  Rows := Profile.Arrays['items'];
  for I := 0 to Rows.Count - 1 do
  begin
    Row := Rows.Objects[I];
    if Row.Get('categoryId', '') <> Category then Continue;
    if Query = '' then
    begin
      if Row.Get('parentFolderId', '') <> Folder then Continue;
    end
    {$ifdef darwin}
    else if Pos(Query, UTF8LowerCase(DisplayName(Row))) = 0 then Continue;
    {$else}
    else if Pos(Query, UTF8LowerCase(Row.Get('name', '') + ' ' + TargetOf(Row))) = 0 then Continue;
    {$endif}
    InsertSorted(Entries.Items, Row);
  end;
end;

// 2026-12-06：双击进入面板目录、复制文本或交给系统打开本机文件和网址。
procedure TLauncher.ActivateItem(Sender: TObject);
var
  Row: TJSONObject;
  Kind, Target: string;
begin
  if Entries.ItemIndex < 0 then Exit;
  Row := TJSONObject(Entries.Items.Objects[Entries.ItemIndex]);
  Kind := Row.Get('kind', 'file');
  Target := TargetOf(Row);
  if (Kind = 'folder') and (Row.Get('target', '') = '') then
  begin
    Folder := Row.Get('id', '');
    Search.Clear;
    RefreshList(nil);
  end
  else if Kind = 'text' then Clipboard.AsText := Target
  else if (Kind = 'url') and ((Pos('https://', LowerCase(Target)) = 1) or
    (Pos('http://', LowerCase(Target)) = 1)) then
  begin
    if not OpenURL(Target) then ShowMessage('无法打开网址');
  end
  else if ((Kind = 'file') or (Kind = 'folder')) and
    (FileExists(Target) or DirectoryExists(Target)) then
  begin
    if (Kind = 'file') and (fpAccess(Target, X_OK) = 0) and not DirectoryExists(Target) then
    begin
      with TProcess.Create(nil) do
      try
        Executable := Target;
        Execute;
      finally
        Free;
      end;
    end
    else if not OpenDocument(Target) then ShowMessage('系统无法打开此项目');
  end
  else ShowMessage('此目标无法在本机打开。请选择文件类项目并使用“重新定位”。');
end;

// 2026-12-06：利用父目录标识返回上一层。
procedure TLauncher.GoUp(Sender: TObject);
var
  Rows: TJSONArray;
  I: Integer;
begin
  Rows := Profile.Arrays['items'];
  for I := 0 to Rows.Count - 1 do
    if Rows.Objects[I].Get('id', '') = Folder then
    begin
      Folder := Rows.Objects[I].Get('parentFolderId', '');
      Break;
    end;
  Search.Clear;
  RefreshList(nil);
end;

// 2026-12-06：先写同目录临时文件，再替换旧配置，成功后刷新当前模型。
procedure TLauncher.SaveDraft(Draft: TJSONObject);
var
  Temp, Bytes: string;
  Stream: TFileStream;
begin
  if not ForceDirectories(ExtractFileDir(StorePath)) then raise Exception.Create('无法创建配置目录');
  Temp := GetTempFileName(ExtractFileDir(StorePath), 'ico');
  try
    Stream := TFileStream.Create(Temp, fmCreate);
    try
      Bytes := Draft.FormatJSON;
      Stream.WriteBuffer(Bytes[1], Length(Bytes));
    finally
      Stream.Free;
    end;
    if not RenameFile(Temp, StorePath) then raise Exception.Create('无法保存配置');
    Entries.Clear;
    Draft := Draft.Clone as TJSONObject;
    Profile.Free;
    Profile := Draft;
    Rebuild;
  finally
    if FileExists(Temp) then DeleteFile(Temp);
  end;
end;

// 2026-12-06：把所选文件添加到当前面板目录，保留原配置的其他字段。
procedure TLauncher.AddFile(Sender: TObject);
var
  Dialog: TOpenDialog;
  Draft, Row: TJSONObject;
  Id: TGUID;
  Category: string;
begin
  if Tabs.TabIndex < 0 then Exit;
  Category := TJSONObject(Categories.Objects[Tabs.TabIndex]).Get('id', '');
  Dialog := TOpenDialog.Create(Self);
  try
    if not Dialog.Execute then Exit;
    {$ifdef darwin}AddMacTarget(Dialog.FileName, Category); Exit;{$endif}
    Draft := Profile.Clone as TJSONObject;
    try
      CreateGUID(Id);
      Row := TJSONObject.Create(['id', GUIDToString(Id), 'categoryId', Category,
        'name', ExtractFileName(Dialog.FileName), 'target', Dialog.FileName, 'kind', 'file',
        'parentFolderId', Folder, 'sortOrder', Draft.Arrays['items'].Count]);
      Draft.Arrays['items'].Add(Row);
      Draft.Strings['lastCategoryId'] := Category;
      SaveDraft(Draft);
    finally
      Draft.Free;
    end;
  finally
    Dialog.Free;
  end;
end;

// 2026-12-06：仅写入本机路径绑定，保留原 Windows 路径、其他平台及启动参数。
procedure TLauncher.BindFile(Sender: TObject);
var
  Dialog: TOpenDialog;
  Draft, Row, Binding: TJSONObject;
  I: Integer;
begin
  if Entries.ItemIndex < 0 then Exit;
  Row := TJSONObject(Entries.Items.Objects[Entries.ItemIndex]);
  if Row.Get('kind', 'file') <> 'file' then Exit;
  Dialog := TOpenDialog.Create(Self);
  try
    if not Dialog.Execute then Exit;
    Draft := Profile.Clone as TJSONObject;
    try
      for I := 0 to Draft.Arrays['items'].Count - 1 do
        if Draft.Arrays['items'].Objects[I].Get('id', '') = Row.Get('id', '') then
        begin
          Binding := ChildObject(Draft.Arrays['items'].Objects[I], 'legacyMetadata');
          ChildObject(ChildObject(Binding, 'icostartDesktopBindings'), PlatformKey).Strings['target'] := Dialog.FileName;
          Break;
        end;
      SaveDraft(Draft);
    finally
      Draft.Free;
    end;
  finally
    Dialog.Free;
  end;
end;

// 2026-12-06：调用同一分发包内的备份程序，不经过外壳解释路径。
procedure BackupCommand(const Args: array of string);
var
  Output: string;
begin
  if not RunCommand(ExtractFilePath(ExpandFileName(ParamStr(0))) + 'icostart-backup', Args, Output,
    [poStderrToOutPut]) then raise Exception.Create('备份操作失败。' + LineEnding + Output);
end;

// 2026-12-06：导入 JSON 或经校验的备份草稿，确认后才替换现有配置。
procedure TLauncher.ImportData(Sender: TObject);
var
  Dialog: TOpenDialog;
  Temp, Path: string;
  Draft: TJSONObject;
begin
  Dialog := TOpenDialog.Create(Self);
  Temp := '';
  try
    Dialog.Filter := 'ICOStart 配置和备份|*.json;*.icostart-backup';
    if not Dialog.Execute then Exit;
    if MessageDlg('导入', '替换当前面板配置？', mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
    Path := Dialog.FileName;
    if SameText(ExtractFileExt(Path), '.icostart-backup') then
    begin
      Temp := GetTempFileName;
      BackupCommand(['import', Path, Temp, ExtractFileDir(StorePath) + '/assets']);
      Path := Temp;
    end;
    Draft := ReadProfile(Path);
    try
      SaveDraft(Draft);
    finally
      Draft.Free;
    end;
  finally
    if Temp <> '' then DeleteFile(Temp);
    Dialog.Free;
  end;
end;

// 2026-12-06：按 Windows 原生备份协议导出配置和关联资源。
procedure TLauncher.ExportData(Sender: TObject);
var
  Dialog: TSaveDialog;
begin
  Dialog := TSaveDialog.Create(Self);
  try
    Dialog.Filter := 'ICOStart 备份|*.icostart-backup';
    Dialog.DefaultExt := 'icostart-backup';
    Dialog.Options := Dialog.Options + [ofOverwritePrompt];
    if not Dialog.Execute then Exit;
    if not FileExists(StorePath) then SaveDraft(Profile);
    BackupCommand(['export', StorePath, Dialog.FileName, ExtractFileDir(StorePath) + '/assets']);
  finally
    Dialog.Free;
  end;
end;

// 2026-12-06：在原生事件循环中核实主窗口可见及样本导航、排序和搜索。
procedure TLauncher.Smoke(Sender: TObject);
begin
  TTimer(Sender).Enabled := False;
  try
    if not (Showing and HandleAllocated) then raise Exception.Create('窗口尚未显示');
    if (Tabs.Tabs.Count <> 2) or (Tabs.Tabs[0] <> '办公 工具') or (Entries.Items.Count <> 1) then
      raise Exception.Create('栏目或根项目不匹配');
    Entries.ItemIndex := 0;
    ActivateItem(nil);
    if (Entries.Items.Count <> 2) or (Entries.Items[0] <> '编辑器') then raise Exception.Create('子项排序不匹配');
    GoUp(nil);
    {$ifdef darwin}Search.Text := '文档';{$else}Search.Text := '版本 2';{$endif}
    if (Entries.Items.Count <> 1) or (Entries.Items[0] <> '文档') then raise Exception.Create('中文搜索未命中');
    Tabs.TabIndex := 1;
    ChangeCategory(nil);
    if Entries.Items.Count <> 0 then raise Exception.Create('空栏目显示异常');
    {$ifdef darwin}TestMacPanel;{$endif}
    WriteLn('PASS: native form visible, category, folder, order, Unicode search, empty category');
    Application.Terminate;
  except
    on E: Exception do begin WriteLn(StdErr, E.Message); Halt(1); end;
  end;
end;

{$ifdef darwin}
{$I macpanel.inc}
{$endif}

end.
