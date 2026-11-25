unit Services.ItemTree;

interface

uses
  System.SysUtils, System.JSON, System.Generics.Collections, Domain.Model;

type
  TItemTree = class
  private
    class procedure CheckDestination(const Profile: TProfile;
      const CategoryId, FolderId: string); static;
    class procedure CheckEditable(const Profile: TProfile;
      const Items: TArray<TLaunchItem>); static;
    class procedure NumberItems(const Items: TArray<TLaunchItem>); static;
  public
    class function FindItem(const Profile: TProfile; const Id: string): TLaunchItem; static;
    class function Children(const Profile: TProfile;
      const CategoryId, FolderId: string): TArray<TLaunchItem>; static;
    class function IsWithin(const Profile: TProfile; const Item: TLaunchItem;
      const FolderId: string): Boolean; static;
    class function Roots(const Profile: TProfile;
      const Selection: TArray<TLaunchItem>): TArray<TLaunchItem>; static;
    class function Subtree(const Profile: TProfile;
      const Selection: TArray<TLaunchItem>): TArray<TLaunchItem>; static;
    class function CreateFolder(const Profile: TProfile;
      const CategoryId, FolderId, Name: string): TLaunchItem; static;
    class function GroupSelection(const Profile: TProfile;
      const Selection: TArray<TLaunchItem>; const Name: string): TLaunchItem; static;
    class procedure Move(const Profile: TProfile; const Selection: TArray<TLaunchItem>;
      const CategoryId, FolderId: string; const BeforeId: string = ''); static;
    class procedure Step(const Profile: TProfile; const Selection: TArray<TLaunchItem>;
      const Delta: Integer); static;
    class function Remove(const Profile: TProfile;
      const Selection: TArray<TLaunchItem>): Integer; static;
    class function ExportItems(const Profile: TProfile;
      const Selection: TArray<TLaunchItem>): string; static;
    class function ImportItems(const Profile: TProfile; const Payload,
      CategoryId, FolderId: string): TArray<TLaunchItem>; static;
  end;

implementation

uses
  System.DateUtils, System.Generics.Defaults;

// 2026-11-14：顺序相同时用稳定标识排序，避免反复刷新时图标跳动。
function ItemComparer: IComparer<TLaunchItem>;
begin
  Result := TComparer<TLaunchItem>.Construct(
    function(const Left, Right: TLaunchItem): Integer
    begin
      if Left.SortOrder < Right.SortOrder then Exit(-1);
      if Left.SortOrder > Right.SortOrder then Exit(1);
      Result := CompareStr(Left.Id, Right.Id);
    end);
end;

// 2026-11-14：按持久化标识查找，空标识表示栏目根而非一个项目。
class function TItemTree.FindItem(const Profile: TProfile; const Id: string): TLaunchItem;
begin
  Result := nil;
  if Id = '' then Exit;
  for var Item in Profile.Items do
    if Item.Id = Id then Exit(Item);
end;

// 2026-11-14：只返回同一父容器内的直接子项，磁盘目录不被当作面板容器。
class function TItemTree.Children(const Profile: TProfile;
  const CategoryId, FolderId: string): TArray<TLaunchItem>;
var
  Items: TList<TLaunchItem>;
begin
  Items := TList<TLaunchItem>.Create;
  try
    for var Item in Profile.Items do
      if (Item.CategoryId = CategoryId) and (Item.ParentFolderId = FolderId) then
        Items.Add(Item);
    Items.Sort(ItemComparer);
    Result := Items.ToArray;
  finally
    Items.Free;
  end;
end;

// 2026-11-14：沿父链判断范围，同时限制步数以拒绝损坏配置中的循环。
class function TItemTree.IsWithin(const Profile: TProfile; const Item: TLaunchItem;
  const FolderId: string): Boolean;
var
  Cursor: TLaunchItem;
  Depth: Integer;
begin
  Result := FolderId = '';
  if Result then Exit;
  Cursor := Item;
  Depth := 0;
  while Assigned(Cursor) and (Cursor.ParentFolderId <> '') do
  begin
    if Cursor.ParentFolderId = FolderId then Exit(True);
    Inc(Depth);
    if Depth > Profile.Items.Count then
      raise Exception.Create('文件夹结构存在循环引用。');
    Cursor := FindItem(Profile, Cursor.ParentFolderId);
  end;
