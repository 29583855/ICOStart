unit Domain.Model;

interface

uses
  System.SysUtils, System.Math, System.Generics.Collections, System.JSON, Domain.ProfileTypes;

type
  TLaunchKind = (lkFile, lkFolder, lkUrl, lkSystem, lkText);

  TLaunchItem = class
  public
    Id: string;
    CategoryId: string;
    Name: string;
    Target: string;
    Arguments: string;
    WorkingDirectory: TProfilePath;
    IconPath: TProfilePath;
    RunMode: string;
    HotkeyEnabled: Boolean;
    HotkeyModifiers: TProfileModifiers;
    HotkeyKey: TProfileKeyCode;
    PromptOnHotkey: Boolean;
    Notes: string;
    PathMode: string;
    BaseId: string;
    ParentFolderId: string;
    CreatedAtUtc: TDateTime;
    UpdatedAtUtc: TDateTime;
    LegacyMetadata: TJSONObject;
    Kind: TLaunchKind;
    SortOrder: Integer;
    constructor Create;
    destructor Destroy; override;
    procedure Validate;
    function IsPanelFolder: Boolean;
    function ToJson: TJSONObject;
    class function FromJson(const Value: TJSONObject): TLaunchItem; static;
  end;

  TCategory = class
  public
    Id: string;
    Name: string;
    IconName: string;
    DisplayMode: string;
    IsLocked: Boolean;
    SortOrder: Integer;
    CreatedAtUtc: TDateTime;
    UpdatedAtUtc: TDateTime;
    LegacyMetadata: TJSONObject;
    constructor Create;
    destructor Destroy; override;
    function ToJson: TJSONObject;
    class function FromJson(const Value: TJSONObject): TCategory; static;
  end;

  TProfile = class
  public
    Categories: TObjectList<TCategory>;
    Items: TObjectList<TLaunchItem>;
    ThemeId: string;
    SkinMode: string;
    SkinColor: TProfileColor;
    WindowAlpha: Byte;
    CustomBackgroundPath: TProfilePath;
    BackgroundMode: string;
    OverlayColor: TProfileColor;
    OverlayAlpha: Byte;
    ShowHotkeyEnabled: Boolean;
    ShowHotkeyModifiers: TProfileModifiers;
    ShowHotkeyKey: TProfileKeyCode;
    AutoHide: Boolean;
    AlwaysOnTop: Boolean;
    RunHide: Boolean;
    StartHide: Boolean;
    ShowAtCenter: Boolean;
    SingleClickRun: Boolean;
    LastCategoryId: string;
    PanelLeft: Integer;
    PanelTop: Integer;
    PanelWidth: Integer;
    PanelHeight: Integer;
    PathRoots: TDictionary<string, string>;
    constructor Create;
    destructor Destroy; override;
    procedure EnsureDefaults;
    procedure Validate;
    function ToJson: TJSONObject;
    procedure FromJson(const Value: TJSONObject);
  end;

function LaunchKindToString(const Value: TLaunchKind): string;
function StringToLaunchKind(const Value: string): TLaunchKind;

implementation

uses
  System.DateUtils, System.IOUtils;

function JsonString(const ObjectValue: TJSONObject; const Name, Default: string): string;
var
  Pair: TJSONPair;
begin
  Pair := ObjectValue.Get(Name);
  if Assigned(Pair) then
    Result := Pair.JsonValue.Value
  else
    Result := Default;
end;

function JsonInteger(const ObjectValue: TJSONObject; const Name: string; const Default: Integer): Integer;
begin
  Result := StrToIntDef(JsonString(ObjectValue, Name, IntToStr(Default)), Default);
end;

function JsonBoolean(const ObjectValue: TJSONObject; const Name: string; const Default: Boolean): Boolean;
begin
  Result := SameText(JsonString(ObjectValue, Name, BoolToStr(Default, True)), 'true');
end;

// 2026-12-06：将带时区的备份时间统一读为 UTC，避免在不同系统往返时漂移。
function JsonDateTime(const ObjectValue: TJSONObject; const Name: string;
  const Default: TDateTime): TDateTime;
