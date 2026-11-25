program CategoryMenuSmoke;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Classes, System.Types, System.IOUtils, System.JSON,
  Vcl.Graphics, Domain.Model, Services.Categories,
  Infrastructure.ProfileStore, Services.Backup;

// 2026-11-14：失败立即返回非零退出码，验证菜单背后的数据约束与持久化。
procedure Check(const Condition: Boolean; const MessageText: string);
begin
  if not Condition then raise Exception.Create(MessageText);
end;

// 2026-11-14：生成完整子树，删除栏目应移除全部后代但保留另一个栏目的项目。
function AddItem(const Profile: TProfile; const CategoryId, ParentId,
  Name, Target: string): TLaunchItem;
begin
  Result := TLaunchItem.Create;
  Result.CategoryId := CategoryId;
  Result.ParentFolderId := ParentId;
  Result.Name := Name;
  Result.Target := Target;
  if Target = '' then Result.Kind := lkFolder else Result.Kind := lkFile;
  Profile.Items.Add(Result);
end;

// 2026-11-14：测试锁定绕过、三态互斥、稳定ID、无效输入原子拒绝和删除保护。
procedure CheckCommands;
var
  Profile, Restored: TProfile;
  First, Second: TCategory;
  Root, Child: TLaunchItem;
  FirstId, SecondId, Snapshot, NextId: string;
  Json: TJSONObject;
  Rejected: Boolean;
begin
  Profile := TProfile.Create;
  Restored := TProfile.Create;
  try
    First := TCategory.Create;
    First.Name := '第一栏目';
    Profile.Categories.Add(First);
    Second := TCategory.Create;
    Second.Name := '第二栏目';
    Profile.Categories.Add(Second);
    FirstId := First.Id;
    SecondId := Second.Id;
    Root := AddItem(Profile, FirstId, '', '面板文件夹', '');
    Child := AddItem(Profile, FirstId, Root.Id, '子文件夹', '');
    AddItem(Profile, FirstId, Child.Id, '深层启动项', 'C:\Windows\notepad.exe');
    AddItem(Profile, SecondId, '', '其他栏目启动项', 'C:\Windows\notepad.exe');
    Profile.LastCategoryId := FirstId;
    Profile.Validate;
    Check(TCategoryService.Rename(Profile, SecondId, ' 中文 & 标题 '), 'Rename changed');
    Check(Second.Name = '中文 & 标题', 'Unicode title trim');
    Check(First.Name = '第一栏目', 'Noncurrent target must not change active category');
    Check(not TCategoryService.Rename(Profile, SecondId, Second.Name), 'Rename no-op');
    Rejected := False;
    try TCategoryService.Rename(Profile, SecondId, '  ');
    except on E: Exception do Rejected := True; end;
    Check(Rejected and (Second.Name = '中文 & 标题'), 'Empty title rejected');
    Rejected := False;
    try TCategoryService.Rename(Profile, SecondId, StringOfChar('A', 129));
    except on E: Exception do Rejected := True; end;
    Check(Rejected, 'Long title rejected');
    for var Mode in ['text-only', 'icon-only', 'icon-text'] do
    begin
      TCategoryService.SetDisplayMode(Profile, SecondId, Mode);
      Check(Second.DisplayMode = Mode, 'Display modes');
      Check(not TCategoryService.SetDisplayMode(Profile, SecondId, Mode), 'Mode no-op');
    end;
    Rejected := False;
    try TCategoryService.SetDisplayMode(Profile, SecondId, 'unknown');
    except on E: Exception do Rejected := True; end;
    Check(Rejected and (Second.DisplayMode = 'icon-text'), 'Unknown mode rejected');
    TCategoryService.SetIcon(Profile, SecondId, 'star');
    Check(Second.IconName = 'star', 'Chosen icon retained');
    TCategoryService.ToggleLock(Profile, SecondId);
    for var Command := Low(TCategoryCommand) to High(TCategoryCommand) do
      Check(TCategoryService.CanExecute(Profile, SecondId, Command) =
        (Command = ccToggleLock), 'Locked command permissions');
    Rejected := False;
    try TCategoryService.Rename(Profile, SecondId, '绕过锁');
    except on E: Exception do Rejected := True; end;
    Check(Rejected and (Second.Name = '中文 & 标题'), 'Service enforces lock');
    Rejected := False;
    try TCategoryService.Delete(Profile, SecondId);
    except on E: Exception do Rejected := True; end;
    Check(Rejected and (Profile.Categories.Count = 2), 'Locked deletion rejected');
    TCategoryService.ToggleLock(Profile, SecondId);
    Profile.Categories.Exchange(0, 1);
    Check(TCategoryService.Find(Profile, SecondId) = Second, 'Stable ID survives reorder');
    Json := Profile.ToJson;
    try Snapshot := Json.ToJSON; finally Json.Free; end;
    NextId := TCategoryService.Delete(Profile, FirstId);
    Check((NextId = SecondId) and (Profile.LastCategoryId = SecondId), 'Next active category');
    Check((Profile.Items.Count = 1) and (Profile.Items[0].CategoryId = SecondId), 'Complete subtree removed');
    Check((Profile.Categories.Count = 1) and (Second.SortOrder = 0), 'Renumber categories');
    Profile.Validate;
    Check(not TCategoryService.CanExecute(Profile, SecondId, ccDelete), 'Last category disabled');
    Rejected := False;
    try TCategoryService.Delete(Profile, SecondId);
    except on E: Exception do Rejected := True; end;
    Check(Rejected and (Profile.Categories.Count = 1), 'Last category service guard');
    Check(not TCategoryService.CanExecute(Profile, FirstId, ccRename), 'Stale menu target rejected');
    Json := TJSONObject.ParseJSONValue(Snapshot) as TJSONObject;
    try Restored.FromJson(Json); finally Json.Free; end;
    Restored.Validate;
    Check((Restored.Categories.Count = 2) and (Restored.Items.Count = 4), 'Undo snapshot restores full category');
  finally
    Restored.Free;
    Profile.Free;
  end;