end;

// 2026-11-14：去掉重复选择及已选祖先的子项，批量操作不会重复处理同一子树。
class function TItemTree.Roots(const Profile: TProfile;
  const Selection: TArray<TLaunchItem>): TArray<TLaunchItem>;
var
  Items: TList<TLaunchItem>;
  Covered: Boolean;
begin
  Profile.Validate;
  Items := TList<TLaunchItem>.Create;
  try
    for var Item in Selection do
    begin
      if not Assigned(Item) or not Profile.Items.Contains(Item) then
        raise Exception.Create('选择中包含已失效的项目。');
      Covered := False;
      for var Other in Selection do
        if Assigned(Other) and (Other <> Item) and IsWithin(Profile, Item, Other.Id) then
        begin
          Covered := True;
          Break;
        end;
      if not Covered and not Items.Contains(Item) then Items.Add(Item);
    end;
    Items.Sort(ItemComparer);
    Result := Items.ToArray;
  finally
    Items.Free;
  end;
end;

// 2026-11-14：导出、移动和删除使用相同的完整子树集合。
class function TItemTree.Subtree(const Profile: TProfile;
  const Selection: TArray<TLaunchItem>): TArray<TLaunchItem>;
var
  RootItems: TArray<TLaunchItem>;
  Items: TList<TLaunchItem>;
begin
  RootItems := Roots(Profile, Selection);
  Items := TList<TLaunchItem>.Create;
  try
    for var Item in Profile.Items do
      for var RootItem in RootItems do
        if (Item = RootItem) or IsWithin(Profile, Item, RootItem.Id) then
        begin
          Items.Add(Item);
          Break;
        end;
    Items.Sort(ItemComparer);
    Result := Items.ToArray;
  finally
    Items.Free;
  end;
end;

// 2026-11-14：所有写操作复查栏目编辑锁，服务层同样拒绝绕过界面修改。
class procedure TItemTree.CheckEditable(const Profile: TProfile;
  const Items: TArray<TLaunchItem>);
begin
  for var Item in Items do
  begin
    if not Profile.Items.Contains(Item) then
      raise Exception.Create('项目已不在当前配置中。');
    CheckDestination(Profile, Item.CategoryId, '');
  end;
end;

// 2026-11-14：先验证目的栏目和父容器，任何非法目的地都在改数据前被拒绝。
class procedure TItemTree.CheckDestination(const Profile: TProfile;
  const CategoryId, FolderId: string);
var
  Found: Boolean;
  Folder: TLaunchItem;
begin
  Found := False;
  for var Category in Profile.Categories do
    if Category.Id = CategoryId then
    begin
      if Category.IsLocked then raise Exception.Create('目的栏目已禁止修改。');
      Found := True;
      Break;
    end;
  if not Found then raise Exception.Create('目的栏目不存在。');
  if FolderId = '' then Exit;
  Folder := FindItem(Profile, FolderId);
  if not Assigned(Folder) or not Folder.IsPanelFolder or
    (Folder.CategoryId <> CategoryId) then
    raise Exception.Create('目的位置不是当前栏目的面板文件夹。');
end;

// 2026-11-14：只对同级列表重新编号，不打乱其他文件夹的内部顺序。
class procedure TItemTree.NumberItems(const Items: TArray<TLaunchItem>);
begin
  for var I := 0 to High(Items) do
  begin
    Items[I].SortOrder := I;
    Items[I].UpdatedAtUtc := TTimeZone.Local.ToUniversalTime(Now);
  end;
end;

// 2026-11-14：创建虚拟文件夹记录，不创建或修改用户磁盘目录。
class function TItemTree.CreateFolder(const Profile: TProfile;
  const CategoryId, FolderId, Name: string): TLaunchItem;