begin
  if not TryISO8601ToDate(JsonString(ObjectValue, Name, ''), Result, True) then
    Result := Default;
end;

// 2026-12-06：内存字段已经保存 UTC，序列化时直接输出 Z 后缀。
function DateTimeToIsoUtc(const Value: TDateTime): string;
begin
  Result := DateToISO8601(Value, True);
end;

function CloneJsonObject(const Value: TJSONObject): TJSONObject;
begin
  if Assigned(Value) then
    Result := TJSONObject.ParseJSONValue(Value.ToJSON) as TJSONObject
  else
    Result := TJSONObject.Create;
end;

function LaunchKindToString(const Value: TLaunchKind): string;
begin
  case Value of
    lkFile: Result := 'file';
    lkFolder: Result := 'folder';
    lkUrl: Result := 'url';
    lkSystem: Result := 'system';
  else
    Result := 'text';
  end;
end;

function StringToLaunchKind(const Value: string): TLaunchKind;
begin
  if SameText(Value, 'folder') then Exit(lkFolder);
  if SameText(Value, 'url') then Exit(lkUrl);
  if SameText(Value, 'system') then Exit(lkSystem);
  if SameText(Value, 'text') then Exit(lkText);
  Result := lkFile;
end;

constructor TLaunchItem.Create;
begin
  inherited;
  Id := TGUID.NewGuid.ToString;
  Kind := lkFile;
  RunMode := 'normal';
  HotkeyEnabled := False;
  HotkeyModifiers := 0;
  HotkeyKey := 0;
  PromptOnHotkey := False;
  PathMode := 'absolute';
  CreatedAtUtc := TTimeZone.Local.ToUniversalTime(Now);
  UpdatedAtUtc := CreatedAtUtc;
  LegacyMetadata := TJSONObject.Create;
end;

destructor TLaunchItem.Destroy;
begin
  LegacyMetadata.Free;
  inherited;
end;

// 2026-11-14：空目标的文件夹是面板容器；有目标的文件夹仍表示磁盘目录。
function TLaunchItem.IsPanelFolder: Boolean;
begin
  Result := (Kind = lkFolder) and (Trim(Target) = '');
end;

// 2026-11-14：校验项目必填字段，空目标仅允许用于面板文件夹。
procedure TLaunchItem.Validate;
begin
  if Trim(Id) = '' then raise Exception.Create('项目缺少 ID。');
  if Trim(CategoryId) = '' then raise Exception.Create('项目缺少分类。');
  if Trim(Name) = '' then raise Exception.Create('项目名称不能为空。');
  if (Kind <> lkFolder) and (Trim(Target) = '') then
    raise Exception.Create('项目“' + Name + '”缺少启动目标。');
end;

function TLaunchItem.ToJson: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', Id);
  Result.AddPair('categoryId', CategoryId);
  Result.AddPair('name', Name);
  Result.AddPair('target', Target);
  Result.AddPair('arguments', Arguments);
  Result.AddPair('workingDirectory', WorkingDirectory);
  Result.AddPair('iconPath', IconPath);
  Result.AddPair('runMode', RunMode);
  Result.AddPair('hotkeyEnabled', TJSONBool.Create(HotkeyEnabled));
  Result.AddPair('hotkeyModifiers', TJSONNumber.Create(Integer(HotkeyModifiers)));
  Result.AddPair('hotkeyKey', TJSONNumber.Create(Integer(HotkeyKey)));
  Result.AddPair('promptOnHotkey', TJSONBool.Create(PromptOnHotkey));
  Result.AddPair('notes', Notes);
  Result.AddPair('pathMode', PathMode);
  Result.AddPair('baseId', BaseId);
  Result.AddPair('parentFolderId', ParentFolderId);
  Result.AddPair('createdAtUtc', DateTimeToIsoUtc(CreatedAtUtc));
  Result.AddPair('updatedAtUtc', DateTimeToIsoUtc(UpdatedAtUtc));
  Result.AddPair('legacyMetadata', CloneJsonObject(LegacyMetadata));
  Result.AddPair('kind', LaunchKindToString(Kind));
  Result.AddPair('sortOrder', TJSONNumber.Create(SortOrder));
