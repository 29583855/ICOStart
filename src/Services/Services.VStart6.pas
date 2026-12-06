unit Services.VStart6;

interface

uses Domain.Model;

procedure ReadVStart6(const Source, AssetRoot: string; const Draft: TProfile);

implementation

uses System.SysUtils, System.Classes, System.IOUtils, System.Variants,
  System.StrUtils, System.Generics.Collections, System.RegularExpressions,
  Winapi.Windows, Winapi.ActiveX, System.Win.ComObj;

const
  ReadMode = STGM_READ or STGM_SHARE_EXCLUSIVE;

// 2026-12-06：每两个字符编码一个字节，每四个字符还原一个 UTF-16 码元。
function DecodeText(const Value: string): string;
const
  Alphabet = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789abcdefghijklmnopqrstuvwxyz';
var
  I, A, B, N, LowByte: Integer;
begin
  if Length(Value) mod 4 <> 0 then raise EReadError.Create('VStart6 文本长度无效。');
  SetLength(Result, Length(Value) div 4);
  LowByte := 0;
  for I := 0 to Length(Value) div 2 - 1 do
  begin
    A := Pos(Value[I * 2 + 1], Alphabet) - 1;
    B := Pos(Value[I * 2 + 2], Alphabet) - 1;
    N := (A + 62 * (B div 8)) xor (B mod 8);
    if (A < 0) or (B < 0) or (N > 255) then raise EReadError.Create('VStart6 文本编码无效。');
    if Odd(I) then Result[I div 2 + 1] := Char(LowByte or (N shl 8)) else LowByte := N;
  end;
end;

// 2026-12-06：只读访问指定流，分配内存前先检查流长度。
function ReadStream(const Store: IStorage; const Name: string; Limit: Integer): TBytes;
var
  Stream: IStream;
  Info: TStatStg;
  Count: Longint;
begin
  OleCheck(Store.OpenStream(PChar(Name), nil, ReadMode, 0, Stream));
  OleCheck(Stream.Stat(Info, STATFLAG_NONAME));
  if (Info.cbSize < 0) or (Info.cbSize > Limit) then raise EReadError.Create('VStart6 数据流过大。');
  SetLength(Result, Info.cbSize);
  if Length(Result) = 0 then Exit;
  OleCheck(Stream.Read(@Result[0], Length(Result), @Count));
  if Count <> Length(Result) then raise EReadError.Create('VStart6 数据流不完整。');
end;

// 2026-12-06：通过伴随流还原原始文件名，兼容不同备份采用不同编号。
procedure ReadDirectory(const Store: IStorage; Names: TDictionary<string, string>);
var
  Entries: IEnumStatStg;
  Info: TStatStg;
  Name, Alias: string;
  Status: HResult;
  Count: Integer;
begin
  OleCheck(Store.EnumElements(0, nil, 0, Entries));
  Count := 0;
  repeat
    Status := Entries.Next(1, Info, nil);
    OleCheck(Status);
    if Status <> S_OK then Break;
    try
      Inc(Count);
      if Count > 8192 then raise EReadError.Create('VStart6 目录条目过多。');
      Name := Info.pwcsName;
      if (Info.dwType = STGTY_STREAM) and StartsStr('_[FILE]', Name) then
      begin
        Alias := LowerCase(TEncoding.UTF8.GetString(ReadStream(Store, Name, 512)));
        Names.Add(Alias, Copy(Name, 2, MaxInt));
      end;
    finally
      CoTaskMemFree(Info.pwcsName);
    end;
  until False;
end;

// 2026-12-06：禁用外部实体与 DTD，只接收预期根节点的 XML。
function ParseXml(const Text, Root: string): OleVariant;
begin
  Result := CreateOleObject('Msxml2.DOMDocument.6.0');
  Result.async := False;
  Result.resolveExternals := False;
  Result.setProperty('ProhibitDTD', True);
  if not Boolean(Result.loadXML(Text)) then raise EReadError.Create('VStart6 XML 损坏。');
  if string(Result.documentElement.nodeName) <> Root then raise EReadError.Create('无法识别 VStart6 XML。');