begin
  Profile.Validate;
  CheckDestination(Profile, CategoryId, FolderId);
  if Trim(Name) = '' then raise Exception.Create('文件夹名称不能为空。');
  NumberItems(Children(Profile, CategoryId, FolderId));
  Result := TLaunchItem.Create;
  try
    Result.Kind := lkFolder;
    Result.Name := Trim(Name);
    Result.CategoryId := CategoryId;
    Result.ParentFolderId := FolderId;
    Result.SortOrder := Length(Children(Profile, CategoryId, FolderId));
    Profile.Items.Add(Result);
  except
    Result.Free;
    raise;
  end;
end;

// 2026-11-14：归组必须来自同一父容器，保留原子树及相对顺序。
class function TItemTree.GroupSelection(const Profile: TProfile;
  const Selection: TArray<TLaunchItem>; const Name: string): TLaunchItem;
var
  RootItems: TArray<TLaunchItem>;
  CategoryId, ParentId: string;
  FirstOrder: Integer;
begin
  RootItems := Roots(Profile, Selection);
  if Length(RootItems) = 0 then raise Exception.Create('请先选择需要归组的项目。');
  CheckEditable(Profile, RootItems);
  CategoryId := RootItems[0].CategoryId;
  ParentId := RootItems[0].ParentFolderId;
  FirstOrder := RootItems[0].SortOrder;
  for var Item in RootItems do
    if (Item.CategoryId <> CategoryId) or (Item.ParentFolderId <> ParentId) then
      raise Exception.Create('请在同一个文件夹中选择项目后归组。');
  Result := CreateFolder(Profile, CategoryId, ParentId, Name);
  Result.SortOrder := FirstOrder;
  for var Item in RootItems do Item.ParentFolderId := Result.Id;
  NumberItems(RootItems);
  NumberItems(Children(Profile, CategoryId, ParentId));
end;

// 2026-11-14：移动整棵子树；自身、后代及不相干排序锚点均在修改前拒绝。
class procedure TItemTree.Move(const Profile: TProfile;
  const Selection: TArray<TLaunchItem>; const CategoryId, FolderId, BeforeId: string);
var
  RootItems, TreeItems: TArray<TLaunchItem>;
  Ordered: TList<TLaunchItem>;
  BeforeItem: TLaunchItem;
  InsertIndex: Integer;
  IsRoot: Boolean;
begin
  RootItems := Roots(Profile, Selection);
  if Length(RootItems) = 0 then Exit;
  CheckDestination(Profile, CategoryId, FolderId);
  TreeItems := Subtree(Profile, RootItems);
  CheckEditable(Profile, TreeItems);
  for var Item in TreeItems do
    if Item.Id = FolderId then
      raise Exception.Create('不能将文件夹移入自身或其子文件夹。');
  Ordered := TList<TLaunchItem>.Create;
  try
    for var Item in Children(Profile, CategoryId, FolderId) do
    begin
      IsRoot := False;
      for var RootItem in RootItems do
        if RootItem = Item then IsRoot := True;
      if not IsRoot then Ordered.Add(Item);
    end;
    InsertIndex := Ordered.Count;
    if BeforeId <> '' then
    begin
      BeforeItem := FindItem(Profile, BeforeId);
      InsertIndex := Ordered.IndexOf(BeforeItem);
      if InsertIndex < 0 then raise Exception.Create('排序目标不在目的文件夹中。');
    end;
    for var I := 0 to High(RootItems) do Ordered.Insert(InsertIndex + I, RootItems[I]);
    for var Item in TreeItems do
    begin
      Item.CategoryId := CategoryId;
      Item.UpdatedAtUtc := TTimeZone.Local.ToUniversalTime(Now);
    end;
    for var Item in RootItems do Item.ParentFolderId := FolderId;
    NumberItems(Ordered.ToArray);
  finally
    Ordered.Free;
  end;
end;

// 2026-11-14：多选整体上移或下移一格，边界保留，选中项目的相对顺序不变。
class procedure TItemTree.Step(const Profile: TProfile;
  const Selection: TArray<TLaunchItem>; const Delta: Integer);
var
  RootItems, Siblings: TArray<TLaunchItem>;
  Selected: TList<TLaunchItem>;
  Temp: TLaunchItem;
