program FunctionalSmoke;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.IOUtils, System.JSON, System.Generics.Collections, Winapi.Windows,
  Domain.Model,
  Infrastructure.Launching,
  Infrastructure.SystemActions,
  Infrastructure.SystemLinks;

// 2026-11-14：断言提供清晰失败位置，测试不启动程序、不执行任何电源动作。
procedure Check(const Condition: Boolean; const MessageText: string);
begin
  if not Condition then raise Exception.Create(MessageText);
end;

// 2026-11-14：验证运行方式、变量展开、参数边界、路径根及越界拒绝。
procedure TestLaunching;
var
  Profile: TProfile;
  Item: TLaunchItem;
  Request: TLaunchRequest;
  Rejected: Boolean;
begin
  Profile := TProfile.Create;
  Item := TLaunchItem.Create;
  try
    Item.Target := '%WINDIR%\notepad.exe';
    Item.Arguments := '"含空格的文件.txt" /option';
    Item.WorkingDirectory := '%WINDIR%';
    Item.RunMode := 'maximized';
    Request := BuildLaunchRequest(Item, Profile);
    Check(Request.Target = GetEnvironmentVariable('WINDIR') + '\notepad.exe', '环境变量未展开');
    Check(Request.Arguments = Item.Arguments, '参数边界改变');
    Check(Request.WorkingDirectory = GetEnvironmentVariable('WINDIR'), '工作目录未展开');
    Check(Request.ShowCommand = SW_SHOWMAXIMIZED, '最大化运行未生效');
    Item.RunMode := 'minimized';
    Check(BuildLaunchRequest(Item, Profile).ShowCommand = SW_SHOWMINIMIZED, '最小化运行未生效');
    Item.RunMode := 'normal';
    Check(BuildLaunchRequest(Item, Profile).ShowCommand = SW_SHOWNORMAL, '正常运行未生效');
    Profile.PathRoots.Add('fixture', 'C:\Fixture');
    Item.PathMode := 'relative';
    Item.BaseId := 'fixture';
    Item.Target := 'Apps\app.exe';
    Item.WorkingDirectory := 'Apps';
    Request := BuildLaunchRequest(Item, Profile);
    Check(Request.Target = 'C:\Fixture\Apps\app.exe', '相对目标错误');
    Check(Request.WorkingDirectory = 'C:\Fixture\Apps', '相对工作目录错误');
    Item.Target := '..\outside.exe';
    Rejected := False;
    try
      BuildLaunchRequest(Item, Profile);
    except
      on E: Exception do Rejected := True;
    end;
    Check(Rejected, '路径越界没有拒绝');
    Item.BaseId := 'missing';
    Rejected := False;
    try
      BuildLaunchRequest(Item, Profile);
    except
      on E: Exception do Rejected := True;
    end;
    Check(Rejected, '未知路径根没有拒绝');
  finally
    Item.Free;
    Profile.Free;
  end;
end;

// 2026-12-18：只验证右键定位目标，不打开资源管理器或执行任何测试项目。
procedure TestItemLocation;
var
  Profile: TProfile;
  Item: TLaunchItem;
  Root, FileName: string;
  Rejected: Boolean;
begin
  Root := TPath.Combine(TPath.GetTempPath, TGUID.NewGuid.ToString);
  FileName := TPath.Combine(Root, '带空格, 测试.txt');
  TDirectory.CreateDirectory(Root);
  Profile := TProfile.Create;
  Item := TLaunchItem.Create;
  try
    TFile.WriteAllText(FileName, 'fixture');
    Item.Kind := lkFile;
    Item.Target := FileName;
    Item.Arguments := '/ignored';
    Item.WorkingDirectory := '%WINDIR%';
    Check(ResolveItemLocation(Item, Profile) = FileName, '未定位到实际文件');
    Item.Kind := lkFolder;
    Item.Target := '%WINDIR%';
    Check(SameText(ResolveItemLocation(Item, Profile), GetEnvironmentVariable('WINDIR')), '目录变量未展开');
    Item.Target := '';
    Check(not CanLocateItem(Item), '面板文件夹不应允许定位');
    Item.Target := FileName;
    for var Kind in [lkUrl, lkSystem, lkText] do
    begin
      Item.Kind := Kind;
      Check(not CanLocateItem(Item), '非磁盘项目不应允许定位');
    end;
    Item.Kind := lkFile;
    Item.Target := 'systemlink:explorer';
    Check(not CanLocateItem(Item), '系统链接不应允许定位');
    Profile.PathRoots.Add('fixture', Root);
    Item.PathMode := 'relative';
    Item.BaseId := 'fixture';
    Item.Target := ExtractFileName(FileName);
    Check(ResolveItemLocation(Item, Profile) = FileName, '相对目标定位错误');
    TFile.Delete(FileName);
    Rejected := False;
    try
      ResolveItemLocation(Item, Profile);
    except
      on E: Exception do Rejected := True;
    end;
    Check(Rejected, '失效目标没有拒绝');
  finally
    Item.Free;
    Profile.Free;
    if TFile.Exists(FileName) then TFile.Delete(FileName);
    TDirectory.Delete(Root);
  end;
end;

// 2026-11-14：验证皮肤字段重载、旧 JSON 回退及 Alpha 边界。
procedure TestSkinPersistence;
var
  Source, Loaded: TProfile;
  Json: TJSONObject;
