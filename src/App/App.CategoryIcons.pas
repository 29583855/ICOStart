unit App.CategoryIcons;

interface

uses
  Winapi.Windows, Winapi.Messages, Winapi.ShellAPI, Winapi.ShlObj,
  System.SysUtils, System.Classes, System.Types, System.Math, System.IOUtils,
  System.Hash, System.UITypes, System.Generics.Collections, Vcl.Controls, Vcl.Forms,
  Vcl.Graphics, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.Dialogs,
  Vcl.Imaging.pngimage, Vcl.Imaging.jpeg, App.UiButtons;

type
  TCategoryIconCache = class
  private
    FPictures: TObjectDictionary<string, TPicture>;
  public
    constructor Create;
    destructor Destroy; override;
    procedure Clear;
    procedure Draw(const Canvas: TCanvas; const Bounds: TRect;
      const IconName: string; const Foreground: TColor);
  end;

function ChooseCategoryIcon(const Owner: TComponent; const CurrentIcon,
  ProfileRoot: string; out SelectedIcon: string): Boolean;
function ImportCategoryIcon(const FileName, ProfileRoot: string): string;

implementation

const
  BuiltinNames: array[0..7] of string = ('shield', 'folder', 'star', 'file',
    'settings', 'keyboard', 'calendar', 'power');
  BuiltinCaptions: array[0..7] of string = ('盾牌', '文件夹', '星标', '文件',
    '设置', '热键', '日历', '电源');
  BuiltinGlyphs: array[0..7] of TUiGlyph = (ugShield, ugFolder, ugStar, ugFile,
    ugSettings, ugKeyboard, ugCalendar, ugPower);
  MaxIconBytes = 32 * 1024 * 1024;