begin
  RootItems := Roots(Profile, Selection);
  if (Length(RootItems) = 0) or (Delta = 0) then Exit;
  CheckEditable(Profile, RootItems);
  for var Item in RootItems do
    if (Item.CategoryId <> RootItems[0].CategoryId) or
      (Item.ParentFolderId <> RootItems[0].ParentFolderId) then
      raise Exception.Create('只能调整同一文件夹内项目的顺序。');
  Siblings := Children(Profile, RootItems[0].CategoryId, RootItems[0].ParentFolderId);
  Selected := TList<TLaunchItem>.Create;
  try
    Selected.AddRange(RootItems);
    if Delta < 0 then
      for var I := 1 to High(Siblings) do
        if Selected.Contains(Siblings[I]) and not Selected.Contains(Siblings[I - 1]) then
        begin
          Temp := Siblings[I - 1];
          Siblings[I - 1] := Siblings[I];
          Siblings[I] := Temp;
        end;
    if Delta > 0 then
      for var I := High(Siblings) - 1 downto 0 do
        if Selected.Contains(Siblings[I]) and not Selected.Contains(Siblings[I + 1]) then
        begin
          Temp := Siblings[I + 1];
          Siblings[I + 1] := Siblings[I];
          Siblings[I] := Temp;
        end;
    NumberItems(Siblings);
  finally
    Selected.Free;
  end;
end;

// 2026-11-14：删除选择及全部后代记录，不触碰被引用的磁盘文件。
class function TItemTree.Remove(const Profile: TProfile;
  const Selection: TArray<TLaunchItem>): Integer;
var
  Items: TArray<TLaunchItem>;
begin
  Items := Subtree(Profile, Selection);
  CheckEditable(Profile, Items);
  Result := Length(Items);
  for var Item in Items do Profile.Items.Remove(Item);
end;

// 2026-11-14：复制完整层级和相对路径根；根选择去掉外部父引用以支持跨栏目粘贴。
class function TItemTree.ExportItems(const Profile: TProfile;
  const Selection: TArray<TLaunchItem>): string;
var
  Document, Json, PathRoots: TJSONObject;
  Items: TJSONArray;
  RootItems: TList<TLaunchItem>;
begin
  Document := TJSONObject.Create;
  RootItems := TList<TLaunchItem>.Create;
  try
    RootItems.AddRange(Roots(Profile, Selection));
    Items := TJSONArray.Create;
    Document.AddPair('version', TJSONNumber.Create(2));
    Document.AddPair('items', Items);
    PathRoots := TJSONObject.Create;
    Document.AddPair('pathRoots', PathRoots);
    for var Item in Subtree(Profile, Selection) do
    begin
      Json := Item.ToJson;
      if RootItems.Contains(Item) then
      begin
        Json.RemovePair('parentFolderId').Free;
        Json.AddPair('parentFolderId', '');
      end;
      Items.AddElement(Json);
      if SameText(Item.PathMode, 'relative') then
      begin
        if not Profile.PathRoots.ContainsKey(Item.BaseId) then
          raise Exception.Create('相对路径缺少根映射：' + Item.BaseId);
        if not Assigned(PathRoots.GetValue(Item.BaseId)) then
          PathRoots.AddPair(Item.BaseId, Profile.PathRoots[Item.BaseId]);
      end;
    end;
    Result := Document.ToJSON;
  finally
    RootItems.Free;
    Document.Free;
  end;
end;

// 2026-11-14：先在独立草稿校验整批记录和父链，再分配新标识后提交；失败不残留半批项目。
class function TItemTree.ImportItems(const Profile: TProfile; const Payload,
  CategoryId, FolderId: string): TArray<TLaunchItem>;
var
  Value: TJSONValue;
  Items: TJSONArray;
  JsonRoots: TJSONObject;
  Draft: TProfile;
  Category: TCategory;
  IdMap, RootMap, NewRoots: TDictionary<string, string>;
  RootItems: TList<TLaunchItem>;
  OldId, SourceRoot, DestinationRoot, RootPath: string;
  Offset: Integer;