begin
  Source := TProfile.Create;
  Loaded := TProfile.Create;
  try
    Source.EnsureDefaults;
    Source.SkinMode := 'color';
    Source.SkinColor := $00123456;
    Source.WindowAlpha := 178;
    Source.OverlayAlpha := 82;
    Source.CustomBackgroundPath := 'C:\Fixture\图片.png';
    Json := Source.ToJson;
    try
      Loaded.FromJson(Json);
    finally
      Json.Free;
    end;
    Check((Loaded.SkinMode = 'color') and (Loaded.SkinColor = $00123456) and
      (Loaded.WindowAlpha = 178) and (Loaded.OverlayAlpha = 82) and
      (Loaded.CustomBackgroundPath = Source.CustomBackgroundPath), '皮肤往返丢失');
    Json := TJSONObject.ParseJSONValue('{"customBackgroundPath":"wall.png","windowAlpha":999}') as TJSONObject;
    try
      Loaded.FromJson(Json);
      Check((Loaded.SkinMode = 'picture') and (Loaded.WindowAlpha = 255), '旧配置或上限错误');
    finally
      Json.Free;
    end;
    Json := TJSONObject.ParseJSONValue('{"skinMode":"invalid","windowAlpha":-5}') as TJSONObject;
    try
      Loaded.AutoHide := False;
      Loaded.AlwaysOnTop := True;
      Loaded.PanelWidth := 900;
      Loaded.FromJson(Json);
      Check((Loaded.SkinMode = 'skin') and (Loaded.WindowAlpha = 50), '非法模式或下限错误');
      Check(Loaded.AutoHide and not Loaded.AlwaysOnTop and (Loaded.PanelWidth = 480), '旧配置继承了上次导入的设置');
    finally
      Json.Free;
    end;
  finally
    Loaded.Free;
    Source.Free;
  end;
end;

// 2026-11-14：验证所有动作路由及未确认执行拒绝，绝不发送实际关机等请求。
procedure TestPowerRequests;
var
  Action, Parsed: TSystemAction;
  Request: TSystemActionRequest;
  ErrorText: string;
begin
  for Action := Low(TSystemAction) to High(TSystemAction) do
  begin
    Check(TrySystemActionTarget(SystemActionTarget(Action), Parsed) and (Parsed = Action), '动作目标往返失败');
    Check(not TryExecuteSystemAction(Action, False, ErrorText), '未确认动作可执行');
    Check(ErrorText <> '', '未确认动作缺少说明');
  end;
  Request := BuildSystemActionRequest(saSleep);
  Check((Request.Method = samSuspend) and not Request.Hibernate, '睡眠被映射为休眠');
  Request := BuildSystemActionRequest(saHibernate);
  Check((Request.Method = samSuspend) and Request.Hibernate, '休眠被映射为睡眠');
  Check(BuildSystemActionRequest(saMonitorOff).Method = samMonitor, '显示器关闭缺少执行器');
  Check(BuildSystemActionRequest(saShutdown).ExitFlags = EWX_POWEROFF, '关机映射错误');
  Check(BuildSystemActionRequest(saRestart).ExitFlags = EWX_REBOOT, '重启映射错误');
end;

// 2026-11-14：核对 59 项分组、唯一 ID、准确目标及不可用原因。
procedure TestCatalog;
var
  Links: TArray<TSystemLink>;
  Link, Found: TSystemLink;
  Ids: TDictionary<string, Boolean>;
  Groups: TDictionary<string, Integer>;
  Count: Integer;
  Uri: string;
begin
  Links := LoadSystemLinks(SystemLinksResourcePath);
  Writeln('Loaded entries: ', Length(Links));
  Check(Length(Links) = 59, '系统目录不是 59 项');
  Ids := TDictionary<string, Boolean>.Create;
  Groups := TDictionary<string, Integer>.Create;
  try
    for Link in Links do
    begin
      Check(not Ids.ContainsKey(Link.Id), '系统 ID 重复：' + Link.Id);
      Ids.Add(Link.Id, True);
      if not Groups.TryGetValue(Link.Section, Count) then Count := 0;
      Groups.AddOrSetValue(Link.Section, Count + 1);
      Check((Link.Kind <> slkUnavailable) or (Link.UnavailableReason <> ''), '不可用项目无说明');
      Check((Link.Kind = slkUnavailable) or (Link.Target <> ''), '可用项目没有目标');
    end;
    Check((Groups['系统链接'] = 11) and (Groups['系统操作'] = 15) and
      (Groups['特殊功能'] = 17) and (Groups['控制面板'] = 16), '分组数量错误');
    Check(FindSystemLink('systemlink:folderoptions', Found) and
      (Found.Target = 'control.exe') and (Found.Arguments = '/name Microsoft.FolderOptions'), '文件夹选项错误');
    Check(FindSystemLink('systemlink:keyboard', Found) and
      (Found.Arguments = 'keyboard'), '键盘入口错误');
    Check(FindSystemLink('systemlink:dormancy', Found) and
      (Found.Target = 'system:hibernate'), '目录休眠映射错误');
    Check(not TryMapModernSettings('?main.cpl @1,,1', Uri), '键盘误跳鼠标');
    Check(not TryMapModernSettings('*rundll32.exe shell32.dll,Control_RunDLL', Uri), '泛化跳转设置首页');
    Writeln('Catalog: ', Length(Links), ' entries, ', Groups.Count, ' groups');
  finally
    Groups.Free;
    Ids.Free;
  end;
end;

begin
  try
    TestLaunching;
    TestItemLocation;
    TestSkinPersistence;
    TestPowerRequests;
    TestCatalog;
    Writeln('PASS: launching, item location, skin persistence, power requests, shared catalog');
  except
    on E: Exception do
    begin
      Writeln('FAIL: ', E.Message);
      Halt(1);
    end;
  end;
end.
