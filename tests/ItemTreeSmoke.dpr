program ItemTreeSmoke;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.JSON, System.IOUtils, System.Generics.Collections,
  Domain.Model, Services.ItemTree, Services.Backup, Infrastructure.ProfileStore;

// 2026-11-14：测试失败时输出明确的层级操作条件，不启动外部程序。
procedure Check(const Value: Boolean; const MessageText: string);
begin
  if not Value then raise Exception.Create(MessageText);
end;

// 2026-11-14：构造磁盘文件记录，测试仅操作内存而不删除任何磁盘文件。
function AddFile(const Profile: TProfile; const CategoryId, ParentId,
  Name: string; const Order: Integer): TLaunchItem;
begin
  Result := TLaunchItem.Create;
  Result.CategoryId := CategoryId;
  Result.ParentFolderId := ParentId;
  Result.Name := Name;
  Result.Target := 'C:\Windows\notepad.exe';
  Result.SortOrder := Order;
  Profile.Items.Add(Result);
end;

// 2026-11-14：验证容器边界、整棵移动、自身循环拒绝、多选排序、复制重映射与批量删除。
procedure TestTree;
var
  Profile, Loaded: TProfile;
  Category, Other: TCategory;
  Folder, Nested, Child, Disk, A, B, C, Grouped: TLaunchItem;
  Items, Copied: TArray<TLaunchItem>;
  Payload, Before: string;
  Json: TJSONObject;
  Rejected: Boolean;
  Count: Integer;
