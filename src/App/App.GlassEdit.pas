unit App.GlassEdit;

interface

uses
  Winapi.Windows, Winapi.Messages, Winapi.Imm, System.Classes, System.SysUtils, Vcl.Controls,
  Vcl.Forms, Vcl.StdCtrls;

type
  TGlassEdit = class(TEdit)
  private
    FComposing: Boolean;
    FLastImeActivity: UInt64;
    function GetComposing: Boolean;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure CreateWnd; override;
    procedure WndProc(var Message: TMessage); override;
  public
    constructor Create(AOwner: TComponent); override;
    function IsImeCommand(const Key: Word): Boolean;
    property Composing: Boolean read GetComposing;
  end;

implementation

const
  EditTransparentColor = $00030201;

// 2026-11-14：保留原生EDIT的文本、光标、选择、水平滚动及IME，不用隐藏输入框模拟。
constructor TGlassEdit.Create(AOwner: TComponent);
begin
  inherited;
  BorderStyle := bsNone;
  Color := EditTransparentColor;
  TabStop := False;
end;

// 2026-11-14：Windows 8及以上支持分层子窗口，按色键让编辑区背景透出完整主窗图片。
procedure TGlassEdit.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.ExStyle := Params.ExStyle or WS_EX_LAYERED;
end;

// 2026-11-14：句柄因DPI或父窗重建后重新应用透明色键，选择和输入法仍由系统绘制。
procedure TGlassEdit.CreateWnd;
begin
  inherited;
  if not SetLayeredWindowAttributes(Handle, EditTransparentColor, 255, LWA_COLORKEY) then
    RaiseLastOSError;
end;

// 2026-11-14：组合输入期间保留Enter/Esc给输入法，避免确认拼音时误启动搜索结果。
procedure TGlassEdit.WndProc(var Message: TMessage);
begin
  if (Message.Msg = WM_IME_STARTCOMPOSITION) or (Message.Msg = WM_IME_COMPOSITION) or
    (Message.Msg = WM_IME_ENDCOMPOSITION) or (Message.Msg = WM_IME_NOTIFY) or
    (Message.Msg = WM_IME_KEYDOWN) or
    ((Message.Msg = WM_KEYDOWN) and (Message.WParam = VK_PROCESSKEY)) then
    FLastImeActivity := GetTickCount64;
  if Message.Msg = WM_IME_STARTCOMPOSITION then FComposing := True;
  inherited;
  if (Message.Msg = WM_IME_ENDCOMPOSITION) or (Message.Msg = WM_KILLFOCUS) then
    FComposing := False;
end;

// 2026-11-14：同时查询IMM组合串，覆盖使用独立候选窗口的输入法。
function TGlassEdit.GetComposing: Boolean;
var
  Context: HIMC;
begin
  Result := FComposing;
  if Result or not HandleAllocated then Exit;
  Context := ImmGetContext(Handle);
  if Context = 0 then Exit;
  try
    Result := ImmGetCompositionString(Context, GCS_COMPSTR, nil, 0) > 0;
  finally
    ImmReleaseContext(Handle, Context);
  end;
end;

// 2026-11-14：候选窗口先关闭再转发确认键时短暂吞掉该命令，防止同一次Enter启动程序。
function TGlassEdit.IsImeCommand(const Key: Word): Boolean;
begin
  Result := (Key in [VK_RETURN, VK_ESCAPE, VK_UP, VK_DOWN]) and
    (Composing or ((FLastImeActivity <> 0) and (GetTickCount64 - FLastImeActivity < 150)));
end;

end.
