unit Infrastructure.Launching;

interface

uses
  Domain.Model;

type
  TLaunchRequest = record
    Target: string;
    Arguments: string;
    WorkingDirectory: string;
    ShowCommand: Integer;
  end;

function BuildLaunchRequest(const Item: TLaunchItem;
  const Profile: TProfile): TLaunchRequest;

implementation

uses
  Winapi.Windows, System.SysUtils, System.IOUtils, Infrastructure.Paths;

// 2026-11-14：展开环境变量，保留目标和参数的边界，不拼接 Shell 命令行。
function ExpandLaunchEnvironment(const Value: string): string;
var
  Required: Cardinal;
begin
  if Value = '' then Exit('');
  Required := ExpandEnvironmentStrings(PChar(Value), nil, 0);
  if Required = 0 then RaiseLastOSError;
  SetLength(Result, Required);
  if ExpandEnvironmentStrings(PChar(Value), PChar(Result), Required) = 0 then
    RaiseLastOSError;
  SetLength(Result, Required - 1);
end;

// 2026-11-14：统一运行方式与路径根映射；拒绝未知配置，避免用错误方式启动。
function BuildLaunchRequest(const Item: TLaunchItem;
  const Profile: TProfile): TLaunchRequest;
var
  Root: string;
begin
  if not Assigned(Item) or not Assigned(Profile) then
    raise Exception.Create('启动项目或配置不存在。');
  if (Item.Kind = lkText) or Item.Target.StartsWith('system:') then
    raise Exception.Create('此项目必须交给对应的动作执行器。');
  Result.Target := ExpandLaunchEnvironment(Trim(Item.Target));
  Result.Arguments := ExpandLaunchEnvironment(Item.Arguments);
  Result.WorkingDirectory := ExpandLaunchEnvironment(Item.WorkingDirectory);
  if Result.Target = '' then raise Exception.Create('启动目标不能为空。');
  if SameText(Item.RunMode, 'minimized') then
    Result.ShowCommand := SW_SHOWMINIMIZED
  else if SameText(Item.RunMode, 'maximized') then
    Result.ShowCommand := SW_SHOWMAXIMIZED
  else if (Item.RunMode = '') or SameText(Item.RunMode, 'normal') then
    Result.ShowCommand := SW_SHOWNORMAL
  else
    raise Exception.Create('未知运行方式：' + Item.RunMode);
  if SameText(Item.PathMode, 'relative') then
  begin
    if not Profile.PathRoots.TryGetValue(Item.BaseId, Root) then
      raise Exception.Create('尚未映射路径根：' + Item.BaseId);
    Root := ExpandLaunchEnvironment(Root);
    Result.Target := ResolveRelativePath(Root, Result.Target);
    if (Result.WorkingDirectory <> '') and
      not TPath.IsPathRooted(Result.WorkingDirectory) then
      Result.WorkingDirectory := ResolveRelativePath(Root, Result.WorkingDirectory);
  end
  else if (Item.PathMode <> '') and not SameText(Item.PathMode, 'absolute') then
    raise Exception.Create('未知路径模式：' + Item.PathMode);
end;

end.