end;

// 2026-11-14：验证中文标题、显示模式、锁定和外部图标的磁盘往返及真实备份恢复。
procedure CheckPersistence;
var
  Root, IconPath, TargetPath, BackupPath, Id: string;
  Store: TProfileStore;
  Profile, Reloaded: TProfile;
  Service: TBackupService;
  Picture: TBitmap;
begin
  Root := TPath.Combine(TPath.GetTempPath, 'icostart-category-' + TGUID.NewGuid.ToString);
  TDirectory.CreateDirectory(Root);
  Store := TProfileStore.Create(TPath.Combine(Root, 'profile'));
  Profile := Store.Load;
  Service := TBackupService.Create(Store);
  try
    IconPath := TPath.Combine(Root, '栏目图标.bmp');
    TargetPath := TPath.Combine(Root, '目标文件.txt');
    TFile.WriteAllText(TargetPath, 'must remain');
    Picture := TBitmap.Create;
    try
      Picture.SetSize(20, 20);
      Picture.Canvas.Brush.Color := $0088CC33;
      Picture.Canvas.FillRect(Rect(0, 0, 20, 20));
      Picture.SaveToFile(IconPath);
    finally Picture.Free; end;
    Id := Profile.Categories[0].Id;
    TCategoryService.Rename(Profile, Id, '中文 & 工具');
    TCategoryService.SetDisplayMode(Profile, Id, 'icon-only');
    TCategoryService.SetIcon(Profile, Id, IconPath);
    TCategoryService.ToggleLock(Profile, Id);
    Store.Save(Profile);
    Reloaded := Store.Load;
    try
      Check((Reloaded.Categories[0].Name = '中文 & 工具') and
        (Reloaded.Categories[0].DisplayMode = 'icon-only') and
        (Reloaded.Categories[0].IconName = IconPath) and Reloaded.Categories[0].IsLocked,
        'Restart persistence');
    finally Reloaded.Free; end;
    BackupPath := TPath.Combine(Root, 'category.icostart-backup');
    Service.ExportToFile(BackupPath, Profile);
    TFile.Move(IconPath, IconPath + '.moved');
    Service.ImportFromFile(BackupPath, Profile);
    Check(TFile.Exists(Profile.Categories[0].IconName), 'Portable category icon backup');
    Check(Profile.Categories[0].IsLocked and (Profile.Categories[0].DisplayMode = 'icon-only'),
      'Backup mode and lock retained');
    TCategoryService.ToggleLock(Profile, Id);
    var Extra := TCategory.Create;
    Extra.Name := '保留栏目';
    Profile.Categories.Add(Extra);
    Profile.Items[0].Target := TargetPath;
    TCategoryService.Delete(Profile, Id);
    Check(TFile.Exists(TargetPath), 'Deleting category must not delete target files');
    Check(TFile.Exists(Profile.CustomBackgroundPath) or (Profile.CustomBackgroundPath = ''), 'Other resources remain');
  finally
    Service.Free;
    Profile.Free;
    Store.Free;
  end;
end;

begin
  try
    CheckCommands;
    CheckPersistence;
    Writeln('PASS CategoryMenuSmoke: commands, locks, delete, undo, persistence and backup');
  except
    on E: Exception do
    begin
      Writeln(E.Message);
      Halt(1);
    end;
  end;
end.
