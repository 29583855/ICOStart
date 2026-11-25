program DomainSmoke;

uses
  System.SysUtils, System.JSON, Winapi.Windows,
  Domain.Model in 'src\Domain\Domain.Model.pas';

var
  Source, Loaded: TProfile;
  Root: TJSONObject;
  Category: TCategory;
  Folder, Child: TLaunchItem;
begin
  Source := TProfile.Create;
  Loaded := TProfile.Create;
  try
    Category := TCategory.Create;
    Category.Name := '测试分类';
    Source.Categories.Add(Category);
    Folder := TLaunchItem.Create;
    Folder.CategoryId := Category.Id;
    Folder.Name := '测试文件夹';
    Folder.Kind := lkFolder;
    Folder.LegacyMetadata.AddPair('vstartStream', '[FILE]1');
    Source.Items.Add(Folder);
    Child := TLaunchItem.Create;
    Child.CategoryId := Category.Id;
    Child.ParentFolderId := Folder.Id;
    Child.Name := '子项目';
    Child.Target := 'C:\Windows\notepad.exe';
    Source.CustomBackgroundPath := 'C:\Fixture\wallpaper.png';
    Source.BackgroundMode := 'tile';
    Source.OverlayColor := $00112233;
    Source.OverlayAlpha := 96;
    Source.ShowHotkeyEnabled := True;
    Source.ShowHotkeyModifiers := 6;
    Source.ShowHotkeyKey := 112;
    Child.RunMode := 'maximized';
    Child.HotkeyEnabled := True;
    Child.HotkeyModifiers := MOD_CONTROL or MOD_ALT;
    Child.HotkeyKey := Ord('K');
    Child.Notes := '热键启动测试';
    Child.PromptOnHotkey := True;
    Child.PathMode := 'relative';
    Child.BaseId := 'vstart-app';
    Source.Items.Add(Child);
    Source.PathRoots.AddOrSetValue('vstart-app', 'C:\Fixture\App');
    Root := Source.ToJson;
    try
      Loaded.FromJson(Root);
    finally
      Root.Free;
    end;
    if (Loaded.Items.Count <> 2) or
       (Loaded.Items[1].ParentFolderId <> Loaded.Items[0].Id) or
       (Loaded.CustomBackgroundPath <> 'C:\Fixture\wallpaper.png') or
       (Loaded.BackgroundMode <> 'tile') or
       (Loaded.OverlayColor <> $00112233) or
       (Loaded.OverlayAlpha <> 96) or
       (not Loaded.ShowHotkeyEnabled) or
       (Loaded.ShowHotkeyModifiers <> 6) or
       (Loaded.ShowHotkeyKey <> 112) or
       (Loaded.Items[1].RunMode <> 'maximized') or
       (Loaded.Items[1].PathMode <> 'relative') or
       (Loaded.Items[1].BaseId <> 'vstart-app') or
       (Loaded.PathRoots['vstart-app'] <> 'C:\Fixture\App') or
       (Loaded.Items[0].LegacyMetadata.GetValue<string>('vstartStream', '') <> '[FILE]1') then
      raise Exception.Create('JSON 往返未保留文件夹或旧格式元数据。');
    Loaded.Items[1].CategoryId := '{missing}';
    try
      Root := Loaded.ToJson;
      Root.Free;
      raise Exception.Create('无效分类引用未被拒绝。');
    except
      on E: Exception do
        if Pos('不存在的分类', E.Message) = 0 then raise;
    end;
    Loaded.Items[1].CategoryId := Loaded.Categories[0].Id;
    Loaded.Items[0].ParentFolderId := Loaded.Items[1].Id;
    try
      Root := Loaded.ToJson;
      Root.Free;
      raise Exception.Create('文件夹循环引用未被拒绝。');
    except
      on E: Exception do
        if Pos('父项不是文件夹', E.Message) = 0 then raise;
    end;
    Writeln('PASS');
  finally
    Loaded.Free;
    Source.Free;
  end;
end.
