unit Services.Categories;

interface

uses
  System.SysUtils, System.Math, Domain.Model;

type
  TCategoryCommand = (ccRename, ccChooseIcon, ccTextOnly, ccIconOnly,
    ccIconAndText, ccToggleLock, ccDelete);

  TCategoryService = class
  public
    class function Find(const Profile: TProfile; const Id: string): TCategory; static;
    class function CanExecute(const Profile: TProfile; const Id: string;
      const Command: TCategoryCommand): Boolean; static;
    class function Rename(const Profile: TProfile; const Id, Name: string): Boolean; static;
    class function SetIcon(const Profile: TProfile; const Id, IconName: string): Boolean; static;
    class function SetDisplayMode(const Profile: TProfile;
      const Id, Mode: string): Boolean; static;
    class function ToggleLock(const Profile: TProfile; const Id: string): Boolean; static;
    class function Delete(const Profile: TProfile; const Id: string): string; static;
  end;

function CategoryCommandCaption(const Command: TCategoryCommand): string;

implementation

uses
  System.DateUtils;

// 2026-11-14：菜单文字带有参考图助记键；业务逻辑只使用稳定枚举。
function CategoryCommandCaption(const Command: TCategoryCommand): string;
const
  Captions: array[TCategoryCommand] of string = ('修改标题(&T)', '选择图标(&U)',
    '仅标题(&V)', '仅图标(&W)', '标题和图标(&X)', '禁止修改（非密码保护）(&Y)', '删除(&Z)');
begin
  Result := Captions[Command];
end;

// 2026-11-14：按持久化ID寻找右键目标，避免栏目滚动或删除后误操作其他栏目。
class function TCategoryService.Find(const Profile: TProfile; const Id: string): TCategory;
begin
  Result := nil;
  for var Category in Profile.Categories do
    if SameText(Category.Id, Id) then Exit(Category);
end;

// 2026-11-14：锁定后仅允许解除锁定，最后一个栏目禁止删除。
class function TCategoryService.CanExecute(const Profile: TProfile; const Id: string;
  const Command: TCategoryCommand): Boolean;
var
  Category: TCategory;
begin
  Category := Find(Profile, Id);
  Result := Assigned(Category);
  if not Result then Exit;
  Result := (Command = ccToggleLock) or not Category.IsLocked;
  if Command = ccDelete then Result := Result and (Profile.Categories.Count > 1);
end;

// 2026-11-14：服务层再次检查锁定和目标存在，不能只依赖菜单灰显。
function EditableCategory(const Profile: TProfile; const Id: string): TCategory;
begin
  Result := TCategoryService.Find(Profile, Id);
  if not Assigned(Result) then raise Exception.Create('栏目已经不存在，请重新打开菜单。');
  if Result.IsLocked then raise Exception.Create('栏目已禁止修改，请先解除编辑锁。');
end;

// 2026-11-14：标题去除首尾空白，拒绝空值和换行，相同标题不产生修改记录。
class function TCategoryService.Rename(const Profile: TProfile;
  const Id, Name: string): Boolean;
var
  Category: TCategory;
  Value: string;
begin
  Category := EditableCategory(Profile, Id);
  Value := Trim(Name);
  if (Value = '') or (Length(Value) > 128) or
    (Pos(#13, Value) > 0) or (Pos(#10, Value) > 0) then
    raise Exception.Create('栏目标题需为1至128个字符，且不能包含换行。');
  Result := Category.Name <> Value;
  if not Result then Exit;
  Category.Name := Value;
  Category.UpdatedAtUtc := TTimeZone.Local.ToUniversalTime(Now);
end;

// 2026-11-14：图标引用沿用原JSON字段，与原生备份的栏目资源打包保持兼容。
class function TCategoryService.SetIcon(const Profile: TProfile;
  const Id, IconName: string): Boolean;
var
  Category: TCategory;
begin
  Category := EditableCategory(Profile, Id);
  if Trim(IconName) = '' then raise Exception.Create('请选择有效图标。');
  Result := Category.IconName <> IconName;
  if not Result then Exit;
  Category.IconName := IconName;
  Category.UpdatedAtUtc := TTimeZone.Local.ToUniversalTime(Now);
end;

// 2026-11-14：三个显示模式互斥，拒绝未知配置并保留现有正确模式。
class function TCategoryService.SetDisplayMode(const Profile: TProfile;
  const Id, Mode: string): Boolean;
var
  Category: TCategory;
begin
  Category := EditableCategory(Profile, Id);
  if (Mode <> 'text-only') and (Mode <> 'icon-only') and (Mode <> 'icon-text') then
    raise Exception.Create('不支持的栏目显示方式。');
  Result := Category.DisplayMode <> Mode;
  if not Result then Exit;
  Category.DisplayMode := Mode;
  Category.UpdatedAtUtc := TTimeZone.Local.ToUniversalTime(Now);
end;

// 2026-11-14：编辑锁可直接解除，不设置或暗示密码认证，重启后继续保持状态。
class function TCategoryService.ToggleLock(const Profile: TProfile; const Id: string): Boolean;
var
  Category: TCategory;
begin
  Category := Find(Profile, Id);
  if not Assigned(Category) then raise Exception.Create('栏目已经不存在。');
  Category.IsLocked := not Category.IsLocked;
  Category.UpdatedAtUtc := TTimeZone.Local.ToUniversalTime(Now);
  Result := True;
end;

// 2026-11-14：删除栏目及完整项目子树，只移除启动记录，绝不删除目标磁盘文件。
class function TCategoryService.Delete(const Profile: TProfile; const Id: string): string;
var
  Category: TCategory;
  Index, I: Integer;
begin
  Category := EditableCategory(Profile, Id);
  if Profile.Categories.Count <= 1 then raise Exception.Create('至少需要保留一个栏目。');
  Index := Profile.Categories.IndexOf(Category);
  for I := Profile.Items.Count - 1 downto 0 do
    if SameText(Profile.Items[I].CategoryId, Id) then Profile.Items.Delete(I);
  Profile.Categories.Delete(Index);
  for I := 0 to Profile.Categories.Count - 1 do Profile.Categories[I].SortOrder := I;
  Result := Profile.Categories[Min(Index, Profile.Categories.Count - 1)].Id;
  if SameText(Profile.LastCategoryId, Id) then Profile.LastCategoryId := Result;
end;

end.