end;

class function TLaunchItem.FromJson(const Value: TJSONObject): TLaunchItem;
begin
  Result := TLaunchItem.Create;
  Result.Id := JsonString(Value, 'id', Result.Id);
  Result.CategoryId := JsonString(Value, 'categoryId', '');
  Result.Name := JsonString(Value, 'name', '未命名项目');
  Result.Target := JsonString(Value, 'target', '');
  Result.Arguments := JsonString(Value, 'arguments', '');
  Result.WorkingDirectory := JsonString(Value, 'workingDirectory', '');
  Result.IconPath := JsonString(Value, 'iconPath', '');
  Result.RunMode := JsonString(Value, 'runMode', 'normal');
  Result.HotkeyEnabled := JsonBoolean(Value, 'hotkeyEnabled', False);
  Result.HotkeyModifiers := JsonInteger(Value, 'hotkeyModifiers', 0);
  Result.HotkeyKey := JsonInteger(Value, 'hotkeyKey', 0);
  Result.PromptOnHotkey := JsonBoolean(Value, 'promptOnHotkey', False);
  Result.Notes := JsonString(Value, 'notes', '');
  Result.PathMode := JsonString(Value, 'pathMode', 'absolute');
  Result.BaseId := JsonString(Value, 'baseId', '');
  Result.ParentFolderId := JsonString(Value, 'parentFolderId', '');
  Result.CreatedAtUtc := JsonDateTime(Value, 'createdAtUtc', Result.CreatedAtUtc);
  Result.UpdatedAtUtc := JsonDateTime(Value, 'updatedAtUtc', Result.UpdatedAtUtc);
  Result.LegacyMetadata.Free;
  Result.LegacyMetadata := CloneJsonObject(Value.GetValue<TJSONObject>('legacyMetadata', nil));
  Result.Kind := StringToLaunchKind(JsonString(Value, 'kind', 'file'));
  Result.SortOrder := JsonInteger(Value, 'sortOrder', 0);
end;

constructor TCategory.Create;
begin
  inherited;
  Id := TGUID.NewGuid.ToString;
  IconName := 'shield';
  DisplayMode := 'icon-text';
  CreatedAtUtc := TTimeZone.Local.ToUniversalTime(Now);
  UpdatedAtUtc := CreatedAtUtc;
  LegacyMetadata := TJSONObject.Create;
end;

destructor TCategory.Destroy;
begin
  LegacyMetadata.Free;
  inherited;
end;

function TCategory.ToJson: TJSONObject;
begin
  Result := TJSONObject.Create;
  Result.AddPair('id', Id);
  Result.AddPair('name', Name);
  Result.AddPair('iconName', IconName);
  Result.AddPair('displayMode', DisplayMode);
  Result.AddPair('isLocked', TJSONBool.Create(IsLocked));
  Result.AddPair('sortOrder', TJSONNumber.Create(SortOrder));
  Result.AddPair('createdAtUtc', DateTimeToIsoUtc(CreatedAtUtc));
  Result.AddPair('updatedAtUtc', DateTimeToIsoUtc(UpdatedAtUtc));
  Result.AddPair('legacyMetadata', CloneJsonObject(LegacyMetadata));
end;

class function TCategory.FromJson(const Value: TJSONObject): TCategory;
begin
  Result := TCategory.Create;
  Result.Id := JsonString(Value, 'id', Result.Id);
  Result.Name := JsonString(Value, 'name', '未命名分类');
  Result.IconName := JsonString(Value, 'iconName', 'shield');
  Result.DisplayMode := JsonString(Value, 'displayMode', 'icon-text');
  Result.IsLocked := JsonBoolean(Value, 'isLocked', False);
  Result.SortOrder := JsonInteger(Value, 'sortOrder', 0);
  Result.CreatedAtUtc := JsonDateTime(Value, 'createdAtUtc', Result.CreatedAtUtc);
  Result.UpdatedAtUtc := JsonDateTime(Value, 'updatedAtUtc', Result.UpdatedAtUtc);
  Result.LegacyMetadata.Free;
  Result.LegacyMetadata := CloneJsonObject(Value.GetValue<TJSONObject>('legacyMetadata', nil));
