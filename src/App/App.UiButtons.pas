unit App.UiButtons;

interface

uses
  Winapi.Windows, Winapi.Messages, Winapi.GDIPAPI, Winapi.GDIPOBJ,
  System.Classes, System.Types, System.Math, Vcl.Controls, Vcl.StdCtrls,
  Vcl.Graphics, Vcl.Forms;

type
  TUiGlyph = (ugNone, ugClose, ugText, ugFile, ugFolder, ugSettings,
    ugPlus, ugKeyboard, ugCalendar, ugPower, ugSearch, ugPalette,
    ugCheck, ugPrevious, ugNext, ugShield, ugStar);

  TUiButton = class(TButton)
  private
    FHovered: Boolean;
    FGlyph: TUiGlyph;
    FIconOnly: Boolean;
    procedure SetGlyph(const Value: TUiGlyph);
    procedure SetIconOnly(const Value: Boolean);
    procedure CNDrawItem(var Message: TWMDrawItem); message CN_DRAWITEM;
    procedure CMMouseEnter(var Message: TMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    procedure CMEnabledChanged(var Message: TMessage); message CM_ENABLEDCHANGED;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure SetButtonStyle(ADefault: Boolean); override;
  public
    constructor Create(AOwner: TComponent); override;
    property Glyph: TUiGlyph read FGlyph write SetGlyph;
    property IconOnly: Boolean read FIconOnly write SetIconOnly;
  end;

procedure DrawUiGlyph(const Canvas: TCanvas; const Bounds: TRect;
  const Glyph: TUiGlyph; const Color: TColor);
procedure DrawUiCommand(const Canvas: TCanvas; const Bounds: TRect;
  const Glyph: TUiGlyph; const Hovered: Boolean;
  const Background, Foreground: TColor);

implementation

type
  TControlAccess = class(TControl);

// 2026-11-14：把 VCL 颜色转换为 GDI+ 不透明颜色，兼容系统色。
function GdiColor(const Value: TColor): ARGB;
var
  Color: COLORREF;
begin
  Color := ColorToRGB(Value);
  Result := MakeColor(255, GetRValue(Color), GetGValue(Color), GetBValue(Color));
end;

// 2026-11-14：混合背景与强调色，使同一套按钮适应浅色、深色和皮肤背景。
function BlendColor(const Base, Accent: TColor; const Amount: Integer): TColor;
var
  B, A: COLORREF;
begin
  B := ColorToRGB(Base);
  A := ColorToRGB(Accent);
  Result := RGB((GetRValue(B) * (255 - Amount) + GetRValue(A) * Amount) div 255,
    (GetGValue(B) * (255 - Amount) + GetGValue(A) * Amount) div 255,
    (GetBValue(B) * (255 - Amount) + GetBValue(A) * Amount) div 255);
end;

// 2026-11-14：生成抗锯齿圆角路径，半像素对齐避免边线忽粗忽细。
function RoundedPath(const Bounds: TGPRectF; const Radius: Single): TGPGraphicsPath;
var
  Diameter: Single;
begin
  Result := TGPGraphicsPath.Create;
  Diameter := Min(Radius * 2, Min(Bounds.Width, Bounds.Height));
  Result.AddArc(Bounds.X, Bounds.Y, Diameter, Diameter, 180, 90);
  Result.AddArc(Bounds.X + Bounds.Width - Diameter, Bounds.Y,
    Diameter, Diameter, 270, 90);
  Result.AddArc(Bounds.X + Bounds.Width - Diameter,
    Bounds.Y + Bounds.Height - Diameter, Diameter, Diameter, 0, 90);
  Result.AddArc(Bounds.X, Bounds.Y + Bounds.Height - Diameter,
    Diameter, Diameter, 90, 90);
  Result.CloseFigure;
end;

// 2026-11-14：绘制统一圆角底色与细边框，释放全部 GDI+ 临时对象。
procedure DrawRounded(const Canvas: TCanvas; const Bounds: TRect;
  const Fill, Border: TColor; const Radius: Single);
var
  Graphics: TGPGraphics;
  Path: TGPGraphicsPath;
  Brush: TGPSolidBrush;
  Pen: TGPPen;
begin
  Graphics := TGPGraphics.Create(Canvas.Handle);
  Path := RoundedPath(MakeRect(Bounds.Left + 0.5, Bounds.Top + 0.5,
    Bounds.Width - 1.0, Bounds.Height - 1.0), Radius);
  Brush := TGPSolidBrush.Create(GdiColor(Fill));
  Pen := TGPPen.Create(GdiColor(Border), 1.0);
  try
    Graphics.SetSmoothingMode(SmoothingModeAntiAlias);
    Graphics.FillPath(Brush, Path);
    Graphics.DrawPath(Pen, Path);
  finally
    Pen.Free;
    Brush.Free;
    Path.Free;
    Graphics.Free;
  end;
end;

// 2026-11-14：按 Lucide/Feather 的 24px 网格转绘线性图标；许可见 resources/Icons/Lucide。
procedure DrawUiGlyph(const Canvas: TCanvas; const Bounds: TRect;
  const Glyph: TUiGlyph; const Color: TColor);
var
  Graphics: TGPGraphics;
  Pen: TGPPen;
  Path: TGPGraphicsPath;
  Scale, OffsetX, OffsetY: Single;
  I: Integer;

  // 2026-11-14：添加独立线段，保留圆形端点，防止不相邻线段自动连接。
  procedure Line(const X1, Y1, X2, Y2: Single);
  begin
    Path.StartFigure;
    Path.AddLine(X1, Y1, X2, Y2);
  end;

  // 2026-11-14：把开放点数组传给 GDI+，统一文件与文件夹的轮廓绘制。
  procedure Polyline(const Points: array of TGPPointF);
  begin
    if Length(Points) = 0 then Exit;
    Path.StartFigure;
    Path.AddLines(PGPPointF(@Points[0]), Length(Points));
  end;

begin
  if (Glyph = ugNone) or (Bounds.Width <= 0) or (Bounds.Height <= 0) then
    Exit;
  Graphics := TGPGraphics.Create(Canvas.Handle);
  Pen := TGPPen.Create(GdiColor(Color), 1.7);
  Path := TGPGraphicsPath.Create;
  try
    Scale := Min(Bounds.Width, Bounds.Height) / 24;
    OffsetX := Bounds.Left + (Bounds.Width - 24 * Scale) / 2;
    OffsetY := Bounds.Top + (Bounds.Height - 24 * Scale) / 2;
    Graphics.SetSmoothingMode(SmoothingModeAntiAlias);
    Graphics.TranslateTransform(OffsetX, OffsetY);
    Graphics.ScaleTransform(Scale, Scale);
    Pen.SetLineCap(LineCapRound, LineCapRound, DashCapRound);
    Pen.SetLineJoin(LineJoinRound);
    case Glyph of
      ugClose:
        begin
          Line(6, 6, 18, 18);
          Line(18, 6, 6, 18);
        end;
      ugText:
        begin
          Line(12, 4, 12, 20);
          Line(9, 20, 15, 20);
          Path.StartFigure;
          Path.AddLine(4, 7, 4, 4);
          Path.AddLine(4, 4, 20, 4);
          Path.AddLine(20, 4, 20, 7);
        end;
      ugFile:
        begin
          Polyline([MakePoint(14.0, 2.0), MakePoint(6.0, 2.0),
            MakePoint(4.0, 4.0), MakePoint(4.0, 20.0), MakePoint(6.0, 22.0),
            MakePoint(18.0, 22.0), MakePoint(20.0, 20.0), MakePoint(20.0, 8.0),
            MakePoint(14.0, 2.0)]);
          Line(14, 2, 14, 8);
          Line(14, 8, 20, 8);
        end;
      ugFolder:
        begin
          Polyline([MakePoint(3.0, 20.0), MakePoint(21.0, 20.0),
            MakePoint(22.0, 18.0), MakePoint(22.0, 8.0), MakePoint(20.0, 6.0),
            MakePoint(12.0, 6.0), MakePoint(10.0, 4.0), MakePoint(4.0, 4.0),
            MakePoint(2.0, 6.0), MakePoint(2.0, 18.0), MakePoint(3.0, 20.0)]);
        end;
      ugSettings:
        begin
          Line(3, 5, 10, 5); Line(14, 5, 21, 5); Line(14, 3, 14, 7);
          Line(3, 12, 8, 12); Line(12, 12, 21, 12); Line(8, 10, 8, 14);
          Line(3, 19, 12, 19); Line(16, 19, 21, 19); Line(16, 17, 16, 21);
        end;
      ugPlus:
        begin
          Line(5, 12, 19, 12);
          Line(12, 5, 12, 19);
        end;
      ugKeyboard:
        begin
          Path.AddRectangle(MakeRect(2.0, 5.0, 20.0, 14.0));
          for I := 0 to 3 do
          begin
            Line(6 + I * 4, 9, 6.1 + I * 4, 9);
            Line(6 + I * 4, 12, 6.1 + I * 4, 12);
          end;
          Line(8, 16, 16, 16);
        end;
      ugCalendar:
        begin
          Path.AddRectangle(MakeRect(3.0, 5.0, 18.0, 16.0));
          Line(8, 3, 8, 7); Line(16, 3, 16, 7); Line(3, 10, 21, 10);
          Line(8, 14, 8.1, 14); Line(12, 14, 12.1, 14);
          Line(16, 14, 16.1, 14); Line(8, 18, 8.1, 18);
        end;
      ugPower:
        begin
          Path.AddArc(3, 3, 18, 18, -50, 280);
          Line(12, 2, 12, 12);
        end;
      ugSearch:
        begin
          Path.AddEllipse(3, 3, 13, 13);
          Line(14, 14, 21, 21);
        end;
      ugPalette:
        begin
          Path.AddEllipse(3, 3, 18, 18);
          Line(7, 10, 7.1, 10); Line(10, 7, 10.1, 7);
          Line(15, 7, 15.1, 7); Line(18, 11, 18.1, 11);
          Path.StartFigure; Path.AddEllipse(10, 14, 5, 5);
        end;
      ugCheck:
        begin
          Line(5, 12, 10, 17);
          Line(10, 17, 20, 7);
        end;
      ugPrevious:
        begin
          Line(15, 5, 8, 12); Line(8, 12, 15, 19);
        end;
      ugNext:
        begin
          Line(9, 5, 16, 12); Line(16, 12, 9, 19);
        end;
      // 2026-11-14：栏目内置盾牌和星标沿用统一抗锯齿描边。
      ugShield:
        begin
          Polyline([MakePoint(12.0, 2.0), MakePoint(21.0, 6.0),
            MakePoint(20.0, 14.0), MakePoint(17.0, 19.0),
            MakePoint(12.0, 22.0), MakePoint(7.0, 19.0),
            MakePoint(4.0, 14.0), MakePoint(3.0, 6.0), MakePoint(12.0, 2.0)]);
        end;
      ugStar:
        begin
          Polyline([MakePoint(12.0, 2.0), MakePoint(15.0, 8.0),
            MakePoint(22.0, 9.0), MakePoint(17.0, 14.0),
            MakePoint(18.0, 21.0), MakePoint(12.0, 18.0),
            MakePoint(6.0, 21.0), MakePoint(7.0, 14.0),
            MakePoint(2.0, 9.0), MakePoint(9.0, 8.0), MakePoint(12.0, 2.0)]);
        end;
    end;
    Graphics.DrawPath(Pen, Path);
  finally
    Path.Free;
    Pen.Free;
    Graphics.Free;
  end;
end;

// 2026-11-14：主面板命令按钮复用同一套图标及随皮肤变化的轻量悬停背景。
procedure DrawUiCommand(const Canvas: TCanvas; const Bounds: TRect;
  const Glyph: TUiGlyph; const Hovered: Boolean;
  const Background, Foreground: TColor);
var
  IconBounds: TRect;
  IconSize: Integer;
  Fill, Border: TColor;
begin
  if Hovered then
  begin
    Fill := BlendColor(Background, Foreground, 30);
    Border := BlendColor(Background, Foreground, 64);
    if Glyph = ugClose then
    begin
      Fill := RGB(160, 58, 67);
      Border := RGB(212, 94, 104);
    end;
    DrawRounded(Canvas, Bounds, Fill, Border, Bounds.Height / 4);
  end;
  IconSize := Round(Min(Bounds.Width, Bounds.Height) * 0.67);
  IconBounds := Rect((Bounds.Left + Bounds.Right - IconSize) div 2,
    (Bounds.Top + Bounds.Bottom - IconSize) div 2, 0, 0);
  IconBounds.Right := IconBounds.Left + IconSize;
  IconBounds.Bottom := IconBounds.Top + IconSize;
  DrawUiGlyph(Canvas, IconBounds, Glyph, Foreground);
end;

// 2026-11-14：继承原生按钮的 ModalResult、Tab、Enter、Esc 与辅助功能语义。
constructor TUiButton.Create(AOwner: TComponent);
begin
  inherited;
  StyleElements := [];
  DoubleBuffered := True;
  ParentFont := False;
  Font.Name := 'Microsoft YaHei UI';
  Font.Size := 9;
  Cursor := crHandPoint;
end;

// 2026-11-14：仅替换按钮绘制方式，继续使用 Windows 按钮输入及焦点处理。
procedure TUiButton.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.Style := (Params.Style and not $000F) or BS_OWNERDRAW;
end;

// 2026-11-14：默认按钮切换焦点时保持 owner draw，防止恢复成系统白色按钮。
procedure TUiButton.SetButtonStyle(ADefault: Boolean);
begin
  inherited;
  if HandleAllocated then
    SendMessage(Handle, BM_SETSTYLE, BS_OWNERDRAW, 1);
end;

// 2026-11-14：切换图标后立即刷新，支持运行期间更新按钮用途。
procedure TUiButton.SetGlyph(const Value: TUiGlyph);
begin
  if FGlyph = Value then Exit;
  FGlyph := Value;
  Invalidate;
end;

// 2026-11-14：图标按钮仍保留中文 Caption 供屏幕阅读和工具提示使用。
procedure TUiButton.SetIconOnly(const Value: Boolean);
begin
  if FIconOnly = Value then Exit;
  FIconOnly := Value;
  Invalidate;
end;

// 2026-11-14：进入按钮显示悬停态，事件继续传给 VCL。
procedure TUiButton.CMMouseEnter(var Message: TMessage);
begin
  inherited;
  FHovered := True;
  Invalidate;
end;

// 2026-11-14：移出按钮恢复正常态，避免浮层关闭后残留高亮。
procedure TUiButton.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  FHovered := False;
  Invalidate;
end;

// 2026-11-14：禁用状态立即刷新，防止不可用按钮仍显示可操作颜色。
procedure TUiButton.CMEnabledChanged(var Message: TMessage);
begin
  inherited;
  Invalidate;
end;

// 2026-11-14：双缓冲绘制圆角、主次操作、悬停、按下、禁用及焦点描边。
procedure TUiButton.CNDrawItem(var Message: TWMDrawItem);
var
  Canvas: TCanvas;
  Buffer: TBitmap;
  Bounds, TextBounds, IconBounds: TRect;
  Base, Fill, Border, TextColor, Accent: TColor;
  Dark, Pressed, IsDisabled, Primary: Boolean;
  Dpi, IconSize, Offset, Inset: Integer;
begin
  if Message.DrawItemStruct = nil then Exit;
  Buffer := TBitmap.Create;
  Canvas := TCanvas.Create;
  try
    Buffer.SetSize(Width, Height);
    Canvas.Handle := Message.DrawItemStruct.hDC;
    Base := clBtnFace;
    if Assigned(Parent) then Base := TControlAccess(Parent).Color;
    Base := ColorToRGB(Base);
    Dark := (GetRValue(Base) * 299 + GetGValue(Base) * 587 +
      GetBValue(Base) * 114) < 128000;
    Pressed := (Message.DrawItemStruct.itemState and ODS_SELECTED) <> 0;
    IsDisabled := not Enabled;
    Primary := Default or (ModalResult = mrOk) or (ModalResult = mrRetry);
    Accent := RGB(70, 183, 205);
    if Dark then
    begin
      Fill := BlendColor(Base, clWhite, 15);
      Border := BlendColor(Base, clWhite, 50);
      TextColor := RGB(231, 237, 244);
    end
    else
    begin
      Fill := BlendColor(Base, clWhite, 140);
      Border := BlendColor(Base, clBlack, 42);
      TextColor := RGB(39, 52, 64);
    end;
    if Primary then
    begin
      Fill := RGB(34, 123, 147);
      Border := RGB(70, 166, 187);
      TextColor := clWhite;
    end;
    if FIconOnly then
    begin
      Fill := Base;
      Border := Base;
    end;
    if FHovered and not IsDisabled then
    begin
      Fill := BlendColor(Fill, Accent, 50);
      Border := BlendColor(Border, Accent, 150);
      if FGlyph = ugClose then
      begin
        Fill := RGB(164, 55, 68);
        Border := RGB(216, 99, 111);
        TextColor := clWhite;
      end;
    end;
    if Pressed and not IsDisabled then
      Fill := BlendColor(Fill, clBlack, 38);
    if IsDisabled then
    begin
      Fill := BlendColor(Base, Fill, 85);
      Border := BlendColor(Base, Border, 90);
      TextColor := BlendColor(Base, TextColor, 85);
    end;
    Buffer.Canvas.Brush.Color := Base;
    Buffer.Canvas.FillRect(Rect(0, 0, Width, Height));
    Dpi := CurrentPPI;
    Inset := Max(1, MulDiv(1, Dpi, 96));
    Bounds := Rect(Inset, Inset, Width - Inset, Height - Inset);
    DrawRounded(Buffer.Canvas, Bounds, Fill, Border, MulDiv(5, Dpi, 96));
    if Focused and not IsDisabled then
      DrawRounded(Buffer.Canvas, Bounds, Fill, Accent, MulDiv(5, Dpi, 96));
    Offset := Ord(Pressed) * Max(1, MulDiv(1, Dpi, 96));
    if FIconOnly then
    begin
      IconSize := Min(MulDiv(18, Dpi, 96), Min(Width, Height) - 8);
      IconBounds := Rect((Width - IconSize) div 2 + Offset,
        (Height - IconSize) div 2 + Offset, 0, 0);
      IconBounds.Right := IconBounds.Left + IconSize;
      IconBounds.Bottom := IconBounds.Top + IconSize;
      DrawUiGlyph(Buffer.Canvas, IconBounds, FGlyph, TextColor);
    end
    else
    begin
      TextBounds := Bounds;
      OffsetRect(TextBounds, Offset, Offset);
      InflateRect(TextBounds, -3, -1);
      Buffer.Canvas.Font.Assign(Font);
      Buffer.Canvas.Font.Color := TextColor;
      Buffer.Canvas.Brush.Style := bsClear;
      DrawText(Buffer.Canvas.Handle, PChar(Caption), -1, TextBounds,
        DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_END_ELLIPSIS);
    end;
    Canvas.Draw(0, 0, Buffer);
    Message.Result := 1;
  finally
    Canvas.Handle := 0;
    Canvas.Free;
    Buffer.Free;
  end;
end;

end.