type
  TCategoryIconDialog = class(TForm)
  private
    FGrid: TPaintBox;
    FPreview: TPaintBox;
    FDescription: TLabel;
    FSelected: string;
    FPicture: TPicture;
    FCache: TCategoryIconCache;
    procedure PaintGrid(Sender: TObject);
    procedure PaintPreview(Sender: TObject);
    procedure SelectBuiltin(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure BrowseClick(Sender: TObject);
    procedure SystemIconClick(Sender: TObject);
    procedure HeaderMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure SelectLibraryIcon(const FileName: string);
    procedure SetFile(const FileName: string);
    procedure UpdatePreview;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

// 2026-11-14：内置名称无外部依赖；未知旧名称使用盾牌回退，保持栏目可识别。
function BuiltinGlyph(const Name: string): TUiGlyph;
begin
  Result := ugShield;
  for var I := 0 to High(BuiltinNames) do
    if SameText(Name, BuiltinNames[I]) then Exit(BuiltinGlyphs[I]);
end;

// 2026-11-14：先限制资源大小及扩展名，再由已注册解码器验证真实图像。
procedure LoadIconPicture(const Picture: TPicture; const FileName: string);
var
  Extension: string;
begin
  if not TFile.Exists(FileName) then raise Exception.Create('图标文件不存在。');
  if TFile.GetSize(FileName) > MaxIconBytes then raise Exception.Create('图标文件不能超过32MB。');
  Extension := LowerCase(ExtractFileExt(FileName));
  if (Extension <> '.ico') and (Extension <> '.png') and (Extension <> '.bmp') and
    (Extension <> '.jpg') and (Extension <> '.jpeg') then
    raise Exception.Create('请选择ICO、PNG、BMP或JPEG图像。');
  Picture.LoadFromFile(FileName);
  if not Assigned(Picture.Graphic) or Picture.Graphic.Empty or
    (Picture.Width > 8192) or (Picture.Height > 8192) then
    raise Exception.Create('图标无效或尺寸超过8192像素。');
end;

// 2026-11-14：资源按内容摘要存入配置目录，重复导入不产生多份文件。
function StoreIconBytes(const Bytes: TBytes; const Extension, ProfileRoot: string): string;
var
  Directory: string;
  Hash: THashSHA2;
begin
  Directory := TPath.Combine(ProfileRoot, 'assets\category-icons');
  Hash := THashSHA2.Create;
  Hash.Update(Bytes);
  Result := TPath.Combine(Directory, LowerCase(Hash.HashAsString) + Extension);
  TDirectory.CreateDirectory(Directory);
  if not TFile.Exists(Result) then TFile.WriteAllBytes(Result, Bytes);
end;

// 2026-11-14：确认图片有效后才复制，源图移动或删除不会影响已选择的栏目图标。
function ImportCategoryIcon(const FileName, ProfileRoot: string): string;
var
  Picture: TPicture;
begin
  Picture := TPicture.Create;
  try
    LoadIconPicture(Picture, FileName);
    Result := StoreIconBytes(TFile.ReadAllBytes(FileName),
      LowerCase(ExtractFileExt(FileName)), ProfileRoot);
  finally
    Picture.Free;
  end;
end;

// 2026-11-14：按引用缓存外部图像，避免鼠标移动重绘时重复读磁盘。
constructor TCategoryIconCache.Create;
begin
  inherited;
  FPictures := TObjectDictionary<string, TPicture>.Create([doOwnsValues]);
end;

// 2026-11-14：释放缓存中全部图像及底层图标句柄。
destructor TCategoryIconCache.Destroy;
begin
  FPictures.Free;
  inherited;
end;

// 2026-11-14：更换图标、撤销和备份恢复后失效旧资源缓存。
procedure TCategoryIconCache.Clear;
begin
  FPictures.Clear;
end;

// 2026-11-14：等比绘制透明图像或抗锯齿内置图标；缺失/损坏资源安全回退。
procedure TCategoryIconCache.Draw(const Canvas: TCanvas; const Bounds: TRect;
  const IconName: string; const Foreground: TColor);
var
  Picture: TPicture;
  DrawBounds: TRect;
  WidthValue, HeightValue: Integer;
  Ratio: Double;
begin
  if (ExtractFileExt(IconName) = '') and (Pos('\', IconName) = 0) and
    (Pos('/', IconName) = 0) then
  begin
    DrawUiGlyph(Canvas, Bounds, BuiltinGlyph(IconName), Foreground);
    Exit;
  end;
  if not FPictures.TryGetValue(IconName, Picture) then
  begin
    Picture := TPicture.Create;
    try
      LoadIconPicture(Picture, IconName);
    except
      Picture.Assign(nil);
    end;
    FPictures.Add(IconName, Picture);
  end;
  if not Assigned(Picture.Graphic) or Picture.Graphic.Empty then
  begin
    DrawUiGlyph(Canvas, Bounds, ugShield, Foreground);
    Exit;
  end;
  Ratio := Min(Bounds.Width / Picture.Width, Bounds.Height / Picture.Height);
  WidthValue := Max(1, Round(Picture.Width * Ratio));
  HeightValue := Max(1, Round(Picture.Height * Ratio));
  DrawBounds := Rect(Bounds.Left + (Bounds.Width - WidthValue) div 2,
    Bounds.Top + (Bounds.Height - HeightValue) div 2, 0, 0);
  DrawBounds.Right := DrawBounds.Left + WidthValue;
  DrawBounds.Bottom := DrawBounds.Top + HeightValue;
  if Picture.Graphic is TIcon then
    DrawIconEx(Canvas.Handle, DrawBounds.Left, DrawBounds.Top, Picture.Icon.Handle,
      DrawBounds.Width, DrawBounds.Height, 0, 0, DI_NORMAL)
  else
    Canvas.StretchDraw(DrawBounds, Picture.Graphic);
end;

// 2026-11-14：构建可拖动自绘标题及图标网格，保留原生确认/取消和键盘导航。
constructor TCategoryIconDialog.Create(AOwner: TComponent);
var
  Header: TPanel;
  Button: TUiButton;
  I: Integer;
const
  Captions: array[0..3] of string = ('选择图像...', '系统图标...', '确定', '取消');
begin
  inherited CreateNew(AOwner);
  Caption := '选择栏目图标';
  BorderStyle := bsNone;
  Position := poOwnerFormCenter;
  ClientWidth := 420;
  ClientHeight := 330;
  Color := RGB(34, 44, 57);
  Font.Name := 'Microsoft YaHei UI';
  Font.Size := 9;
  Font.Color := clWhite;
  FPicture := TPicture.Create;
  FCache := TCategoryIconCache.Create;
  Header := TPanel.Create(Self);
  Header.Parent := Self;
  Header.SetBounds(0, 0, 420, 36);
  Header.Caption := '选择栏目图标';
  Header.Color := RGB(42, 58, 74);
  Header.ParentBackground := False;
  Header.BevelOuter := bvNone;
  Header.OnMouseDown := HeaderMouseDown;
  Button := TUiButton.Create(Self);
  Button.Parent := Header;
  Button.SetBounds(386, 4, 28, 28);
  Button.Caption := '关闭';
  Button.Glyph := ugClose;
  Button.IconOnly := True;
  Button.ModalResult := mrCancel;
  Button.Hint := '关闭并放弃本次选择';
  Button.ShowHint := True;
  FGrid := TPaintBox.Create(Self);
  FGrid.Parent := Self;
  FGrid.SetBounds(14, 46, 392, 126);
  FGrid.OnPaint := PaintGrid;
  FGrid.OnMouseDown := SelectBuiltin;
  FGrid.Cursor := crHandPoint;
  FGrid.Hint := '点击选择内置图标；选中后点击确定应用';
  FGrid.ShowHint := True;
  FPreview := TPaintBox.Create(Self);
  FPreview.Parent := Self;
  FPreview.SetBounds(24, 198, 54, 54);
  FPreview.OnPaint := PaintPreview;
  FDescription := TLabel.Create(Self);
  FDescription.Parent := Self;
  FDescription.SetBounds(94, 198, 306, 58);
  FDescription.AutoSize := False;
  FDescription.WordWrap := True;
  for I := 0 to High(Captions) do
  begin
    Button := TUiButton.Create(Self);
    Button.Parent := Self;
    Button.Caption := Captions[I];
    Button.SetBounds(14 + I * 100, 286, 92, 30);
    case I of
      0: Button.OnClick := BrowseClick;
      1: Button.OnClick := SystemIconClick;
      2:
        begin
          Button.ModalResult := mrOk;
          Button.Default := True;
        end;
      3:
        begin
          Button.ModalResult := mrCancel;
          Button.Cancel := True;
        end;
    end;
  end;
end;

// 2026-11-14：对话框退出释放预览和缓存，取消时不复制任何资源。
destructor TCategoryIconDialog.Destroy;
begin
  FCache.Free;
  FPicture.Free;
  inherited;
end;

// 2026-11-14：标题左键拖动使用标准移动消息，关闭按钮保留独立命中区。
procedure TCategoryIconDialog.HeaderMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if Button <> mbLeft then Exit;
  ReleaseCapture;
  Perform(WM_NCLBUTTONDOWN, HTCAPTION, 0);
end;

// 2026-11-14：绘制八个内置选项与明显的选中边框，按当前DPI计算网格。
procedure TCategoryIconDialog.PaintGrid(Sender: TObject);
var
  Cell, IconBounds, TextBounds: TRect;
  WidthValue, HeightValue, I: Integer;
begin
  WidthValue := FGrid.Width div 4;
  HeightValue := FGrid.Height div 2;
  for I := 0 to High(BuiltinNames) do
  begin
    Cell := Rect((I mod 4) * WidthValue + 2, (I div 4) * HeightValue + 2,
      (I mod 4 + 1) * WidthValue - 2, (I div 4 + 1) * HeightValue - 2);
    FGrid.Canvas.Brush.Color := Color;
    FGrid.Canvas.Pen.Color := Color;
    if FSelected = BuiltinNames[I] then
    begin
      FGrid.Canvas.Brush.Color := RGB(40, 99, 125);
      FGrid.Canvas.Pen.Color := RGB(96, 204, 225);
    end;
    FGrid.Canvas.RoundRect(Cell, 8, 8);
    IconBounds := Rect(Cell.Left + (Cell.Width - MulDiv(26, CurrentPPI, 96)) div 2,
      Cell.Top + MulDiv(4, CurrentPPI, 96), 0, 0);
    IconBounds.Right := IconBounds.Left + MulDiv(26, CurrentPPI, 96);
    IconBounds.Bottom := IconBounds.Top + MulDiv(26, CurrentPPI, 96);
    DrawUiGlyph(FGrid.Canvas, IconBounds, BuiltinGlyphs[I], clWhite);
    TextBounds := Cell;
    TextBounds.Top := IconBounds.Bottom + 2;
    FGrid.Canvas.Font.Assign(Font);
    FGrid.Canvas.Brush.Style := bsClear;
    DrawText(FGrid.Canvas.Handle, PChar(BuiltinCaptions[I]), -1, TextBounds,
      DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_NOPREFIX);
    FGrid.Canvas.Brush.Style := bsSolid;
  end;
end;

// 2026-11-14：图像和系统资源提取后的图标预览使用同一真实图像。
procedure TCategoryIconDialog.PaintPreview(Sender: TObject);
begin
  if Assigned(FPicture.Graphic) and not FPicture.Graphic.Empty then
  begin
    if FPicture.Graphic is TIcon then
      DrawIconEx(FPreview.Canvas.Handle, 0, 0, FPicture.Icon.Handle,
        FPreview.Width, FPreview.Height, 0, 0, DI_NORMAL)
    else
      FPreview.Canvas.StretchDraw(FPreview.ClientRect, FPicture.Graphic);
  end
  else
    FCache.Draw(FPreview.Canvas, FPreview.ClientRect, FSelected, clWhite);
end;

// 2026-11-14：内置选择只更新临时状态，确定之前不修改栏目或资源目录。
procedure TCategoryIconDialog.SelectBuiltin(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  Index: Integer;
begin
  if (Button <> mbLeft) or (X < 0) or (Y < 0) then Exit;
  Index := (Y div Max(1, FGrid.Height div 2)) * 4 + X div Max(1, FGrid.Width div 4);
  if (Index < 0) or (Index > High(BuiltinNames)) then Exit;
  FSelected := BuiltinNames[Index];
  FPicture.Assign(nil);
  UpdatePreview;
end;

// 2026-11-14：载入失败保留旧选择和预览，允许用户重新选择。
procedure TCategoryIconDialog.SetFile(const FileName: string);
var
  Draft: TPicture;
begin
  Draft := TPicture.Create;
  try
    LoadIconPicture(Draft, FileName);
    FPicture.Assign(Draft);
    FSelected := FileName;
    UpdatePreview;
  finally
    Draft.Free;
  end;
end;

// 2026-11-14：支持图片以及EXE/DLL/ICL中的图标，资源库从不被执行。
procedure TCategoryIconDialog.BrowseClick(Sender: TObject);
var
  Dialog: TOpenDialog;
  Extension: string;
begin
  Dialog := TOpenDialog.Create(Self);
  try
    Dialog.Filter := '图标和图像|*.ico;*.png;*.bmp;*.jpg;*.jpeg;*.exe;*.dll;*.icl';
    Dialog.Options := [ofFileMustExist, ofPathMustExist, ofEnableSizing];
    if not Dialog.Execute then Exit;
    try
      Extension := LowerCase(ExtractFileExt(Dialog.FileName));
      if (Extension = '.exe') or (Extension = '.dll') or (Extension = '.icl') then
        SelectLibraryIcon(Dialog.FileName)
      else SetFile(Dialog.FileName);
    except
      on E: Exception do MessageDlg('无法使用图标：' + E.Message, mtWarning, [mbOK], 0);
    end;
  finally
    Dialog.Free;
  end;
end;

// 2026-11-14：使用系统图标选择器读取指定索引，并将选中句柄转成独立ICO。
procedure TCategoryIconDialog.SelectLibraryIcon(const FileName: string);
var
  Path: array[0..32767] of Char;
  Index: Integer;
  LargeIcon, SmallIcon: HICON;
  Icon: TIcon;
begin
  FillChar(Path, SizeOf(Path), 0);
  StrPLCopy(Path, FileName, High(Path));
  Index := 0;
  if PickIconDlg(Handle, Path, Length(Path), Index) = 0 then Exit;
  LargeIcon := 0;
  SmallIcon := 0;
  Icon := TIcon.Create;
  try
    if ExtractIconEx(Path, Index, LargeIcon, SmallIcon, 1) = 0 then
      raise Exception.Create('没有取得所选图标。');
    if LargeIcon <> 0 then
    begin
      Icon.Handle := LargeIcon;
      LargeIcon := 0;
    end
    else
    begin
      Icon.Handle := SmallIcon;
      SmallIcon := 0;
    end;
    if Icon.Empty then raise Exception.Create('所选图标为空。');
    FPicture.Assign(Icon);
    FSelected := '@system-icon';
    UpdatePreview;
  finally
    Icon.Free;
    if LargeIcon <> 0 then DestroyIcon(LargeIcon);
    if SmallIcon <> 0 then DestroyIcon(SmallIcon);
  end;
end;

// 2026-11-14：系统图标默认使用Windows自带shell32资源库，不依赖网络。
procedure TCategoryIconDialog.SystemIconClick(Sender: TObject);
begin
  try
    SelectLibraryIcon(TPath.Combine(GetEnvironmentVariable('SystemRoot'), 'System32\shell32.dll'));
  except
    on E: Exception do MessageDlg(E.Message, mtWarning, [mbOK], 0);
  end;
end;

// 2026-11-14：显示当前来源，内置选项用中文名称，文件路径保持原始Unicode。
procedure TCategoryIconDialog.UpdatePreview;
begin
  FDescription.Caption := '当前图标：' + FSelected;
  for var I := 0 to High(BuiltinNames) do
    if FSelected = BuiltinNames[I] then
      FDescription.Caption := '当前图标：' + BuiltinCaptions[I];
  if FSelected = '@system-icon' then FDescription.Caption := '当前图标：系统资源图标';
  FGrid.Invalidate;
  FPreview.Invalidate;
end;

// 2026-11-14：确认后才把外部资源复制到配置目录并按内容去重；取消不改变记录。
function ChooseCategoryIcon(const Owner: TComponent; const CurrentIcon,
  ProfileRoot: string; out SelectedIcon: string): Boolean;
var
  Dialog: TCategoryIconDialog;
  Bytes: TBytes;
  Stream: TMemoryStream;
begin
  Result := False;
  SelectedIcon := CurrentIcon;
  Dialog := TCategoryIconDialog.Create(Owner);
  try
    Dialog.FSelected := CurrentIcon;
    Dialog.UpdatePreview;
    if Dialog.ShowModal <> mrOk then Exit;
    if Dialog.FSelected = CurrentIcon then Exit;
    if (Dialog.FSelected <> '@system-icon') and not Assigned(Dialog.FPicture.Graphic) then
      SelectedIcon := Dialog.FSelected
    else
    begin
      if Dialog.FSelected = '@system-icon' then
      begin
        Stream := TMemoryStream.Create;
        try
          Dialog.FPicture.Icon.SaveToStream(Stream);
          SetLength(Bytes, Stream.Size);
          Stream.Position := 0;
          Stream.ReadBuffer(Bytes, Length(Bytes));
        finally
          Stream.Free;
        end;
        SelectedIcon := StoreIconBytes(Bytes, '.ico', ProfileRoot);
      end
      else
        SelectedIcon := ImportCategoryIcon(Dialog.FSelected, ProfileRoot);
    end;
    Result := SelectedIcon <> CurrentIcon;
  finally
    Dialog.Free;
  end;
end;

end.