end;

constructor TProfile.Create;
begin
  inherited;
  Categories := TObjectList<TCategory>.Create(True);
  Items := TObjectList<TLaunchItem>.Create(True);
  PathRoots := TDictionary<string, string>.Create;
  ThemeId := 'blue-sky';
  SkinMode := 'skin';
  SkinColor := $003C3028;
  WindowAlpha := 225;
  BackgroundMode := 'fill';
  OverlayColor := ProfileBlack;
  OverlayAlpha := 0;
  ShowHotkeyEnabled := True;
  ShowHotkeyModifiers := 3;
  ShowHotkeyKey := 32;
  AutoHide := True;
  PanelWidth := 480;
  PanelHeight := 494;
end;

destructor TProfile.Destroy;
begin
  Items.Free;
  PathRoots.Free;
  Categories.Free;
  inherited;
end;

// 2026-12-06：首次启动时为当前桌面创建可打开的系统入口。
procedure TProfile.EnsureDefaults;
var
  Category: TCategory;
  Item: TLaunchItem;
begin
  if Categories.Count = 0 then
  begin
    Category := TCategory.Create;
    Category.Name := '本地';
    Category.SortOrder := 0;
    Categories.Add(Category);
    LastCategoryId := Category.Id;

    Item := TLaunchItem.Create;
    Item.CategoryId := Category.Id;
    {$IFDEF MSWINDOWS}
    Item.Name := '此电脑';
    Item.Target := 'explorer.exe';
    Item.Arguments := 'shell:MyComputerFolder';
    Item.Kind := lkFile;
    {$ELSE}
    Item.Name := '个人文件夹';
    Item.Target := TPath.GetHomePath;
    Item.Kind := lkFolder;
    {$ENDIF}
    Items.Add(Item);
  end;
  if LastCategoryId = '' then
    LastCategoryId := Categories[0].Id;
end;

// 2026-11-14：校验唯一标识、栏目引用及同栏目面板父链，拒绝循环和磁盘父容器。
procedure TProfile.Validate;
var
  Category: TCategory;
  Item: TLaunchItem;
  CategoryIds: TDictionary<string, Byte>;
  ItemIds: TDictionary<string, TLaunchItem>;
  Parent: TLaunchItem;
  SeenIds: TDictionary<string, Byte>;
  Cursor: TLaunchItem;
begin
  CategoryIds := TDictionary<string, Byte>.Create;
  ItemIds := TDictionary<string, TLaunchItem>.Create;
  try
    for Category in Categories do
    begin
      if (Trim(Category.Id) = '') or CategoryIds.ContainsKey(Category.Id) then
        raise Exception.Create('分类 ID 缺失或重复。');
      if Trim(Category.Name) = '' then
        raise Exception.Create('分类名称不能为空。');
      CategoryIds.Add(Category.Id, 0);
    end;
    for Item in Items do
    begin
      Item.Validate;
      if ItemIds.ContainsKey(Item.Id) then
        raise Exception.Create('项目 ID 重复。');
      if not CategoryIds.ContainsKey(Item.CategoryId) then
        raise Exception.Create('项目“' + Item.Name + '”引用了不存在的分类。');
      ItemIds.Add(Item.Id, Item);
    end;
    for Item in Items do
    begin
      if Item.ParentFolderId = '' then Continue;
      if not ItemIds.TryGetValue(Item.ParentFolderId, Parent) then
        raise Exception.Create('项目“' + Item.Name + '”引用了不存在的文件夹。');
      if not Parent.IsPanelFolder then
        raise Exception.Create('项目“' + Item.Name + '”的父项不是文件夹容器（仅面板文件夹可包含子项）。');
      if Parent.CategoryId <> Item.CategoryId then
        raise Exception.Create('项目“' + Item.Name + '”与父文件夹必须位于同一栏目。');
      SeenIds := TDictionary<string, Byte>.Create;
      try
        Cursor := Item;
        while Cursor.ParentFolderId <> '' do
        begin
          if SeenIds.ContainsKey(Cursor.Id) then
            raise Exception.Create('文件夹结构存在循环引用。');
          SeenIds.Add(Cursor.Id, 0);
          if not ItemIds.TryGetValue(Cursor.ParentFolderId, Cursor) then
            raise Exception.Create('文件夹父级不存在。');
        end;
      finally
        SeenIds.Free;
      end;
    end;
  finally
    ItemIds.Free;
    CategoryIds.Free;
  end;
