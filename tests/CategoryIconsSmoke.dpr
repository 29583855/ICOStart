program CategoryIconsSmoke;

{$APPTYPE CONSOLE}

uses
  Winapi.Windows, Winapi.ShellAPI, System.SysUtils, System.IOUtils,
  System.Types, System.Hash, Vcl.Graphics, App.CategoryIcons;

// 2026-11-14：用实际位图和系统ICO校验资源复制及绘制边界，无需操作用户界面。
procedure Check(const Condition: Boolean; const MessageText: string);
begin
  if not Condition then raise Exception.Create(MessageText);
end;

// 2026-11-14：检验图标不会越出18像素命中区域，尤其覆盖VCL图标原生尺寸差异。
procedure CheckBounds(const Cache: TCategoryIconCache; const IconName: string);
var
  Bitmap: TBitmap;
  Changed: Boolean;
  X, Y: Integer;
const
  Background = $00A020B0;
begin
  Bitmap := TBitmap.Create;
  try
    Bitmap.SetSize(50, 50);
    Bitmap.Canvas.Brush.Color := Background;
    Bitmap.Canvas.FillRect(Rect(0, 0, 50, 50));
    Cache.Draw(Bitmap.Canvas, Rect(12, 12, 30, 30), IconName, clWhite);
    Changed := False;
    for Y := 0 to 49 do
      for X := 0 to 49 do
      begin
        if (X < 12) or (X >= 30) or (Y < 12) or (Y >= 30) then
          Check(ColorToRGB(Bitmap.Canvas.Pixels[X, Y]) = Background,
            'Icon painting escaped tab bounds: ' + IconName)
        else if ColorToRGB(Bitmap.Canvas.Pixels[X, Y]) <> Background then
          Changed := True;
      end;
    Check(Changed, 'Icon did not paint: ' + IconName);
  finally
    Bitmap.Free;
  end;
end;

var
  Root, Source, Imported, Duplicate, BadFile, IconFile: string;
  Picture: TBitmap;
  Icon: TIcon;
  Cache: TCategoryIconCache;
  LargeIcon, SmallIcon: HICON;
  Rejected: Boolean;
begin
  try
    Root := TPath.Combine(TPath.GetTempPath, 'icostart-icon-' + TGUID.NewGuid.ToString);
    TDirectory.CreateDirectory(Root);
    Source := TPath.Combine(Root, '中文图标.bmp');
    Picture := TBitmap.Create;
    try
      Picture.SetSize(20, 35);
      Picture.Canvas.Brush.Color := clLime;
      Picture.Canvas.FillRect(Rect(0, 0, 20, 35));
      Picture.SaveToFile(Source);
    finally Picture.Free; end;
    Imported := ImportCategoryIcon(Source, TPath.Combine(Root, 'profile'));
    Duplicate := ImportCategoryIcon(Source, TPath.Combine(Root, 'profile'));
    Check(Imported = Duplicate, 'Content deduplication');
    Check(THashSHA2.GetHashStringFromFile(Source) =
      THashSHA2.GetHashStringFromFile(Imported), 'Imported bytes differ');
    TFile.Move(Source, Source + '.moved');
    Check(TFile.Exists(Imported), 'Managed icon depends on source file');
    BadFile := TPath.Combine(Root, 'broken.png');
    TFile.WriteAllText(BadFile, 'not a real image');
    Rejected := False;
    try ImportCategoryIcon(BadFile, TPath.Combine(Root, 'invalid-profile'));
    except on E: Exception do Rejected := True; end;
    Check(Rejected and not TDirectory.Exists(TPath.Combine(Root, 'invalid-profile')),
      'Invalid image should not create resources');
    Cache := TCategoryIconCache.Create;
    Icon := TIcon.Create;
    LargeIcon := 0;
    SmallIcon := 0;
    try
      for var Name in ['shield', 'folder', 'star', 'file', 'settings',
        'keyboard', 'calendar', 'power'] do CheckBounds(Cache, Name);
      CheckBounds(Cache, Imported);
      CheckBounds(Cache, BadFile);
      CheckBounds(Cache, TPath.Combine(Root, 'missing.ico'));
      Check(ExtractIconEx(PChar(TPath.Combine(GetEnvironmentVariable('SystemRoot'),
        'System32\shell32.dll')), 3, LargeIcon, SmallIcon, 1) > 0, 'System icon extraction');
      Icon.Handle := LargeIcon;
      LargeIcon := 0;
      IconFile := TPath.Combine(Root, 'system.ico');
      Icon.SaveToFile(IconFile);
      CheckBounds(Cache, IconFile);
      Cache.Clear;
      CheckBounds(Cache, IconFile);
    finally
      if LargeIcon <> 0 then DestroyIcon(LargeIcon);
      if SmallIcon <> 0 then DestroyIcon(SmallIcon);
      Icon.Free;
      Cache.Free;
    end;
    Writeln('PASS CategoryIconsSmoke: import, deduplication, validation and exact drawing bounds');
  except
    on E: Exception do
    begin
      Writeln(E.Message);
      Halt(1);
    end;
  end;
end.