begin
  Profile := TProfile.Create;
  Loaded := TProfile.Create;
  try
    Category := TCategory.Create;
    Category.Name := '主栏目';
    Profile.Categories.Add(Category);
    Other := TCategory.Create;
    Other.Name := '第二栏目';
    Profile.Categories.Add(Other);
    Folder := TItemTree.CreateFolder(Profile, Category.Id, '', '工具');
    Nested := TItemTree.CreateFolder(Profile, Category.Id, Folder.Id, '子文件夹');
    Child := AddFile(Profile, Category.Id, Nested.Id, '记事本', 0);
    Child.HotkeyEnabled := True;
    Child.HotkeyKey := Ord('K');
    Child.HotkeyModifiers := 6;
    Disk := AddFile(Profile, Category.Id, '', '磁盘目录', 1);
    Disk.Kind := lkFolder;
    Disk.Target := 'C:\Windows';
    Check(Folder.IsPanelFolder and not Disk.IsPanelFolder, '磁盘目录和面板容器未区分');
    Check(Length(TItemTree.Children(Profile, Category.Id, '')) = 2, '根视图混入后代');
    Check(Length(TItemTree.Children(Profile, Category.Id, Folder.Id)) = 1, '直接子项过滤错误');
    Check(TItemTree.IsWithin(Profile, Child, Folder.Id), '递归搜索范围错误');
    Items := TItemTree.Roots(Profile, [Folder, Child, Folder]);
    Check((Length(Items) = 1) and (Items[0] = Folder), '祖先去重错误');
    Rejected := False;
    Before := TItemTree.ExportItems(Profile, [Folder]);
    try TItemTree.Move(Profile, [Folder], Category.Id, Nested.Id);
    except on E: Exception do Rejected := True; end;
    Check(Rejected and (Before = TItemTree.ExportItems(Profile, [Folder])), '移入后代未原子拒绝');
    Rejected := False;
    try TItemTree.Move(Profile, [Folder], Category.Id, Folder.Id);
    except on E: Exception do Rejected := True; end;
    Check(Rejected, '允许移入自身');
    Rejected := False;
    try TItemTree.Move(Profile, [Child], Category.Id, Disk.Id);
    except on E: Exception do Rejected := True; end;
    Check(Rejected, '磁盘目录被误用为面板父容器');
    TItemTree.Move(Profile, [Folder, Child], Other.Id, '');
    Check((Folder.CategoryId = Other.Id) and (Nested.CategoryId = Other.Id) and
      (Child.CategoryId = Other.Id) and (Child.ParentFolderId = Nested.Id), '跨栏目丢失子树');
    Profile.Validate;
    Payload := TItemTree.ExportItems(Profile, [Folder, Child]);
    Copied := TItemTree.ImportItems(Profile, Payload, Category.Id, '');
    Check((Length(Copied) = 1) and (Copied[0].Id <> Folder.Id), '复制根标识未重建');
    Items := TItemTree.Subtree(Profile, Copied);
    Check(Length(Items) = 3, '复制丢失后代');
    for var Item in Items do
      Check(not Item.HotkeyEnabled, '复制重复启用热键');
    Check(TItemTree.Remove(Profile, [Copied[0], Items[High(Items)]]) = 3, '多选删除重复或遗漏');
    Profile.Validate;
    Check(Profile.Items.Count = 4, '删除波及其他子树');
    Other.IsLocked := True;
    Rejected := False;
    try TItemTree.Remove(Profile, [Folder]);
    except on E: Exception do Rejected := True; end;
    Check(Rejected and Profile.Items.Contains(Folder), '服务绕过源栏目编辑锁');
    Rejected := False;
    try TItemTree.Move(Profile, [Disk], Other.Id, '');
    except on E: Exception do Rejected := True; end;
    Check(Rejected and (Disk.CategoryId = Category.Id), '服务绕过目的栏目编辑锁');
    Other.IsLocked := False;
    A := AddFile(Profile, Category.Id, '', 'A', 2);
    B := AddFile(Profile, Category.Id, '', 'B', 3);
    C := AddFile(Profile, Category.Id, '', 'C', 4);
    TItemTree.Step(Profile, [B, C], -1);
    Items := TItemTree.Children(Profile, Category.Id, '');
    Check((Items[1] = B) and (Items[2] = C) and (Items[3] = A), '多选上移顺序错误');
    TItemTree.Step(Profile, [B, C], 1);
    Items := TItemTree.Children(Profile, Category.Id, '');
    Check((Items[1] = A) and (Items[2] = B) and (Items[3] = C), '多选下移顺序错误');
    TItemTree.Move(Profile, [B, C], Category.Id, '', A.Id);
    Items := TItemTree.Children(Profile, Category.Id, '');
    Check((Items[1] = B) and (Items[2] = C), '批量排序锚点错误');
    Grouped := TItemTree.GroupSelection(Profile, [B, C], '组合');
    Check((B.ParentFolderId = Grouped.Id) and (C.ParentFolderId = Grouped.Id), '归组失败');
    TItemTree.Move(Profile, [B], Category.Id, '');
    Check(B.ParentFolderId = '', '移出文件夹失败');
    Profile.Validate;
    Json := Profile.ToJson;
    try Loaded.FromJson(Json); finally Json.Free; end;
    Check(TItemTree.FindItem(Loaded, Child.Id).ParentFolderId = Nested.Id, '配置往返丢失层级');
    Child.CategoryId := Category.Id;
    Rejected := False;
    try Profile.Validate; except on E: Exception do Rejected := True; end;
    Check(Rejected, '配置允许父子位于不同栏目');
    Child.CategoryId := Other.Id;
    Child.ParentFolderId := Disk.Id;
    Rejected := False;
    try Profile.Validate; except on E: Exception do Rejected := True; end;
    Check(Rejected, '配置允许磁盘父容器');
    Child.ParentFolderId := Nested.Id;
    Count := Profile.Items.Count;
    for var Invalid in ['not-json', '[]', '[1]',
      '[{"id":"x","name":"x","target":"x","parentFolderId":"missing"}]',
      '[{"id":"x","name":"x","target":"x"},{"id":"x","name":"y","target":"y"}]',
      '[{"id":"x","kind":"folder","name":"x","parentFolderId":"y"},' +
       '{"id":"y","kind":"folder","name":"y","parentFolderId":"x"}]',
      '{"version":9,"items":[]}'] do
    begin
      Rejected := False;
      try TItemTree.ImportItems(Profile, Invalid, Category.Id, '');
      except on E: Exception do Rejected := True; end;
      Check(Rejected and (Profile.Items.Count = Count), '无效粘贴留下半批数据：' + Invalid);
    end;
    Writeln('PASS folders, navigation scope, move, cycle guard, batch order, group, delete, copy, rollback, locks');
  finally
    Loaded.Free;
    Profile.Free;
  end;
end;

