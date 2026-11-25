program SystemLinksSmoke;

uses
  System.SysUtils,
  Infrastructure.SystemLinks in 'src\Infrastructure\Infrastructure.SystemLinks.pas';

var
  Links: TArray<TSystemLink>;
  Link: TSystemLink;
  HasComputer, HasShutdown, HasPowerCpl: Boolean;
  SettingsUri: string;
begin
  // 2026-11-25：使用随源码发布的运行资源，避免测试依赖本机参考软件目录。
  Links := LoadSystemLinks('resources\System\SysLink.zh-cn.vs');
  if Length(Links) < 40 then
    raise Exception.Create('System-link fixture did not yield the expected entries.');
  for Link in Links do
  begin
    if SameText(Link.Caption, '我的电脑') then
      HasComputer := IsSafeSystemLink(Link);
    if SameText(Link.Caption, '关闭计算机') then
      HasShutdown := Link.Risk = slrConfirmationRequired;
    if SameText(Link.Caption, '电源选项') then
      HasPowerCpl := IsSafeSystemLink(Link);
  end;
  if not (HasComputer and HasShutdown and HasPowerCpl) then
    raise Exception.Create('System-link risk classification is incorrect.');
  Writeln('PASS');
end.