begin
  Result := nil;
  Profile.Validate;
  CheckDestination(Profile, CategoryId, FolderId);
  if Length(Payload) > 10 * 1024 * 1024 then
    raise Exception.Create('剪贴板项目数据超过10MB限制。');
  Value := TJSONObject.ParseJSONValue(Payload);
  Draft := TProfile.Create;
  IdMap := TDictionary<string, string>.Create;
  RootMap := TDictionary<string, string>.Create;
  NewRoots := TDictionary<string, string>.Create;
  RootItems := TList<TLaunchItem>.Create;
  try
    Items := nil;
    JsonRoots := nil;
    if Value is TJSONArray then Items := TJSONArray(Value)
    else if Value is TJSONObject then
    begin
      if TJSONObject(Value).GetValue<Integer>('version', 0) <> 2 then
        raise Exception.Create('不支持的剪贴板项目版本。');
      Items := TJSONObject(Value).GetValue<TJSONArray>('items', nil);
      JsonRoots := TJSONObject(Value).GetValue<TJSONObject>('pathRoots', nil);
    end;
    if not Assigned(Items) or (Items.Count = 0) or (Items.Count > 10000) then
      raise Exception.Create('剪贴板缺少有效项目列表。');
    Category := TCategory.Create;
    Category.Id := CategoryId;
    Category.Name := '粘贴校验';
    Draft.Categories.Add(Category);
    for var Json in Items do
    begin
      if not (Json is TJSONObject) then raise Exception.Create('剪贴板包含无效项目。');
      var Item := TLaunchItem.FromJson(TJSONObject(Json));
      Draft.Items.Add(Item);
      Item.CategoryId := CategoryId;
    end;
    Draft.Validate;
    for var Item in Draft.Items do
    begin
      OldId := Item.Id;
      IdMap.Add(OldId, TGUID.NewGuid.ToString);
      if SameText(Item.PathMode, 'relative') then
      begin
        SourceRoot := Item.BaseId;
        if SourceRoot = '' then raise Exception.Create('相对路径缺少根标识。');
        if not RootMap.ContainsKey(SourceRoot) then
        begin
          RootPath := '';
          if Assigned(JsonRoots) then RootPath := JsonRoots.GetValue<string>(SourceRoot, '');
          if (RootPath = '') and Profile.PathRoots.ContainsKey(SourceRoot) then
            RootPath := Profile.PathRoots[SourceRoot];
          if Trim(RootPath) = '' then raise Exception.Create('相对路径缺少根映射。');
          DestinationRoot := SourceRoot;
          if Profile.PathRoots.ContainsKey(SourceRoot) and
            not SameText(Profile.PathRoots[SourceRoot], RootPath) then
            DestinationRoot := TGUID.NewGuid.ToString;
          RootMap.Add(SourceRoot, DestinationRoot);
          if not Profile.PathRoots.ContainsKey(DestinationRoot) then
            NewRoots.Add(DestinationRoot, RootPath);
        end;
      end;
    end;
    Offset := Length(Children(Profile, CategoryId, FolderId));
    for var Item in Draft.Items do
    begin
      Item.Id := IdMap[Item.Id];
      if Item.ParentFolderId = '' then RootItems.Add(Item)
      else Item.ParentFolderId := IdMap[Item.ParentFolderId];
      if SameText(Item.PathMode, 'relative') then Item.BaseId := RootMap[Item.BaseId];
      // 复制项目不重复抢占原项目的全局热键，原始按键字段仍保留供用户重新启用。
      Item.HotkeyEnabled := False;
      Item.CreatedAtUtc := TTimeZone.Local.ToUniversalTime(Now);
      Item.UpdatedAtUtc := Item.CreatedAtUtc;
    end;
    RootItems.Sort(ItemComparer);
    NumberItems(Children(Profile, CategoryId, FolderId));
    for var I := 0 to RootItems.Count - 1 do
    begin
      RootItems[I].ParentFolderId := FolderId;
      RootItems[I].SortOrder := Offset + I;
    end;
    Result := RootItems.ToArray;
    for var Pair in NewRoots do Profile.PathRoots.Add(Pair.Key, Pair.Value);
    while Draft.Items.Count > 0 do
      Profile.Items.Add(Draft.Items.Extract(Draft.Items[0]));
  finally
    RootItems.Free;
    NewRoots.Free;
    RootMap.Free;
    IdMap.Free;
    Draft.Free;
    Value.Free;
  end;
end;

end.