end;

function TProfile.ToJson: TJSONObject;
var
  Root, Settings, Panel, Roots: TJSONObject;
  CategoriesJson, ItemsJson: TJSONArray;
  Category: TCategory;
  Item: TLaunchItem;
begin
  Validate;
  Root := TJSONObject.Create;
  Root.AddPair('schemaVersion', TJSONNumber.Create(1));
  Root.AddPair('themeId', ThemeId);
  Root.AddPair('skinMode', SkinMode);
  Root.AddPair('skinColor', TJSONNumber.Create(SkinColor));
  Root.AddPair('windowAlpha', TJSONNumber.Create(WindowAlpha));
  Root.AddPair('customBackgroundPath', CustomBackgroundPath);
  Root.AddPair('backgroundMode', BackgroundMode);
  Root.AddPair('overlayColor', TJSONNumber.Create(OverlayColor));
  Root.AddPair('overlayAlpha', TJSONNumber.Create(OverlayAlpha));
  Root.AddPair('showHotkeyEnabled', TJSONBool.Create(ShowHotkeyEnabled));
  Root.AddPair('showHotkeyModifiers', TJSONNumber.Create(ShowHotkeyModifiers));
  Root.AddPair('showHotkeyKey', TJSONNumber.Create(ShowHotkeyKey));
  Root.AddPair('lastCategoryId', LastCategoryId);
  Roots := TJSONObject.Create;
  for var RootPair in PathRoots do
    Roots.AddPair(RootPair.Key, RootPair.Value);
  Root.AddPair('pathRoots', Roots);
  Settings := TJSONObject.Create;
  Settings.AddPair('autoHide', TJSONBool.Create(AutoHide));
  Settings.AddPair('alwaysOnTop', TJSONBool.Create(AlwaysOnTop));
  Settings.AddPair('runHide', TJSONBool.Create(RunHide));
  Settings.AddPair('startHide', TJSONBool.Create(StartHide));
  Settings.AddPair('showAtCenter', TJSONBool.Create(ShowAtCenter));
  Settings.AddPair('singleClickRun', TJSONBool.Create(SingleClickRun));
  Root.AddPair('settings', Settings);
  Panel := TJSONObject.Create;
  Panel.AddPair('left', TJSONNumber.Create(PanelLeft));
  Panel.AddPair('top', TJSONNumber.Create(PanelTop));
  Panel.AddPair('width', TJSONNumber.Create(PanelWidth));
  Panel.AddPair('height', TJSONNumber.Create(PanelHeight));
  Root.AddPair('panel', Panel);
  CategoriesJson := TJSONArray.Create;
  for Category in Categories do CategoriesJson.AddElement(Category.ToJson);
  Root.AddPair('categories', CategoriesJson);
  ItemsJson := TJSONArray.Create;
  for Item in Items do ItemsJson.AddElement(Item.ToJson);
  Root.AddPair('items', ItemsJson);
  Result := Root;
end;

