program PortableCoreSmoke;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.IOUtils, System.JSON, System.Types, System.DateUtils,
  Domain.Model, Services.ItemTree, Services.Categories, Services.DesktopBinding,
  Windowing.EdgeAutoHide;

// 2026-12-06：在两个平台的实际构建机上复用同一份脱敏数据及断言。
procedure Check(const Condition: Boolean; const Reason: string);
begin
  if not Condition then raise Exception.Create(Reason);
end;

// 2026-12-06：核对序列化后的字段、栏目的排序行为及负坐标显示器的贴边位置。
procedure Verify(const Profile: TProfile);
var
  Children: TArray<TLaunchItem>;
  Item: TLaunchItem;
begin
  Check(Profile.Categories.Count = 2, 'categories');
  Check(Profile.Categories[0].Name = '办公 工具', 'Unicode');
  Check(TCategoryService.Find(Profile, 'empty').SortOrder = 1, 'empty category');
  Check(Length(TItemTree.Children(Profile, 'empty', '')) = 0, 'unexpected child');
  Children := TItemTree.Children(Profile, 'work', 'folder');
  Check((Length(Children) = 2) and (Children[0].Id = 'first') and
    (Children[1].Id = 'second'), 'child order');
  Item := Children[0];
  Check((Item.ParentFolderId = 'folder') and (Item.CategoryId = 'work'), 'parent');
  Check((Item.PathMode = 'relative') and (Item.BaseId = 'apps') and
    (Item.Target = '编辑 器\app.exe') and (Item.WorkingDirectory = '项目 A') and
    (Profile.PathRoots['apps'] = 'D:\常用 软件'), 'path');
  Check(Item.HotkeyEnabled and (Item.HotkeyModifiers = 6) and (Item.HotkeyKey = 112), 'hotkey');
  Check((Profile.SkinColor = -2147483643) and (Profile.OverlayColor = $00332211) and
    (Profile.CustomBackgroundPath = 'C:\用户壁纸\海 边.png'), 'skin');
  Check(SameDateTime(Item.CreatedAtUtc, EncodeDateTime(2026, 12, 6, 1, 2, 3, 0)), 'UTC');
  Check(DetectDockEdge(Rect(-1280, 100, -800, 500), Rect(-1280, 0, 0, 960), 12) = EdgeLeft,
    'negative monitor');
end;

// 2026-12-06：以 UTF-8 读取样本，实际编码及解析两次，覆盖读写两个方向。
procedure Run(const Sample: string);
var
  Profile: TProfile;
  Value: TJSONValue;
  Serialized: TJSONObject;
  Text: string;
  Binding: TDesktopBinding;
  Item: TLaunchItem;
begin
  Text := TFile.ReadAllText(Sample, TEncoding.UTF8);
  for var Pass := 1 to 2 do
  begin
    Profile := TProfile.Create;
    Value := TJSONObject.ParseJSONValue(Text);
    try
      Check(Value is TJSONObject, 'invalid JSON');
      Profile.FromJson(TJSONObject(Value));
      Verify(Profile);
      Item := TItemTree.FindItem(Profile, 'first');
      if Pass = 1 then
      begin
        Binding.Target := '/Applications/编辑 器.app';
        Binding.Arguments := '--open';
        Binding.WorkingDirectory := '/Users/test/项目 A';
        WriteDesktopBinding(Item, 'macos', Binding);
        Binding.Target := '/opt/编辑 器';
        Binding.Arguments := '';
        Binding.WorkingDirectory := '/home/test/项目 A';
        WriteDesktopBinding(Item, 'linux', Binding);
      end;
      Check(ReadDesktopBinding(Item, 'windows').Target = Item.Target, 'original path');
      Binding := ReadDesktopBinding(Item, 'macos');
      Check((Binding.Target = '/Applications/编辑 器.app') and (Binding.Arguments = '--open')
        and (Binding.WorkingDirectory = '/Users/test/项目 A'), 'mac binding');
      Binding := ReadDesktopBinding(Item, 'linux');
      Check((Binding.Target = '/opt/编辑 器') and (Binding.Arguments = '')
        and (Binding.WorkingDirectory = '/home/test/项目 A'), 'linux binding');
      Serialized := Profile.ToJson;
      try
        Text := Serialized.ToJSON;
      finally
        Serialized.Free;
      end;
    finally
      Value.Free;
      Profile.Free;
    end;
  end;
end;

begin
  try
    if ParamCount > 0 then Run(ParamStr(1))
    else Run(TPath.Combine('fixtures', 'portable-profile.json'));
    Writeln('PASS portable profile, tree, UTC, hotkeys and edge geometry');
  except
    on E: Exception do
    begin
      Writeln(E.ClassName, ': ', E.Message);
      ExitCode := 1;
    end;
  end;
end.