// 2026-11-14：跨配置复制保留相对路径根，名称冲突时重映射而不覆盖目的地配置。
procedure TestRelativeRoots;
var
  Source, Destination: TProfile;
  A, B: TCategory;
  Item: TLaunchItem;
  Copied: TArray<TLaunchItem>;
begin
  Source := TProfile.Create;
  Destination := TProfile.Create;
  try
    A := TCategory.Create;
    A.Name := '源';
    Source.Categories.Add(A);
    B := TCategory.Create;
    B.Name := '目的';
    Destination.Categories.Add(B);
    Item := AddFile(Source, A.Id, '', '相对路径', 0);
    Item.Target := 'Apps\app.exe';
    Item.PathMode := 'relative';
    Item.BaseId := 'app';
    Source.PathRoots.Add('app', 'D:\Source');
    Destination.PathRoots.Add('app', 'D:\Destination');
    Copied := TItemTree.ImportItems(Destination, TItemTree.ExportItems(Source, [Item]), B.Id, '');
    Check(Destination.PathRoots['app'] = 'D:\Destination', '覆盖了目的路径根');
    Check((Copied[0].BaseId <> 'app') and
      (Destination.PathRoots[Copied[0].BaseId] = 'D:\Source'), '复制丢失或误用相对路径根');
    Destination.Validate;
    Writeln('PASS relative path roots, cross-profile conflict mapping');
  finally
    Destination.Free;
    Source.Free;
  end;
end;

// 2026-11-14：用原生备份真实导出/恢复嵌套容器，重载后验证层级、顺序和磁盘目录语义。
procedure TestTreeBackup;
var
  Profile, Loaded: TProfile;
  Store: TProfileStore;
  Backup: TBackupService;
  Category: TCategory;
  Folder, Nested, Child: TLaunchItem;
  Root, Archive, FolderId, NestedId, ChildId: string;
begin
  Root := TPath.Combine(TPath.GetTempPath, 'icostart-tree-' + TGUID.NewGuid.ToString);
  Store := TProfileStore.Create(Root);
  Backup := TBackupService.Create(Store);
  Profile := TProfile.Create;
  Loaded := nil;
  try
    Category := TCategory.Create;
    Category.Name := '备份树';
    Profile.Categories.Add(Category);
    Folder := TItemTree.CreateFolder(Profile, Category.Id, '', '父文件夹');
    Nested := TItemTree.CreateFolder(Profile, Category.Id, Folder.Id, '子文件夹');
    Child := AddFile(Profile, Category.Id, Nested.Id, '磁盘目录', 7);
    Child.Kind := lkFolder;
    Child.Target := 'C:\Windows';
    Child.Notes := '中文层级往返';
    FolderId := Folder.Id;
    NestedId := Nested.Id;
    ChildId := Child.Id;
    Archive := TPath.Combine(Root, 'tree.icostart-backup');
    Store.Save(Profile);
    Backup.ExportToFile(Archive, Profile);
    Profile.Items.Clear;
    Backup.ImportFromFile(Archive, Profile);
    Loaded := Store.Load;
    Check(Loaded.Items.Count = 3, '备份丢失树记录');
    Check(TItemTree.FindItem(Loaded, FolderId).IsPanelFolder, '备份改变面板文件夹类型');
    Check(TItemTree.FindItem(Loaded, NestedId).ParentFolderId = FolderId, '备份改变子文件夹父级');
    Child := TItemTree.FindItem(Loaded, ChildId);
    Check((Child.ParentFolderId = NestedId) and (Child.SortOrder = 7) and
      not Child.IsPanelFolder and (Child.Notes = '中文层级往返'), '备份改变后代语义或顺序');
    Writeln('PASS native backup and disk reload of nested folders');
  finally
    Loaded.Free;
    Profile.Free;
    Backup.Free;
    Store.Free;
    if TDirectory.Exists(Root) then TDirectory.Delete(Root, True);
  end;
end;

begin
  try
    TestTree;
    TestRelativeRoots;
    TestTreeBackup;
    Writeln('ALL ITEM TREE TESTS PASSED');
  except
    on E: Exception do
    begin
      Writeln(E.ClassName + ': ' + E.Message);
      ExitCode := 1;
    end;
  end;
end.