procedure TProfile.FromJson(const Value: TJSONObject);
var
  ArrayValue: TJSONArray;
  JsonValue: TJSONValue;
  Obj, Settings, Panel, Roots: TJSONObject;
  Pair: TJSONPair;
begin
  Categories.Clear;
  Items.Clear;
  ThemeId := JsonString(Value, 'themeId', 'blue-sky');
  CustomBackgroundPath := JsonString(Value, 'customBackgroundPath', '');
  // 2026-11-14：旧配置按已有背景推断模式，新增字段保持向后兼容。
  if CustomBackgroundPath <> '' then SkinMode := 'picture' else SkinMode := 'skin';
  SkinMode := JsonString(Value, 'skinMode', SkinMode);
  if not SameText(SkinMode, 'skin') and not SameText(SkinMode, 'picture') and
    not SameText(SkinMode, 'color') then SkinMode := 'skin';
  SkinColor := JsonInteger(Value, 'skinColor', $003C3028);
  WindowAlpha := EnsureRange(JsonInteger(Value, 'windowAlpha', 225), 50, 255);
  BackgroundMode := JsonString(Value, 'backgroundMode', 'fill');
  OverlayColor := JsonInteger(Value, 'overlayColor', ProfileBlack);
  OverlayAlpha := EnsureRange(JsonInteger(Value, 'overlayAlpha', 0), 0, 255);
  ShowHotkeyEnabled := JsonBoolean(Value, 'showHotkeyEnabled', True);
  ShowHotkeyModifiers := JsonInteger(Value, 'showHotkeyModifiers', 3);
  ShowHotkeyKey := JsonInteger(Value, 'showHotkeyKey', 32);
  LastCategoryId := JsonString(Value, 'lastCategoryId', '');
  PathRoots.Clear;
  Roots := Value.GetValue<TJSONObject>('pathRoots', nil);
  if Assigned(Roots) then
    for Pair in Roots do
      PathRoots.AddOrSetValue(Pair.JsonString.Value, Pair.JsonValue.Value);
  // 2026-11-14：复用对象读取旧配置时先清空可选设置，避免残留上一次导入值。
  AutoHide := True;
  AlwaysOnTop := False;
  RunHide := False;
  StartHide := False;
  ShowAtCenter := False;
  SingleClickRun := False;
  Settings := Value.GetValue<TJSONObject>('settings', nil);
  if Assigned(Settings) then
  begin
    AutoHide := JsonBoolean(Settings, 'autoHide', True);
    AlwaysOnTop := JsonBoolean(Settings, 'alwaysOnTop', False);
    RunHide := JsonBoolean(Settings, 'runHide', False);
    StartHide := JsonBoolean(Settings, 'startHide', False);
    ShowAtCenter := JsonBoolean(Settings, 'showAtCenter', False);
    SingleClickRun := JsonBoolean(Settings, 'singleClickRun', False);
  end;
  PanelLeft := 80;
  PanelTop := 80;
  PanelWidth := 480;
  PanelHeight := 494;
  Panel := Value.GetValue<TJSONObject>('panel', nil);
  if Assigned(Panel) then
  begin
    PanelLeft := JsonInteger(Panel, 'left', 80);
    PanelTop := JsonInteger(Panel, 'top', 80);
    PanelWidth := JsonInteger(Panel, 'width', 480);
    PanelHeight := JsonInteger(Panel, 'height', 494);
  end;
  ArrayValue := Value.GetValue<TJSONArray>('categories', nil);
  if Assigned(ArrayValue) then
    for JsonValue in ArrayValue do
      if JsonValue is TJSONObject then
      begin
        Obj := TJSONObject(JsonValue);
        Categories.Add(TCategory.FromJson(Obj));
      end;
  ArrayValue := Value.GetValue<TJSONArray>('items', nil);
  if Assigned(ArrayValue) then
    for JsonValue in ArrayValue do
      if JsonValue is TJSONObject then
      begin
        Obj := TJSONObject(JsonValue);
        Items.Add(TLaunchItem.FromJson(Obj));
      end;
  EnsureDefaults;
end;

end.