end;

// 2026-12-06：可选属性缺失时取空字符串。
function Attr(const Node: OleVariant; const Name: string): string;
begin
  Result := VarToStr(Node.getAttribute(Name));
end;

// 2026-12-06：按栏目与项目的原有顺序迁移，保护项或未知结构阻止替换当前配置。
procedure ReadStorage(const Source, AssetRoot: string; const Draft: TProfile);
var
  Store, Cache: IStorage;
  Names, Links: TDictionary<string, string>;
  Xml, Groups, Group, Entries, Entry, Settings, Field: OleVariant;
  Cat: TCategory;
  Item: TLaunchItem;
  Data: TBytes;
  SourceName, Alias, Encoded, Icon: string;
  I, J: Integer;

  // 2026-12-06：只释放备份中引用的快捷方式，并限定目标文件名与文件头。
  function ResolveLink(const Target: string): string;
  var
    FileName, StreamName: string;
    Bytes: TBytes;
  begin
    if not StartsText('VD\LnkCache\', Target) then Exit(Target);
    FileName := LowerCase(Copy(Target, Length('VD\LnkCache\') + 1, MaxInt));
    if not TRegEx.IsMatch(FileName, '\A[0-9a-f]{32}\.lnk\z') or
      not Links.TryGetValue(FileName, StreamName) then raise EReadError.Create('备份缺少关联快捷方式。');
    Result := TPath.Combine(AssetRoot, FileName);
    if TFile.Exists(Result) then Exit;
    Bytes := ReadStream(Cache, StreamName, 1024 * 1024);
    if (Length(Bytes) < 76) or (PCardinal(@Bytes[0])^ <> 76) then raise EReadError.Create('快捷方式损坏。');
    TDirectory.CreateDirectory(AssetRoot);
    TFile.WriteAllBytes(Result, Bytes);
  end;

  // 2026-12-06：读取原版窗口设置，未提供的字段沿用默认值。
  function Setting(const Key, Fallback: string): string;
  begin
    Field := Settings.documentElement.selectSingleNode(Key);
    if VarIsClear(Field) or VarIsNull(Field) then Exit(Fallback);
    Result := Field.text;
  end;

begin
  if TFile.GetSize(Source) > 128 * 1024 * 1024 then raise EReadError.Create('VStart6 备份过大。');
  Names := TDictionary<string, string>.Create;
  Links := TDictionary<string, string>.Create;
  try
    OleCheck(StgOpenStorage(PChar(Source), nil, STGM_READ or STGM_SHARE_DENY_WRITE, nil, 0, Store));
    ReadDirectory(Store, Names);
    if not Names.TryGetValue('data.vs', SourceName) then raise EReadError.Create('备份缺少 Data.vs。');
    Data := ReadStream(Store, SourceName, 16 * 1024 * 1024);
    Encoded := TEncoding.UTF8.GetString(Data);
    if Encoded.StartsWith(#$FEFF) then Delete(Encoded, 1, 1);
    Xml := ParseXml(DecodeText(Encoded), 'VStart');
    if string(Xml.selectSingleNode('/VStart/Version').text) <> '1' then raise EReadError.Create('尚不支持此 VStart6 数据版本。');
    if Integer(Xml.selectNodes('/VStart/HotKeyList/*').length) > 0 then raise EReadError.Create('此备份含独立热键，暂不能完整恢复。');
    if Names.TryGetValue('lnkcache', Alias) then
    begin
      OleCheck(Store.OpenStorage(PChar(Alias), nil, ReadMode, nil, 0, Cache));
      ReadDirectory(Cache, Links);
    end;
    Groups := Xml.selectNodes('/VStart/ClassList/*');
    if Integer(Groups.length) = 0 then raise EReadError.Create('备份没有栏目。');
    for I := 0 to Integer(Groups.length) - 1 do
    begin
      Group := Groups.item[I];
      if (string(Group.nodeName) <> 'Class') or (Attr(Group, 'Password') <> '') then
        raise EReadError.Create('暂不支持受保护或未知类型的栏目。');
      Cat := TCategory.Create;
      Draft.Categories.Add(Cat);
      Cat.Name := Attr(Group, 'Name');
      Cat.SortOrder := I;
      Entries := Group.childNodes;
      for J := 0 to Integer(Entries.length) - 1 do
      begin
        Entry := Entries.item[J];
        if (string(Entry.nodeName) <> 'Shortcut') or Boolean(Entry.hasChildNodes) or
          (Attr(Entry, 'Password') <> '') or (Attr(Entry, 'Hotkey') <> '') then
          raise EReadError.Create('暂不支持此嵌套、受保护或带热键的启动项。');
        Item := TLaunchItem.Create;
        Draft.Items.Add(Item);
        Item.CategoryId := Cat.Id;
        Item.SortOrder := J;
        Item.Name := DecodeText(Attr(Entry, 'Name')).Trim;
        Item.Target := ResolveLink(DecodeText(Attr(Entry, 'Url')));
        Item.Arguments := DecodeText(Attr(Entry, 'Parameter'));
        Item.WorkingDirectory := DecodeText(Attr(Entry, 'Startup'));
        Icon := DecodeText(Attr(Entry, 'Icon'));
        Item.LegacyMetadata.AddPair('vstartIcon', Icon);
        if (Icon <> '') and not SameText(Icon, Item.Target) and
          MatchText(ExtractFileExt(Icon), ['.ico','.png','.bmp','.jpg','.jpeg']) and TFile.Exists(Icon) then Item.IconPath := Icon;
        if StartsText('https://', Item.Target) or StartsText('http://', Item.Target) then Item.Kind := lkUrl
        else if SameText(Attr(Entry, 'IsFolder'), 'True') then Item.Kind := lkFolder;
      end;
    end;
    Draft.LastCategoryId := Draft.Categories[0].Id;
    if Names.TryGetValue('config.vs', Alias) then
    begin
      Settings := ParseXml(TEncoding.UTF8.GetString(ReadStream(Store, Alias, 65536)), 'Settings');
      Draft.AutoHide := Setting('AutoHide', '1') = '1';
      Draft.AlwaysOnTop := Setting('AlwaysTop', '0') = '1';
      Draft.RunHide := Setting('RunHide', '0') = '1';
      Draft.StartHide := Setting('StartHide', '0') = '1';
      Draft.ShowAtCenter := Setting('ShowAtMiddle', '0') = '1';
      Draft.SingleClickRun := Setting('DoubleClickMode', '1') = '0';
      Draft.PanelWidth := StrToIntDef(Setting('MainWidth', ''), Draft.PanelWidth);
      Draft.PanelHeight := StrToIntDef(Setting('MainHeight', ''), Draft.PanelHeight);
      Draft.PanelLeft := StrToIntDef(Setting('MainLeft', ''), Draft.PanelLeft);
      Draft.PanelTop := StrToIntDef(Setting('MainTop', ''), Draft.PanelTop);
      Alias := LowerCase(Setting('SkinPicture', ''));
      if Alias = 'school.jpg' then Draft.ThemeId := 'school'
      else if Alias = 'wood.jpg' then Draft.ThemeId := 'wood'
      else if Alias = 'eclipse.png' then Draft.ThemeId := 'eclipse';
    end;
    Draft.Validate;
  finally
    VarClear(Field); VarClear(Settings); VarClear(Entry); VarClear(Entries);
    VarClear(Group); VarClear(Groups); VarClear(Xml);
    Cache := nil;
    Store := nil;
    Links.Free;
    Names.Free;
  end;
end;

// 2026-12-06：等所有自动化临时接口释放后再关闭本线程的 COM 环境。
procedure ReadVStart6(const Source, AssetRoot: string; const Draft: TProfile);
var
  Status: HResult;
begin
  Status := CoInitialize(nil);
  if Status <> RPC_E_CHANGED_MODE then OleCheck(Status);
  try
    ReadStorage(Source, AssetRoot, Draft);
  finally
    if Succeeded(Status) then CoUninitialize;
  end;
end;

end.
