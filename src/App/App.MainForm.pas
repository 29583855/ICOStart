unit App.MainForm;

interface

uses
  Winapi.Windows, Winapi.Messages, Winapi.ShellAPI, Winapi.UxTheme, Winapi.MultiMon, Winapi.CommCtrl, System.SysUtils, System.IOUtils, System.UITypes, System.Math,
  System.Classes, System.Types, System.DateUtils, System.StrUtils, System.JSON, System.Generics.Defaults, System.Generics.Collections, Vcl.Controls,
  Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls, Vcl.ComCtrls, Vcl.Menus, Vcl.Buttons,
  Vcl.Graphics, Vcl.Dialogs, Vcl.Clipbrd, Vcl.ImgList, Vcl.Imaging.jpeg, Vcl.Imaging.pngimage,
  Domain.Model, Infrastructure.ProfileStore, Infrastructure.Logging,
  Infrastructure.Shortcuts, Infrastructure.Startup, Infrastructure.SystemActions,
  Infrastructure.Launching, Infrastructure.SystemLinks,
  Services.Backup, Services.ItemTree, Services.Categories, App.CategoryIcons,
  App.UiButtons, App.Commands, App.GlassEdit,
  Windowing.EdgeAutoHide;

type
  TThemeTokens = record
    Background: TColor;
    Foreground: TColor;
    Glass: TColor;
    TabSelected: TColor;
    Tile: TColor;
    TileSelected: TColor;
    TileBorder: TColor;
    WindowAlpha: Byte;
    TileRadius: Integer;
    BackgroundFile: string;
  end;

  TMainForm = class(TForm)
  private
    FProfile: TProfile;
    FStore: TProfileStore;
    FBackupService: TBackupService;
    FHeader: TPanel;
    FCategories: TPanel;
    FItems: TListView;
    FLaunchSurface: TPaintBox;
    FVisibleItems: TList<TLaunchItem>;
    FSelectedItem: TLaunchItem;
    FSelectedItems: TList<TLaunchItem>;
    FSelectionAnchor: TLaunchItem;
    FIsSelecting: Boolean;
    FSelectionStart: TPoint;
    FSelectionRect: TRect;
    FPageDragStart: TPoint;
    FPageDragging: Boolean;
    FPageTimer: TTimer;
    FPageOffset, FPageStartOffset: Double;
    FPageStartTick: UInt64;
    FItemDragItem: TLaunchItem;
    FItemDragStart: TPoint;
    FItemDragTargetIndex: Integer;
    FItemDragging: Boolean;
    FItemDragDropPart: Integer;
    FItemDragIntoFolder: Boolean;
    FPendingCutIds: TArray<string>;
    FPendingCutText: string;
    FUndoSnapshot: string;
    FToolbar: TPanel;
    FSearch: TEdit;
    FStatus: TLabel;
    FHideTimer: TTimer;
    FEdgeRevealTimer: TTimer;
    FEdgeAnimationTimer: TTimer;
    FEdgeSlide: TEdgeSlide;
    FEdgeAnimationSerial: Cardinal;
    FEdgeRevealing: Boolean;
    FInSizeMove: Boolean;
    FMoveStartBounds: TRect;
    FWindowMoving: Boolean;
    FDockedWorkArea: TRect;
    FSearchTimer: TTimer;
    FTrayIcon: TTrayIcon;
    FTrayMenu: TPopupMenu;
    FIsHiddenAtEdge: Boolean;
    FExitRequested: Boolean;
    FExpandedBounds: TRect;
    FHiddenEdge: TAutoHideEdge;
    FBackground: TPicture;
    FIconCache: TObjectDictionary<string, TIcon>;
    FCategoryIcons: TCategoryIconCache;
    FItemHotkeys: TDictionary<Integer, TLaunchItem>;
    FCurrentDpi: Integer;
    FListBackground: TBitmap;
    FBackgroundPath: string;
    FCurrentCategoryId: string;
    FCurrentFolderId: string;
    FCurrentPage: Integer;
    FHoverPart: Integer;
    FTheme: TThemeTokens;
    FSettingsMenu: TPopupMenu;
    FThemeMenu: TPopupMenu;
    FItemMenu: TPopupMenu;
    FEditItemCommand, FRenameItemCommand, FLocateItemCommand, FGroupItemCommand: TMenuItem;
    FCategoryMenu: TPopupMenu;
    FAddMenu: TPopupMenu;
    FPowerMenu: TPopupMenu;
    FCommandPopup: TForm;
    FCategoryMenuId: string;
    FCategoryPopupOpen: Boolean;
    FCategoryOffset: Integer;
    FThemePanel: TForm;
    FThemeCanvas: TPaintBox;
    FThemeOpacity: TTrackBar;
    FThemeOverlayOpacity: TTrackBar;
    FThemeUseColor: TRadioButton;
    FThemeUseSkin: TRadioButton;
    FThemeUseImage: TRadioButton;
    procedure BuildUi;
    procedure ApplyTheme;
    procedure SelectThemeTokens;
    procedure LoadProfile;
    procedure SaveProfile;
    function CanModifyCategory(const CategoryId: string): Boolean;
    procedure RefreshCategories;
    procedure DrawCategoryTab(const Surface: TCanvas; const Bounds: TRect;
      const Category: TCategory);
    procedure RefreshItems;
    procedure NavigateFolder(const FolderId: string);
    function FolderNavigationRect(const CloseButton: Boolean): TRect;
    function FolderPathCaption: string;
    function GridTop: Integer;
    procedure ResetItemDrag;
    procedure StopPageSlide;
    procedure SlideToPage(const Target: Integer);
    procedure PageSlideTick(Sender: TObject);
    procedure UpdateSwipe(const X: Integer);
    procedure DrawPageStrip(const Surface: TCanvas);
    procedure GroupSelectionClick(Sender: TObject);
    procedure AddCategory;
    procedure ShowCategoryMenu(const Index: Integer; const ScreenPoint: TPoint);
    procedure CategoryMenuClick(Sender: TObject);
    procedure SearchChange(Sender: TObject);
    procedure SearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
    procedure SearchFocusChanged(Sender: TObject);
    procedure SearchTimerTimer(Sender: TObject);
    procedure AddItemClick(Sender: TObject);
    procedure EditSelectedItem;
    procedure RenameSelectedItem;
    procedure DeleteSelectedItem;
    procedure UpdateItemMenu(Sender: TObject);
    procedure OpenItemLocationClick(Sender: TObject);
    procedure EditSelectedItemClick(Sender: TObject);
    procedure RenameSelectedItemClick(Sender: TObject);
    procedure DeleteSelectedItemClick(Sender: TObject);
    procedure SelectVisibleItem(const Index: Integer);
    procedure ClearSelection;
    procedure SetSingleSelection(const Item: TLaunchItem);
    procedure ToggleSelection(const Item: TLaunchItem);
    procedure SelectRange(const Item: TLaunchItem);
    function IsSelected(const Item: TLaunchItem): Boolean;
    procedure SaveUndoSnapshot;
    procedure UndoLastChange;
    procedure CopySelectionToClipboard(const Cut: Boolean);
    procedure PasteFromClipboard;
    procedure ToggleTopClick(Sender: TObject);
    procedure ToggleAutoHideClick(Sender: TObject);
    procedure TrayOpenClick(Sender: TObject);
    procedure TrayHideClick(Sender: TObject);
    procedure TrayExitClick(Sender: TObject);
    procedure TrayDblClick(Sender: TObject);
    procedure BackupClick(Sender: TObject);
    procedure RestoreClick(Sender: TObject);
    procedure ConfigureBackgroundClick(Sender: TObject);
    procedure MoveSelectionClick(Sender: TObject);
    procedure MoveSelectionMenuClick(Sender: TObject);
    procedure SortUpClick(Sender: TObject);
    procedure SortDownClick(Sender: TObject);
    procedure ToggleStartupClick(Sender: TObject);
    procedure RepairStartupClick(Sender: TObject);
    procedure CreateStartMenuShortcutClick(Sender: TObject);
    procedure ConfigureShowHotkeyClick(Sender: TObject);
    procedure SettingsMenuClick(Sender: TObject);
    procedure AddMenuClick(Sender: TObject);
    procedure PowerMenuClick(Sender: TObject);
    procedure ShowHotkeyManager;
    procedure ShowScheduleManager;
    procedure ExecuteSystemAction(const Action: TSystemAction);
    procedure ShowCommandPopup(const ScreenPoint: TPoint; const Commands: array of TAppCommand);
    procedure CommandPopupClick(Sender: TObject);
    procedure CustomDialogHeaderMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure HotkeyTextMemoKeyDown(Sender: TObject; var Key: Word;
      Shift: TShiftState);
    procedure ApplyShowHotkey;
    procedure ApplyItemHotkeys;
    procedure HotkeyToolbarClick(Sender: TObject);
    procedure HotkeyTextCommandClick(Sender: TObject);
    procedure HotkeySystemItemDblClick(Sender: TObject);
    function EditHotkeyText(const Initial: string; out Value: string): Boolean;
    function ChooseHotkeySystemFunction(out CaptionText, TargetText: string): Boolean;
    procedure SendTextToForeground(const Value: string);
    procedure MoveSelectionToCategory(const CategoryId: string);
    procedure SortSelection(const MoveDelta: Integer);
    procedure CommitItemDrag;
    procedure CloseClick(Sender: TObject);
    procedure FormMouseLeave(Sender: TObject);
    procedure FormMouseEnter(Sender: TObject);
    procedure HideTimerTimer(Sender: TObject);
    procedure EdgeRevealTimerTimer(Sender: TObject);
    procedure EdgeAnimationTimerTimer(Sender: TObject);
    procedure StartEdgeAnimation(const Target: TPoint; const Revealing: Boolean);
    procedure StopEdgeAnimation;
    procedure RevealFromEdge;
    procedure Reveal;
    function WorkArea: TRect;
    procedure LaunchItem(const Item: TLaunchItem);
    function Prompt(const Caption, Initial: string): string;
    procedure PaintBackground(Sender: TObject);
    procedure DrawBackground(const ACanvas: TCanvas; const Bounds: TRect);
    procedure DrawOverlay(const ACanvas: TCanvas; const Bounds: TRect);
    procedure LaunchSurfacePaint(Sender: TObject);
    procedure LaunchSurfaceMouseDown(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure LaunchSurfaceMouseMove(Sender: TObject; Shift: TShiftState;
      X, Y: Integer);
    procedure LaunchSurfaceMouseLeave(Sender: TObject);
    procedure LaunchSurfaceMouseUp(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Integer);
    procedure FormResize(Sender: TObject);
    procedure ApplyRoundedWindowRegion;
    procedure DismissTransientPanels;
    procedure ImportDroppedFile(const FileName: string);
    function LaunchItemRect(const Index: Integer): TRect;
    function GridColumnCount: Integer;
    function GridRowCount: Integer;
    function ItemsPerPage: Integer;
    procedure DrawLaunchTile(const ACanvas: TCanvas; const ARect: TRect;
      const Item: TLaunchItem; const Selected, Hovered: Boolean);
    function Scaled(const Value: Integer): Integer;
    function IconForItem(const Item: TLaunchItem): TIcon;
    procedure ClearIconCache;
    procedure ThemeMenuClick(Sender: TObject);
    procedure BuildThemePanel;
    procedure ThemePanelPaint(Sender: TObject);
    procedure ThemePanelMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
    procedure ThemeBrowseClick(Sender: TObject);
    procedure ThemeModeClick(Sender: TObject);
    procedure ThemeOpacityChange(Sender: TObject);
    procedure ShowSettingsMenu;
    procedure ShowSettingsDialog;
    procedure ShowThemeMenu;
    function PartAt(const PointValue: TPoint): Integer;
    function ItemForPart(Part: Integer): TLaunchItem;
    function ResizeCursorAt(const PointValue: TPoint): TCursor;
    function TopButtonRect(const Index: Integer): TRect;
    function TabRect(const Index: Integer): TRect;
    function CategoryPreviousRect: TRect;
    function CategoryNextRect: TRect;
    function CategoryAddRect: TRect;
    function CategoryOverflow: Boolean;
    function PageDotRect(const Index: Integer): TRect;
    function BottomCommandRect(const Index: Integer): TRect;
    function SearchBoxRect: TRect;
    function HintForPart(const Part: Integer): string;
    function PageCount: Integer;
    function PageItemIndex(const Slot: Integer): Integer;
    procedure WMMoving(var Message: TWMMoving); message WM_MOVING;
    procedure WMNCLButtonDown(var Message: TWMNCLButtonDown); message WM_NCLBUTTONDOWN;
    procedure WMEnterSizeMove(var Message: TMessage); message WM_ENTERSIZEMOVE;
    procedure WMExitSizeMove(var Message: TMessage); message WM_EXITSIZEMOVE;
    procedure WMHotKey(var Message: TMessage); message WM_HOTKEY;
    procedure WMShowMainPanel(var Message: TMessage); message WM_APP + 418;
    procedure WMNCHitTest(var Message: TWMNCHitTest); message WM_NCHITTEST;
    procedure WMDropFiles(var Message: TWMDropFiles); message WM_DROPFILES;
    procedure WMKeyDown(var Message: TWMKey); message WM_KEYDOWN;
    procedure WMCopyData(var Message: TWMCopyData); message WM_COPYDATA;
    procedure WMDpiChanged(var Message: TMessage); message WM_DPICHANGED;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure DoClose(var Action: TCloseAction); override;
    procedure DoHide; override;
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
    procedure ProcessStartupCommand(const Command: string);
  end;

var
  MainForm: TMainForm;

implementation

{$R App.MainForm.dfm}

const
  SnapDistance = 16;
  DockTolerance = 2;
  RevealPixels = 4;
  ShowHotkeyId = 1001;
  PartNone = 0;
  PartSettings = 1;
  PartTheme = 2;
  PartClose = 3;
  PartCategoryPrevious = 10;
  PartCategoryNext = 11;
  PartCategoryAdd = 12;
  PartSearch = 13;
  PartFolderBack = 14;
  PartFolderClose = 15;
  PartTabBase = 100000;
  PartDotBase = 200000;
  PartItemBase = 300000;
  PartCommandBase = 400000;

  ResizeBorder = 7;
  TitleDragHeight = 44;

type
  TThemeModeRadioButton = class(TRadioButton)
  private
    procedure CNCtlColorStatic(var Message: TWMCtlColorStatic); message CN_CTLCOLORSTATIC;
  protected
    procedure CreateWnd; override;
  end;

// 2026-11-14：仅皮肤模式选项使用控件字体颜色，重建句柄后仍防止系统主题覆盖。
procedure TThemeModeRadioButton.CreateWnd;
begin
  inherited;
  SetWindowTheme(Handle, '', '');
end;

// 2026-11-14：保留父面板背景绘制后明确设置浅色文字和透明字底，避免黑字白块。
procedure TThemeModeRadioButton.CNCtlColorStatic(var Message: TWMCtlColorStatic);
begin
  inherited;
  SetTextColor(Message.ChildDC, ColorToRGB(Font.Color));
  SetBkMode(Message.ChildDC, TRANSPARENT);
end;

function CommandCaption(Sender: TObject): string;
begin
  if Sender is TMenuItem then
    Result := TMenuItem(Sender).Caption
  else
    Result := TLabel(Sender).Caption;
end;

function CommandTag(Sender: TObject): Integer;
begin
  if Sender is TMenuItem then
    Result := TMenuItem(Sender).Tag
  else
    Result := TControl(Sender).Tag;
end;
function RunCommandLine(const CommandLine: string): Boolean;
var
  Startup: TStartupInfo;
  ProcessInfo: TProcessInformation;
  MutableCommand: string;
  ExitCode: Cardinal;
begin
  FillChar(Startup, SizeOf(Startup), 0);
  Startup.cb := SizeOf(Startup);
  FillChar(ProcessInfo, SizeOf(ProcessInfo), 0);
  MutableCommand := CommandLine;
  Result := CreateProcess(nil, PChar(MutableCommand), nil, nil, False,
    CREATE_NO_WINDOW, nil, nil, Startup, ProcessInfo);
  if not Result then Exit;
  try
    WaitForSingleObject(ProcessInfo.hProcess, INFINITE);
    Result := GetExitCodeProcess(ProcessInfo.hProcess, ExitCode) and (ExitCode = 0);
  finally
    CloseHandle(ProcessInfo.hThread);
    CloseHandle(ProcessInfo.hProcess);
  end;
end;

type
  THotkeyCaptureEdit = class(TEdit)
  private
    FModifiers: Cardinal;
    FKeyCode: Cardinal;
    FRunChoiceControl: TCheckBox;
    procedure UpdateCaption;
  protected
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    procedure SetHotkey(const Modifiers, KeyCode: Cardinal);
    property Modifiers: Cardinal read FModifiers;
    property KeyCode: Cardinal read FKeyCode;
    property RunChoiceControl: TCheckBox read FRunChoiceControl write FRunChoiceControl;
  end;

function HotkeyCaption(const Modifiers, KeyCode: Cardinal): string;
var
  KeyName: array[0..127] of Char;
  ScanCode: Cardinal;
begin
  Result := '';
  if (Modifiers and MOD_CONTROL) <> 0 then Result := 'Ctrl';
  if (Modifiers and MOD_ALT) <> 0 then
  begin
    if Result <> '' then Result := Result + ' + ';
    Result := Result + 'Alt';
  end;
  if (Modifiers and MOD_SHIFT) <> 0 then
  begin
    if Result <> '' then Result := Result + ' + ';
    Result := Result + 'Shift';
  end;
  if (Modifiers and MOD_WIN) <> 0 then
  begin
    if Result <> '' then Result := Result + ' + ';
    Result := Result + 'Win';
  end;
  if KeyCode <> 0 then
  begin
    ScanCode := MapVirtualKey(KeyCode, MAPVK_VK_TO_VSC) shl 16;
    if GetKeyNameText(ScanCode, KeyName, Length(KeyName)) > 0 then
    begin
      if Result <> '' then Result := Result + ' + ';
      Result := Result + KeyName;
    end;
  end;
  if Result = '' then Result := '未设置';
end;

procedure THotkeyCaptureEdit.UpdateCaption;
begin
  Text := HotkeyCaption(FModifiers, FKeyCode);
  SelStart := Length(Text);
  if Assigned(FRunChoiceControl) then
  begin
    FRunChoiceControl.Enabled := (FModifiers <> 0) and (FKeyCode <> 0);
    if not FRunChoiceControl.Enabled then FRunChoiceControl.Checked := False;
  end;
end;

procedure THotkeyCaptureEdit.SetHotkey(const Modifiers, KeyCode: Cardinal);
begin
  FModifiers := Modifiers;
  FKeyCode := KeyCode;
  UpdateCaption;
end;

procedure THotkeyCaptureEdit.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited;
  if Key = VK_ESCAPE then
  begin
    FModifiers := 0;
    FKeyCode := 0;
    UpdateCaption;
    Key := 0;
    Exit;
  end;
  if Key in [VK_SHIFT, VK_CONTROL, VK_MENU, VK_LWIN, VK_RWIN] then
  begin
    Key := 0;
    Exit;
  end;
  FModifiers := 0;
  if ssCtrl in Shift then FModifiers := FModifiers or MOD_CONTROL;
  if ssAlt in Shift then FModifiers := FModifiers or MOD_ALT;
  if ssShift in Shift then FModifiers := FModifiers or MOD_SHIFT;
  if (GetKeyState(VK_LWIN) < 0) or (GetKeyState(VK_RWIN) < 0) then
    FModifiers := FModifiers or MOD_WIN;
  FKeyCode := Key;
  UpdateCaption;
  Key := 0;
end;

function DialogControl(const Dialog: TForm; const Name: string): TControl;
begin
  Result := Dialog.FindComponent(Name) as TControl;
end;

// 2026-11-14：构建可拖动的文本发送窗口，按钮使用统一圆角外观并保留控制键插入行为。
function TMainForm.EditHotkeyText(const Initial: string; out Value: string): Boolean;
var
  Dialog: TForm;
  Memo: TMemo;
  Header: TPanel;
  OkButton, CancelButton, CloseButton, KeyButton: TButton;
  Captions: array[0..13] of string;
  I, X, Y: Integer;
begin
  Result := False;
  Value := Initial;
  Dialog := TForm.Create(Self);
  try
    Dialog.Caption := '';
    Dialog.BorderStyle := bsNone;
    Dialog.Position := poOwnerFormCenter;
    Dialog.ClientWidth := 445;
    Dialog.ClientHeight := 300;
    Dialog.Color := RGB(42, 42, 42);
    Dialog.Font.Name := 'Microsoft YaHei UI';
    Header := TPanel.Create(Dialog);
    Header.Parent := Dialog;
    Header.BevelOuter := bvNone;
    Header.Color := RGB(31, 31, 31);
    Header.Caption := '发送文本';
    Header.Alignment := taLeftJustify;
    Header.Font.Color := clWhite;
    Header.Font.Style := [fsBold];
    Header.Padding.Left := 14;
    Header.SetBounds(0, 0, 445, 32);
    Header.OnMouseDown := MainForm.CustomDialogHeaderMouseDown;
    Memo := TMemo.Create(Dialog);
    Memo.Parent := Dialog;
    Memo.Name := 'HotkeyTextMemo';
    Memo.Text := Initial;
    Memo.OnKeyDown := HotkeyTextMemoKeyDown;
    Memo.ScrollBars := ssVertical;
    Memo.SetBounds(154, 36, 276, 190);
    Captions[0] := 'Enter'; Captions[1] := 'Tab'; Captions[2] := 'Up'; Captions[3] := 'Down';
    Captions[4] := 'Left'; Captions[5] := 'Right'; Captions[6] := 'Home'; Captions[7] := 'End';
    Captions[8] := 'PageUp'; Captions[9] := 'PageDown'; Captions[10] := 'Backspace';
    Captions[11] := 'Esc'; Captions[12] := 'Delete'; Captions[13] := 'CapsLock';
    for I := 0 to High(Captions) do
    begin
      X := 12 + (I mod 2) * 70;
      Y := 52 + (I div 2) * 30;
      KeyButton := TUiButton.Create(Dialog);
      KeyButton.Parent := Dialog;
      KeyButton.Caption := Captions[I];
      KeyButton.Font.Size := 8;
      KeyButton.Tag := I;
      KeyButton.SetBounds(X, Y, 68, 24);
      KeyButton.OnClick := HotkeyTextCommandClick;
    end;
    CloseButton := TUiButton.Create(Dialog);
    CloseButton.Parent := Dialog;
    CloseButton.Caption := '关闭';
    TUiButton(CloseButton).Glyph := ugClose;
    TUiButton(CloseButton).IconOnly := True;
    CloseButton.Hint := '关闭';
    CloseButton.ShowHint := True;
    CloseButton.ModalResult := mrCancel;
    CloseButton.SetBounds(414, 6, 24, 24);
    OkButton := TUiButton.Create(Dialog);
    OkButton.Parent := Dialog;
    OkButton.Caption := '确定';
    OkButton.Default := True;
    OkButton.ModalResult := mrOk;
    OkButton.SetBounds(282, 252, 70, 26);
    CancelButton := TUiButton.Create(Dialog);
    CancelButton.Parent := Dialog;
    CancelButton.Caption := '取消';
    CancelButton.Cancel := True;
    CancelButton.ModalResult := mrCancel;
    CancelButton.SetBounds(360, 252, 70, 26);
    if Dialog.ShowModal = mrOk then
    begin
      Value := Memo.Text;
      Result := Trim(Value) <> '';
    end;
  finally
    Dialog.Free;
  end;
end;

// 2026-11-14：多行文本框会接管 Esc，显式转成取消结果，同时保留 Enter 换行。
procedure TMainForm.HotkeyTextMemoKeyDown(Sender: TObject; var Key: Word;
  Shift: TShiftState);
var
  Dialog: TCustomForm;
begin
  if (Key <> VK_ESCAPE) or (Shift <> []) then
    Exit;
  Dialog := GetParentForm(Sender as TControl);
  if Assigned(Dialog) then
  begin
    Dialog.ModalResult := mrCancel;
    Key := 0;
  end;
end;

procedure TMainForm.HotkeyTextCommandClick(Sender: TObject);
var
  Dialog: TForm;
  Memo: TMemo;
begin
  Dialog := TForm(TControl(Sender).Parent);
  Memo := Dialog.FindComponent('HotkeyTextMemo') as TMemo;
  Memo.SelText := '{' + TButton(Sender).Caption + '}';
  Memo.SetFocus;
end;

procedure TMainForm.HotkeySystemItemDblClick(Sender: TObject);
var
  List: TListView;
  Dialog: TForm;
begin
  List := Sender as TListView;
  if not Assigned(List.Selected) then Exit;
  // 2026-11-14：未支持或本机不可用的目录项保留可见说明，禁止无效确认。
  if (List.Selected.SubItems.Count > 1) and (List.Selected.SubItems[1] <> '') then
  begin
    MessageDlg(List.Selected.SubItems[1], mtInformation, [mbOK], 0);
    Exit;
  end;
  Dialog := TForm(GetParentForm(List));
  if Assigned(Dialog) then Dialog.ModalResult := mrOk;
end;
// 2026-11-14：添加与热键使用同一份 59 项目录，真实系统图标和不可用原因一并显示。
function TMainForm.ChooseHotkeySystemFunction(out CaptionText, TargetText: string): Boolean;
var
  Dialog: TForm;
  Header: TPanel;
  Pages: TPageControl;
  Page: TTabSheet;
  Lists: array[0..3] of TListView;
  Images: array[0..3] of TImageList;
  CancelButton, CloseButton: TButton;
  I: Integer;
  Link, CatalogLink: TSystemLink;
  Action: TSystemAction;
  Info: TSystemActionInfo;
  function CurrentList: TListView;
  begin
    Result := Lists[Pages.ActivePage.PageIndex];
  end;
  // 2026-11-14：采用 Windows 库存图标，避免用字母圆圈冒充系统图标。
  procedure AddFunction(const PageIndex: Integer; const Value: TSystemLink);
  var
    Stock: TSHStockIconInfo;
    StockId: SHSTOCKICONID;
    Icon: TIcon;
    ListItem: TListItem;
  begin
    ListItem := Lists[PageIndex].Items.Add;
    ListItem.Caption := Value.Caption;
    ListItem.ImageIndex := -1;
    case PageIndex of
      0: StockId := SIID_DESKTOPPC;
      1: StockId := SIID_INFO;
      2: StockId := SIID_APPLICATION;
    else
      StockId := SIID_SETTINGS;
    end;
    if SameText(Value.Id, 'systemlink:recycle') then StockId := SIID_RECYCLER
    else if SameText(Value.Id, 'systemlink:mydocument') then StockId := SIID_DOCNOASSOC
    else if SameText(Value.Id, 'systemlink:explorer') then StockId := SIID_FOLDER
    else if SameText(Value.Id, 'systemlink:network') then StockId := SIID_MYNETWORK
    else if SameText(Value.Id, 'systemlink:printer') then StockId := SIID_PRINTER
    else if SameText(Value.Id, 'systemlink:controlpanel') then StockId := SIID_SETTINGS
    else if SameText(Value.Id, 'systemlink:folderoptions') then StockId := SIID_FOLDEROPEN
    else if SameText(Value.Id, 'systemlink:lockme') then StockId := SIID_LOCK
    else if SameText(Value.Id, 'systemlink:logout') then StockId := SIID_USERS
    else if Value.Command.StartsWith('>1') then StockId := SIID_AUDIOFILES
    else if Pos('CDRom', Value.Command) > 0 then StockId := SIID_DRIVECD;
    Stock := Default(TSHStockIconInfo);
    Stock.cbSize := SizeOf(Stock);
    if SHGetStockIconInfo(StockId, SHGSI_ICON or SHGSI_LARGEICON, Stock) = S_OK then
    begin
      Icon := TIcon.Create;
      try
        Icon.Handle := Stock.hIcon;
        ListItem.ImageIndex := Images[PageIndex].AddIcon(Icon);
      finally
        Icon.Free;
      end;
    end;
    ListItem.SubItems.Add(Value.Id);
    ListItem.SubItems.Add(Value.UnavailableReason);
    if Value.UnavailableReason <> '' then
      ListItem.Caption := ListItem.Caption + '（不可用）';
  end;
begin
  Result := False;
  CaptionText := '';
  TargetText := '';
  Dialog := TForm.Create(Self);
  try
    Dialog.Caption := '';
    Dialog.BorderStyle := bsNone;
    Dialog.Position := poOwnerFormCenter;
    Dialog.ClientWidth := 540;
    Dialog.ClientHeight := 370;
    Dialog.Color := RGB(42, 42, 42);
    Dialog.Font.Name := 'Microsoft YaHei UI';
    Header := TPanel.Create(Dialog);
    Header.Parent := Dialog;
    Header.BevelOuter := bvNone;
    Header.Color := RGB(31, 31, 31);
    Header.Caption := '添加系统功能';
    Header.Alignment := taLeftJustify;
    Header.Font.Color := clWhite;
    Header.Font.Style := [fsBold];
    Header.Padding.Left := 16;
    Header.SetBounds(0, 0, 540, 36);
    Header.OnMouseDown := MainForm.CustomDialogHeaderMouseDown;
    Pages := TPageControl.Create(Dialog);
    Pages.Parent := Dialog;
    Pages.SetBounds(12, 42, 516, 268);
    for I := 0 to 3 do
    begin
      Page := TTabSheet.Create(Pages);
      Page.PageControl := Pages;
      Images[I] := TImageList.Create(Dialog);
      Images[I].Width := 48;
      Images[I].Height := 48;
      Images[I].ColorDepth := cd32Bit;
      Lists[I] := TListView.Create(Page);
      Lists[I].Parent := Page;
      Lists[I].Align := alClient;
      Lists[I].ViewStyle := vsIcon;
      Lists[I].LargeImages := Images[I];
      Lists[I].IconOptions.AutoArrange := True;
      Lists[I].IconOptions.WrapText := True;
      Lists[I].ReadOnly := True;
      Lists[I].Color := RGB(55, 55, 55);
      Lists[I].Font.Color := clWhite;
      Lists[I].OnDblClick := HotkeySystemItemDblClick;
    end;
    Pages.Pages[0].Caption := '系统链接';
    Pages.Pages[1].Caption := '系统操作';
    Pages.Pages[2].Caption := '特殊功能';
    Pages.Pages[3].Caption := '控制面板';
    for CatalogLink in LoadSystemLinks(SystemLinksResourcePath) do
    begin
      Link := CatalogLink;
      if SameText(Link.Section, '系统链接') then I := 0
      else if SameText(Link.Section, '系统操作') then I := 1
      else if SameText(Link.Section, '特殊功能') then I := 2
      else I := 3;
      if (Link.Kind = slkPower) and TrySystemActionTarget(Link.Target, Action) then
      begin
        Info := GetSystemActionInfo(Action);
        if not Info.IsAvailable then Link.UnavailableReason := Info.UnavailableReason;
      end;
      AddFunction(I, Link);
    end;
    CloseButton := TUiButton.Create(Dialog);
    CloseButton.Parent := Dialog;
    CloseButton.Caption := '关闭';
    TUiButton(CloseButton).Glyph := ugClose;
    TUiButton(CloseButton).IconOnly := True;
    CloseButton.Hint := '关闭';
    CloseButton.ShowHint := True;
    CloseButton.ModalResult := mrCancel;
    CloseButton.SetBounds(504, 6, 24, 24);
    CancelButton := TUiButton.Create(Dialog);
    CancelButton.Parent := Dialog;
    CancelButton.Caption := '取消';
    CancelButton.ModalResult := mrCancel;
    CancelButton.SetBounds(448, 328, 72, 26);
    if (Dialog.ShowModal = mrOk) and Assigned(CurrentList.Selected) then
    begin
      CaptionText := CurrentList.Selected.Caption;
      TargetText := CurrentList.Selected.SubItems[0];
      Result := (CaptionText <> '') and (TargetText <> '');
    end;
  finally
    Dialog.Free;
  end;
end;

procedure TMainForm.HotkeyToolbarClick(Sender: TObject);
var
  Dialog: TForm;
  TitleEdit, LinkEdit, IconEdit, ArgsEdit, WorkEdit: TEdit;
  NotesEdit: TMemo;
  OpenDialog: TOpenDialog;
  FolderDialog: TFileOpenDialog;
  Value, CaptionText, TargetText: string;
begin
  Dialog := TForm(TControl(Sender).Parent);
  TitleEdit := DialogControl(Dialog, 'HotkeyTitleEdit') as TEdit;
  LinkEdit := DialogControl(Dialog, 'HotkeyLinkEdit') as TEdit;
  IconEdit := DialogControl(Dialog, 'HotkeyIconEdit') as TEdit;
  ArgsEdit := DialogControl(Dialog, 'HotkeyArgsEdit') as TEdit;
  WorkEdit := DialogControl(Dialog, 'HotkeyWorkEdit') as TEdit;
  NotesEdit := DialogControl(Dialog, 'HotkeyNotesEdit') as TMemo;
  case TControl(Sender).Tag of
    0:
      if EditHotkeyText(LinkEdit.Text, Value) then
      begin
        if (TitleEdit.Text = '') or SameText(TitleEdit.Text, '新快捷方式') then TitleEdit.Text := '发送文本';
        LinkEdit.Text := Value;
        IconEdit.Text := '';
        ArgsEdit.Text := '';
        WorkEdit.Text := '';
        NotesEdit.SetFocus;
        Dialog.Tag := Ord(lkText);
      end;
    1:
      begin
        OpenDialog := TOpenDialog.Create(Dialog);
        try
          OpenDialog.Filter := '所有文件|*.*';
          if OpenDialog.Execute then
          begin
            TitleEdit.Text := ChangeFileExt(ExtractFileName(OpenDialog.FileName), '');
            LinkEdit.Text := OpenDialog.FileName;
            IconEdit.Text := OpenDialog.FileName;
            WorkEdit.Text := ExtractFilePath(OpenDialog.FileName);
            Dialog.Tag := Ord(lkFile);
          end;
        finally
          OpenDialog.Free;
        end;
      end;
    2:
      begin
        FolderDialog := TFileOpenDialog.Create(Dialog);
        try
          FolderDialog.Options := [fdoPickFolders, fdoPathMustExist, fdoForceFileSystem];
          if FolderDialog.Execute then
          begin
            TitleEdit.Text := ExtractFileName(ExcludeTrailingPathDelimiter(FolderDialog.FileName));
            LinkEdit.Text := FolderDialog.FileName;
            IconEdit.Text := '';
            WorkEdit.Text := FolderDialog.FileName;
            Dialog.Tag := Ord(lkFolder);
          end;
        finally
          FolderDialog.Free;
        end;
      end;
    3:
      if ChooseHotkeySystemFunction(CaptionText, TargetText) then
      begin
        TitleEdit.Text := CaptionText;
        LinkEdit.Text := TargetText;
        IconEdit.Text := '';
        ArgsEdit.Text := '';
        WorkEdit.Text := '';
        Dialog.Tag := Ord(lkSystem);
      end;
  end;
end;
// 2026-11-14：快捷方式编辑窗使用统一图标按钮，字段命名后重新赋值以防组件名显示为内容。
function EditHotkeyDialog(const Owner: TComponent; const Item: TLaunchItem;
  const RequireHotkey: Boolean = True): Boolean;
var
  Dialog: TForm;
  Header: TPanel;
  TitleEdit, LinkEdit, IconEdit, ArgsEdit, WorkEdit: TEdit;
  KeyEdit: THotkeyCaptureEdit;
  NotesEdit: TMemo;
  RunCheck: TCheckBox;
  CloseButton, OkButton, CancelButton: TButton;
  RunModeBox: TComboBox;
  PositionEdit: TEdit;
  PositionLabel: TLabel;
  ValidationError: string;

  // 2026-11-14：创建可供辅助功能识别的图标入口，统一尺寸、间距与中文功能提示。
  procedure AddToolButton(const CaptionText: string; const Glyph: TUiGlyph;
    const Index: Integer);
  var
    Button: TUiButton;
  begin
    Button := TUiButton.Create(Dialog);
    Button.Parent := Dialog;
    Button.Caption := CaptionText;
    Button.Glyph := Glyph;
    Button.IconOnly := True;
    Button.Tag := Index;
    Button.Hint := CaptionText;
    Button.ShowHint := True;
    Button.SetBounds(334 + Index * 38, 81, 34, 30);
    Button.OnClick := MainForm.HotkeyToolbarClick;
    Button.Enabled := not Item.IsPanelFolder;
  end;

  // 2026-11-14：创建透明标签，保持表单行间距一致。
  procedure AddLabel(const CaptionText: string; const TopValue: Integer);
  var
    LabelValue: TLabel;
  begin
    LabelValue := TLabel.Create(Dialog);
    LabelValue.Parent := Dialog;
    LabelValue.Caption := CaptionText;
    LabelValue.Font.Color := RGB(220, 220, 220);
    LabelValue.Transparent := True;
    LabelValue.SetBounds(22, TopValue + 5, 76, 22);
  end;
  // 2026-11-14：创建深色输入框并设置初始值。
  function AddEdit(const Initial: string; const TopValue: Integer): TEdit;
  begin
    Result := TEdit.Create(Dialog);
    Result.Parent := Dialog;
    Result.Text := Initial;
    Result.Color := RGB(57, 57, 57);
    Result.Font.Color := clWhite;
    Result.BorderStyle := bsSingle;
    Result.SetBounds(100, TopValue, 390, 25);
  end;
begin
  Result := False;
  Dialog := TForm.Create(Owner);
  try
    Dialog.Caption := '';
    Dialog.BorderStyle := bsNone;
    Dialog.Position := poOwnerFormCenter;
    Dialog.ClientWidth := 520;
    Dialog.ClientHeight := 420;
    if not RequireHotkey then Dialog.ClientHeight := 450;
    Dialog.Color := RGB(42, 42, 42);
    Dialog.Font.Name := 'Microsoft YaHei UI';
    Dialog.Tag := Ord(Item.Kind);
    Header := TPanel.Create(Dialog);
    Header.Parent := Dialog;
    Header.BevelOuter := bvNone;
    Header.Color := RGB(31, 31, 31);
    Header.Caption := '编辑快捷方式';
    Header.Font.Color := clWhite;
    Header.Font.Style := [fsBold];
    Header.Alignment := taLeftJustify;
    Header.Padding.Left := 18;
    Header.SetBounds(0, 0, 520, 36);
    Header.OnMouseDown := MainForm.CustomDialogHeaderMouseDown;
    CloseButton := TUiButton.Create(Dialog);
    CloseButton.Parent := Dialog;
    CloseButton.Caption := '关闭';
    TUiButton(CloseButton).Glyph := ugClose;
    TUiButton(CloseButton).IconOnly := True;
    CloseButton.Hint := '关闭';
    CloseButton.ShowHint := True;
    CloseButton.ModalResult := mrCancel;
    CloseButton.SetBounds(486, 6, 24, 24);
    AddLabel('标题', 52);
    TitleEdit := AddEdit('', 52);
    TitleEdit.Name := 'HotkeyTitleEdit';
    TitleEdit.Text := Item.Name;
    AddToolButton('发送文本', ugText, 0);
    AddToolButton('选择文件', ugFile, 1);
    AddToolButton('选择文件夹', ugFolder, 2);
    AddToolButton('选择系统功能', ugSettings, 3);
    AddLabel('链接', 116);
    LinkEdit := AddEdit('', 116);
    LinkEdit.Name := 'HotkeyLinkEdit';
    LinkEdit.Text := Item.Target;
    LinkEdit.ReadOnly := Item.IsPanelFolder;
    if Item.IsPanelFolder then LinkEdit.TextHint := '面板内部文件夹，无磁盘路径';
    AddLabel('图标', 148);
    IconEdit := AddEdit('', 148);
    IconEdit.Name := 'HotkeyIconEdit';
    IconEdit.Text := Item.IconPath;
    AddLabel('参数', 180);
    ArgsEdit := AddEdit('', 180);
    ArgsEdit.Name := 'HotkeyArgsEdit';
    ArgsEdit.Text := Item.Arguments;
    ArgsEdit.Enabled := not Item.IsPanelFolder;
    AddLabel('起始目录', 212);
    WorkEdit := AddEdit('', 212);
    WorkEdit.Name := 'HotkeyWorkEdit';
    WorkEdit.Text := Item.WorkingDirectory;
    WorkEdit.Enabled := not Item.IsPanelFolder;
    AddLabel('热键', 244);
    KeyEdit := THotkeyCaptureEdit.Create(Dialog);
    KeyEdit.Parent := Dialog;
    KeyEdit.ReadOnly := True;
    KeyEdit.Color := RGB(57, 57, 57);
    KeyEdit.Font.Color := clWhite;
    KeyEdit.SetBounds(100, 244, 200, 25);
    RunCheck := TCheckBox.Create(Dialog);
    RunCheck.Parent := Dialog;
    RunCheck.Caption := '选择运行';
    RunCheck.Font.Color := RGB(220, 220, 220);
    RunCheck.Hint := '勾选此选项，当按下热键时，弹出界面选择是否运行。';
    RunCheck.ShowHint := True;
    RunCheck.Checked := Item.PromptOnHotkey;
    RunCheck.SetBounds(316, 245, 104, 22);
    KeyEdit.RunChoiceControl := RunCheck;
    KeyEdit.SetHotkey(Item.HotkeyModifiers, Item.HotkeyKey);
    AddLabel('备注', 278);
    NotesEdit := TMemo.Create(Dialog);
    NotesEdit.Parent := Dialog;
    NotesEdit.Color := RGB(57, 57, 57);
    NotesEdit.Font.Color := clWhite;
    NotesEdit.ScrollBars := ssVertical;
    NotesEdit.Name := 'HotkeyNotesEdit';
    NotesEdit.Text := Item.Notes;
    NotesEdit.SetBounds(100, 278, 390, 66);
    RunModeBox := nil;
    PositionEdit := nil;
    if not RequireHotkey then
    begin
      AddLabel('运行方式', 350);
      RunModeBox := TComboBox.Create(Dialog);
      RunModeBox.Parent := Dialog;
      RunModeBox.Style := csDropDownList;
      RunModeBox.Items.Add('普通');
      RunModeBox.Items.Add('最小化');
      RunModeBox.Items.Add('最大化');
      RunModeBox.ItemIndex := 0;
      if SameText(Item.RunMode, 'minimized') then RunModeBox.ItemIndex := 1
      else if SameText(Item.RunMode, 'maximized') then RunModeBox.ItemIndex := 2;
      RunModeBox.SetBounds(100, 350, 200, 25);
      PositionEdit := AddEdit(IntToStr(Item.SortOrder + 1), 350);
      PositionEdit.SetBounds(370, 350, 120, 25);
      PositionEdit.Hint := '网格位置（从 1 开始）';
      PositionEdit.ShowHint := True;
      PositionLabel := TLabel.Create(Dialog);
      PositionLabel.Parent := Dialog;
      PositionLabel.Caption := '位置';
      PositionLabel.Font.Color := RGB(220, 220, 220);
      PositionLabel.SetBounds(322, 355, 44, 20);
    end;
    OkButton := TUiButton.Create(Dialog);
    OkButton.Parent := Dialog;
    OkButton.Caption := '确定';
    OkButton.Default := True;
    OkButton.ModalResult := mrOk;
    OkButton.SetBounds(328, 374, 76, 28);
    CancelButton := TUiButton.Create(Dialog);
    CancelButton.Parent := Dialog;
    CancelButton.Caption := '取消';
    CancelButton.Cancel := True;
    CancelButton.ModalResult := mrCancel;
    CancelButton.SetBounds(414, 374, 76, 28);
    if not RequireHotkey then
    begin
      OkButton.Top := 404;
      CancelButton.Top := 404;
    end;
    repeat
      if Dialog.ShowModal <> mrOk then Exit;
      ValidationError := '';
      if Trim(TitleEdit.Text) = '' then
      begin
        ValidationError := '快捷方式标题不能为空。';
        Dialog.ActiveControl := TitleEdit;
      end
      else if (Trim(LinkEdit.Text) = '') and not Item.IsPanelFolder then
      begin
        ValidationError := '快捷方式链接不能为空。';
        Dialog.ActiveControl := LinkEdit;
      end
      else if RequireHotkey and (KeyEdit.KeyCode = 0) then
      begin
        ValidationError := '请按下一个热键组合。';
        Dialog.ActiveControl := KeyEdit;
      end
      else if (KeyEdit.KeyCode <> 0) and (KeyEdit.Modifiers = 0) then
      begin
        ValidationError := '热键必须同时按下 Ctrl、Alt、Shift 或 Win。';
        Dialog.ActiveControl := KeyEdit;
      end
      else if (Dialog.Tag = Ord(lkUrl)) and not
        (StartsText('https://', Trim(LinkEdit.Text)) or StartsText('http://', Trim(LinkEdit.Text))) then
      begin
        ValidationError := '网址必须以 http:// 或 https:// 开始。';
        Dialog.ActiveControl := LinkEdit;
      end;
      if ValidationError <> '' then MessageDlg(ValidationError, mtWarning, [mbOK], 0);
    until ValidationError = '';
    Item.Name := Trim(TitleEdit.Text);
    Item.Target := Trim(LinkEdit.Text);
    Item.IconPath := Trim(IconEdit.Text);
    Item.Arguments := ArgsEdit.Text;
    Item.WorkingDirectory := Trim(WorkEdit.Text);
    Item.HotkeyModifiers := KeyEdit.Modifiers;
    Item.HotkeyKey := KeyEdit.KeyCode;
    Item.HotkeyEnabled := KeyEdit.KeyCode <> 0;
    Item.PromptOnHotkey := RunCheck.Checked;
    Item.Notes := NotesEdit.Text;
    Item.Kind := TLaunchKind(Dialog.Tag);
    if StartsText('https://', Item.Target) or StartsText('http://', Item.Target) then Item.Kind := lkUrl;
    if Assigned(RunModeBox) then
    begin
      case RunModeBox.ItemIndex of
        1: Item.RunMode := 'minimized';
        2: Item.RunMode := 'maximized';
      else
        Item.RunMode := 'normal';
      end;
      Item.SortOrder := Max(0, StrToIntDef(PositionEdit.Text, Item.SortOrder + 1) - 1);
    end;
    Item.UpdatedAtUtc := TTimeZone.Local.ToUniversalTime(Now);
    Result := True;
  finally
    Dialog.Free;
  end;
end;
function ThemeResourcePath(const FileName: string): string;
var
  InstalledPath, DebugPath: string;
begin
  InstalledPath := TPath.Combine(ExtractFilePath(ParamStr(0)), 'resources\Themes\' + FileName);
  if TFile.Exists(InstalledPath) then
    Exit(InstalledPath);
  DebugPath := ExpandFileName(IncludeTrailingPathDelimiter(ExtractFilePath(ParamStr(0))) +
    '..\..\resources\Themes\' + FileName);
  if TFile.Exists(DebugPath) then
    Exit(DebugPath);
  Result := InstalledPath;
end;

// 2026-11-14：初始化主窗及独立栏目图标缓存，保持原配置和窗口生命周期。
constructor TMainForm.Create(AOwner: TComponent);
begin
  inherited;
  FStore := TProfileStore.Create;
  FBackupService := TBackupService.Create(FStore);
  FVisibleItems := TList<TLaunchItem>.Create;
  FSelectedItems := TList<TLaunchItem>.Create;
  FIconCache := TObjectDictionary<string, TIcon>.Create([doOwnsValues]);
  FCategoryIcons := TCategoryIconCache.Create;
  FItemHotkeys := TDictionary<Integer, TLaunchItem>.Create;
  FCurrentDpi := GetDpiForWindow(Handle);
  if FCurrentDpi = 0 then FCurrentDpi := 96;
  LoadProfile;
  BuildUi;
  ApplyTheme;
  RefreshCategories;
  RefreshItems;
  SaveProfile;
  ApplyShowHotkey;
  ApplyItemHotkeys;
  // 2026-12-18：在 VCL 自动显示主窗前处理启动隐藏，避免 Application.Run 再次弹出窗体。
  Application.ShowMainForm := not FProfile.StartHide and
    not SameText(ParamStr(1), '--tray');
end;

// 2026-11-14：主窗销毁时释放栏目预览缓存和原有服务对象。
destructor TMainForm.Destroy;
begin
  UnregisterHotKey(Handle, ShowHotkeyId);
  FItemHotkeys.Free;
  FProfile.Free;
  FIconCache.Free;
  FCategoryIcons.Free;
  FSelectedItems.Free;
  FVisibleItems.Free;
  if Assigned(FItems) and FItems.HandleAllocated then
    SendMessage(FItems.Handle, LVM_SETBKIMAGEW, 0, 0);
  FListBackground.Free;
  FBackground.Free;
  FBackupService.Free;
  FStore.Free;
  inherited;
end;

procedure TMainForm.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.WinClassName := 'ICOStart.MainWindow';
  Params.Style := (Params.Style and not (WS_CAPTION or WS_THICKFRAME or WS_SYSMENU or
    WS_MINIMIZEBOX or WS_MAXIMIZEBOX)) or WS_POPUP;
  Params.ExStyle := (Params.ExStyle or WS_EX_LAYERED or WS_EX_TOOLWINDOW) and not WS_EX_APPWINDOW;
end;

// 2026-11-14：已有位置使用手动定位，防止首次Show把贴边位置重新移到屏幕中央。
procedure TMainForm.LoadProfile;
begin
  FProfile := FStore.Load;
  if SameText(FProfile.ThemeId, 'green-classic') then
    FProfile.ThemeId := 'blue-sky';
  if (FProfile.PanelWidth = 416) and (FProfile.PanelHeight = 680) then
  begin
    FProfile.PanelWidth := 480;
    FProfile.PanelHeight := 494;
  end;
  Width := FProfile.PanelWidth;
  Height := FProfile.PanelHeight;
  Left := FProfile.PanelLeft;
  Top := FProfile.PanelTop;
  if (Left = 0) and (Top = 0) and
    not TFile.Exists(TPath.Combine(FStore.Root, 'profile.json')) then Position := poScreenCenter
  else Position := poDesigned;
  if FProfile.ShowAtCenter then Position := poScreenCenter;
  FCurrentCategoryId := FProfile.LastCategoryId;
end;

// 2026-11-14：收缩或动画期间保存展开坐标，避免重启后窗体停留在屏幕外。
procedure TMainForm.SaveProfile;
begin
  if not Assigned(FProfile) then Exit;
  if FIsHiddenAtEdge then
  begin
    FProfile.PanelLeft := FExpandedBounds.Left;
    FProfile.PanelTop := FExpandedBounds.Top;
  end
  else
  begin
    FProfile.PanelLeft := Left;
    FProfile.PanelTop := Top;
  end;
  FProfile.PanelWidth := Width;
  FProfile.PanelHeight := Height;
  FProfile.LastCategoryId := FCurrentCategoryId;
  FStore.Save(FProfile);
end;

// 2026-11-14：编辑锁仅限制修改，不宣称加密；所有修改入口复用同一检查。
function TMainForm.CanModifyCategory(const CategoryId: string): Boolean;
begin
  Result := False;
  for var Category in FProfile.Categories do
    if SameText(Category.Id, CategoryId) then
    begin
      Result := not Category.IsLocked;
      if not Result then
        MessageDlg('栏目“' + Category.Name + '”已禁止修改，请先在栏目菜单解除。' +
          sLineBreak + '此功能不是密码保护或数据加密。', mtInformation, [mbOK], 0);
      Exit;
    end;
end;

// 2026-11-14：创建自绘主界面与独立动画/巡检计时器，持续响应四边自动隐藏。
procedure TMainForm.BuildUi;
var
  MenuItem: TMenuItem;

  // 2026-12-18：创建项目菜单时直接绑定事件，避免通过标题或位置识别命令。
  function AddItemCommand(const Title: string; Handler: TNotifyEvent): TMenuItem;
  begin
    Result := TMenuItem.Create(FItemMenu);
    Result.Caption := Title;
    Result.OnClick := Handler;
    FItemMenu.Items.Add(Result);
  end;

begin
  Caption := 'ICOStart';
  BorderStyle := bsNone;
  Constraints.MinWidth := 400;
  Constraints.MinHeight := 360;
  OnMouseLeave := FormMouseLeave;
  OnMouseEnter := FormMouseEnter;
  OnPaint := PaintBackground;
  DoubleBuffered := True;
  AlphaBlend := True;
  AlphaBlendValue := 225;
  DragAcceptFiles(Handle, True);
  OnResize := FormResize;

  FHeader := TPanel.Create(Self);
  FHeader.Parent := Self;
  FHeader.Align := alTop;
  FHeader.Height := 0;
  FHeader.BevelOuter := bvNone;
  FHeader.ParentBackground := True;
  FHeader.Caption := '';
  FHeader.Font.Style := [fsBold];
  FHeader.Font.Size := 12;

  FCategories := TPanel.Create(Self);
  FCategories.Parent := Self;
  FCategories.Align := alTop;
  FCategories.Height := 0;
  FCategories.BevelOuter := bvNone;
  FCategories.ParentBackground := True;

  FStatus := TLabel.Create(Self);
  FStatus.Parent := Self;
  FStatus.Align := alBottom;
  FStatus.Height := 0;
  FStatus.Layout := tlCenter;
  FStatus.ParentColor := False;
  FStatus.ParentFont := False;
  FStatus.Caption := '';
  FStatus.Visible := False;

  FSearch := TGlassEdit.Create(Self);
  FSearch.Parent := Self;
  FSearch.Visible := True;
  FSearch.BorderStyle := bsNone;
  FSearch.Font.Color := Font.Color;
  FSearch.Name := 'SearchEdit';
  FSearch.Clear;
  FSearch.TextHint := '';
  FSearch.Hint := '搜索启动项目，支持中文和 Ctrl+F';
  FSearch.ShowHint := True;
  FSearch.OnChange := SearchChange;
  FSearch.OnKeyDown := SearchKeyDown;
  FSearch.OnEnter := SearchFocusChanged;
  FSearch.OnExit := SearchFocusChanged;

  FToolbar := TPanel.Create(Self);
  FToolbar.Parent := Self;
  FToolbar.Align := alBottom;
  FToolbar.Height := 0;
  FToolbar.BevelOuter := bvNone;
  FToolbar.ParentBackground := True;
  FLaunchSurface := TPaintBox.Create(Self);
  FLaunchSurface.Parent := Self;
  FLaunchSurface.Align := alClient;
  FLaunchSurface.OnPaint := LaunchSurfacePaint;
  FLaunchSurface.OnMouseDown := LaunchSurfaceMouseDown;
  FLaunchSurface.OnMouseMove := LaunchSurfaceMouseMove;
  FLaunchSurface.OnMouseLeave := LaunchSurfaceMouseLeave;
  FLaunchSurface.OnMouseUp := LaunchSurfaceMouseUp;
  FLaunchSurface.Cursor := crHandPoint;
  FLaunchSurface.ShowHint := True;

  FSettingsMenu := TPopupMenu.Create(Self);
  for var Command in SettingsCommands do
  begin
    MenuItem := TMenuItem.Create(FSettingsMenu);
    MenuItem.Caption := AppCommandCaption(Command);
    MenuItem.Tag := Ord(Command);
    if Command <> acSeparator then MenuItem.OnClick := SettingsMenuClick;
    FSettingsMenu.Items.Add(MenuItem);
  end;

  FAddMenu := TPopupMenu.Create(Self);
  for var Command in AddCommands do
  begin
    MenuItem := TMenuItem.Create(FAddMenu);
    MenuItem.Caption := AppCommandCaption(Command);
    if Command <> acSeparator then
    begin
      MenuItem.Tag := Ord(Command);
      MenuItem.OnClick := AddMenuClick;
    end;
    FAddMenu.Items.Add(MenuItem);
  end;

  FPowerMenu := TPopupMenu.Create(Self);
  for var Command in PowerCommands do
  begin
    MenuItem := TMenuItem.Create(FPowerMenu);
    MenuItem.Caption := AppCommandCaption(Command);
    MenuItem.Tag := Ord(Command);
    MenuItem.OnClick := PowerMenuClick;
    FPowerMenu.Items.Add(MenuItem);
  end;
  FItemMenu := TPopupMenu.Create(Self);
  FItemMenu.OnPopup := UpdateItemMenu;
  FEditItemCommand := AddItemCommand('编辑项目', EditSelectedItemClick);
  FRenameItemCommand := AddItemCommand('重命名', RenameSelectedItemClick);
  FLocateItemCommand := AddItemCommand('打开所在文件夹', OpenItemLocationClick);
  FItemMenu.Items.Add(NewLine);
  FGroupItemCommand := AddItemCommand('组合为文件夹', GroupSelectionClick);
  AddItemCommand('移动到分类', MoveSelectionClick);
  AddItemCommand('上移', SortUpClick);
  AddItemCommand('下移', SortDownClick);
  FItemMenu.Items.Add(NewLine);
  AddItemCommand('删除', DeleteSelectedItemClick);
  FCategoryMenu := TPopupMenu.Create(Self);
  for var CategoryCommand := Low(TCategoryCommand) to High(TCategoryCommand) do
  begin
    if CategoryCommand in [ccTextOnly, ccToggleLock, ccDelete] then
      FCategoryMenu.Items.Add(NewLine);
    MenuItem := TMenuItem.Create(FCategoryMenu);
    MenuItem.Caption := CategoryCommandCaption(CategoryCommand);
    MenuItem.Tag := Ord(CategoryCommand);
    if CategoryCommand in [ccTextOnly, ccIconOnly, ccIconAndText] then
    begin
      MenuItem.RadioItem := True;
      MenuItem.GroupIndex := 1;
    end;
    MenuItem.OnClick := CategoryMenuClick;
    FCategoryMenu.Items.Add(MenuItem);
  end;
  FThemeMenu := TPopupMenu.Create(Self);
  for var ThemeCaption in ['蓝天', '日蚀', '校园', '木纹', '浅色', '深色', '经典绿'] do
  begin
    MenuItem := TMenuItem.Create(FThemeMenu);
    MenuItem.Caption := ThemeCaption;
    MenuItem.OnClick := ThemeMenuClick;
    FThemeMenu.Items.Add(MenuItem);
  end;

  FPageTimer := TTimer.Create(Self);
  FPageTimer.Enabled := False;
  FPageTimer.Interval := 15;
  FPageTimer.OnTimer := PageSlideTick;
  FHideTimer := TTimer.Create(Self);
  FHideTimer.Enabled := False;
  FHideTimer.Interval := 800;
  FHideTimer.OnTimer := HideTimerTimer;
  FEdgeRevealTimer := TTimer.Create(Self);
  FEdgeRevealTimer.Enabled := True;
  FEdgeRevealTimer.Interval := 60;
  FEdgeRevealTimer.OnTimer := EdgeRevealTimerTimer;
  FEdgeAnimationTimer := TTimer.Create(Self);
  FEdgeAnimationTimer.Enabled := False;
  FEdgeAnimationTimer.Interval := 15;
  FEdgeAnimationTimer.OnTimer := EdgeAnimationTimerTimer;

  FSearchTimer := TTimer.Create(Self);
  FSearchTimer.Enabled := False;
  FSearchTimer.Interval := 150;
  FSearchTimer.OnTimer := SearchTimerTimer;

  FTrayMenu := TPopupMenu.Create(Self);
  MenuItem := TMenuItem.Create(FTrayMenu);
  MenuItem.Caption := '打开 ICOStart';
  MenuItem.OnClick := TrayOpenClick;
  FTrayMenu.Items.Add(MenuItem);
  MenuItem := TMenuItem.Create(FTrayMenu);
  MenuItem.Caption := '隐藏';
  MenuItem.OnClick := TrayHideClick;
  FTrayMenu.Items.Add(MenuItem);
  MenuItem := TMenuItem.Create(FTrayMenu);
  MenuItem.Caption := '-';
  FTrayMenu.Items.Add(MenuItem);
  MenuItem := TMenuItem.Create(FTrayMenu);
  MenuItem.Caption := '退出';
  MenuItem.OnClick := TrayExitClick;
  FTrayMenu.Items.Add(MenuItem);
  FTrayIcon := TTrayIcon.Create(Self);
  FTrayIcon.Hint := 'ICOStart';
  FTrayIcon.Icon.Assign(Application.Icon);
  FTrayIcon.PopupMenu := FTrayMenu;
  FTrayIcon.OnDblClick := TrayDblClick;
  FTrayIcon.Visible := True;
  FormResize(Self);
  FSearch.BringToFront;
end;

// 2026-11-14：按已保存模式加载整窗背景，透明度不再被主题默认值覆盖。
procedure TMainForm.ApplyTheme;
var
  Png: TPngImage;
  Jpeg: TJPEGImage;
  Bitmap: TBitmap;
begin
  SelectThemeTokens;
  if SameText(FProfile.SkinMode, 'color') then
  begin
    FBackgroundPath := '';
    FTheme.Background := FProfile.SkinColor;
    FTheme.Glass := FProfile.SkinColor;
    if (GetRValue(ColorToRGB(FProfile.SkinColor)) * 299 +
      GetGValue(ColorToRGB(FProfile.SkinColor)) * 587 +
      GetBValue(ColorToRGB(FProfile.SkinColor)) * 114) > 150000 then
      FTheme.Foreground := RGB(25, 30, 36);
  end
  else if SameText(FProfile.SkinMode, 'picture') and
    (FProfile.CustomBackgroundPath <> '') then
    FBackgroundPath := FProfile.CustomBackgroundPath
  else if FTheme.BackgroundFile <> '' then
    FBackgroundPath := ThemeResourcePath(FTheme.BackgroundFile)
  else
    FBackgroundPath := '';
  FreeAndNil(FBackground);
  try
  if (FBackgroundPath <> '') and TFile.Exists(FBackgroundPath) then
  begin
    FBackground := TPicture.Create;
    if SameText(ExtractFileExt(FBackgroundPath), '.png') then
    begin
      Png := TPngImage.Create;
      try
        Png.LoadFromFile(FBackgroundPath);
        FBackground.Assign(Png);
      finally
        Png.Free;
      end;
    end
    else if SameText(ExtractFileExt(FBackgroundPath), '.bmp') then
    begin
      Bitmap := TBitmap.Create;
      try
        Bitmap.LoadFromFile(FBackgroundPath);
        FBackground.Assign(Bitmap);
      finally
        Bitmap.Free;
      end;
    end
    else
    begin
      Jpeg := TJPEGImage.Create;
      try
        Jpeg.LoadFromFile(FBackgroundPath);
        FBackground.Assign(Jpeg);
      finally
        Jpeg.Free;
      end;
    end;
  end;
  except
    on E: Exception do
    begin
      FreeAndNil(FBackground);
      LogException('THEME-LOAD-001', E);
    end;
  end;
  AlphaBlendValue := FProfile.WindowAlpha;
  Color := FTheme.Background;
  Font.Color := FTheme.Foreground;
  FHeader.Color := FTheme.Glass;
  FHeader.Font.Color := FTheme.Foreground;
  FCategories.Color := FTheme.Glass;
  FToolbar.Color := FTheme.Glass;
  FStatus.Color := FTheme.Glass;
  FStatus.Font.Color := FTheme.Foreground;
  if Assigned(FSearch) then
  begin
    FSearch.Font.Color := FTheme.Foreground;
  end;
  Invalidate;
  FLaunchSurface.Invalidate;
end;
procedure TMainForm.SelectThemeTokens;
begin
  FillChar(FTheme, SizeOf(FTheme), 0);
  FTheme.Foreground := clWhite;
  FTheme.WindowAlpha := 225;
  FTheme.TileRadius := 6;
  if SameText(FProfile.ThemeId, 'light-clean') then
  begin
    FTheme.Background := RGB(244, 247, 250);
    FTheme.Foreground := RGB(38, 52, 67);
    FTheme.Glass := RGB(219, 233, 244);
    FTheme.TabSelected := RGB(182, 214, 237);
    FTheme.Tile := RGB(207, 227, 242);
    FTheme.TileSelected := RGB(170, 208, 236);
    FTheme.TileBorder := RGB(129, 168, 199);
    FTheme.WindowAlpha := 255;
  end
  else if SameText(FProfile.ThemeId, 'dark-glass') then
  begin
    FTheme.Background := RGB(33, 43, 57);
    FTheme.Glass := RGB(49, 67, 88);
    FTheme.TabSelected := RGB(75, 103, 132);
    FTheme.Tile := RGB(62, 85, 110);
    FTheme.TileSelected := RGB(92, 125, 156);
    FTheme.TileBorder := RGB(151, 177, 198);
    FTheme.WindowAlpha := 246;
  end
  else if SameText(FProfile.ThemeId, 'green-classic') then
  begin
    FTheme.Background := RGB(65, 125, 93);
    FTheme.Glass := RGB(47, 104, 77);
    FTheme.TabSelected := RGB(90, 154, 114);
    FTheme.Tile := RGB(74, 137, 100);
    FTheme.TileSelected := RGB(111, 171, 131);
    FTheme.TileBorder := RGB(212, 234, 216);
  end
  else if SameText(FProfile.ThemeId, 'school') then
  begin
    FTheme.Background := RGB(84, 132, 57);
    FTheme.Glass := RGB(45, 92, 41);
    FTheme.TabSelected := RGB(96, 153, 72);
    FTheme.Tile := RGB(63, 112, 50);
    FTheme.TileSelected := RGB(115, 171, 86);
    FTheme.TileBorder := RGB(222, 242, 210);
    FTheme.BackgroundFile := 'School.jpg';
  end
  else if SameText(FProfile.ThemeId, 'wood') then
  begin
    FTheme.Background := RGB(160, 113, 62);
    FTheme.Glass := RGB(105, 68, 34);
    FTheme.TabSelected := RGB(190, 139, 77);
    FTheme.Tile := RGB(132, 87, 43);
    FTheme.TileSelected := RGB(211, 163, 97);
    FTheme.TileBorder := RGB(255, 236, 202);
    FTheme.BackgroundFile := 'Wood.jpg';
  end
  else if SameText(FProfile.ThemeId, 'eclipse') then
  begin
    FTheme.Background := RGB(30, 28, 22);
    FTheme.Glass := RGB(73, 60, 35);
    FTheme.TabSelected := RGB(134, 104, 46);
    FTheme.Tile := RGB(54, 46, 31);
    FTheme.TileSelected := RGB(157, 121, 52);
    FTheme.TileBorder := RGB(244, 213, 133);
    FTheme.BackgroundFile := 'Eclipse.png';
  end
  else
  begin
    FTheme.Background := RGB(90, 157, 213);
    FTheme.Glass := RGB(45, 101, 158);
    FTheme.TabSelected := RGB(77, 139, 194);
    FTheme.Tile := RGB(58, 117, 176);
    FTheme.TileSelected := RGB(94, 157, 208);
    FTheme.TileBorder := RGB(196, 224, 243);
    FTheme.BackgroundFile := 'blue-sky.jpg';
  end;
end;

procedure TMainForm.DrawBackground(const ACanvas: TCanvas; const Bounds: TRect);
var
  Source, Destination: TRect;
  X, Y, CropHeight, CropWidth: Integer;
  Scale: Double;
  Cropped: TBitmap;
begin
  ACanvas.Brush.Color := Color;
  ACanvas.FillRect(Bounds);
  if not Assigned(FBackground) or not Assigned(FBackground.Graphic) then Exit;
  Source := Rect(0, 0, FBackground.Graphic.Width, FBackground.Graphic.Height);
  if (Source.Right = 0) or (Source.Bottom = 0) then Exit;
  if (FProfile.CustomBackgroundPath = '') and SameText(FProfile.ThemeId, 'blue-sky') then
  begin
    CropHeight := Min(Source.Bottom, Round(Source.Bottom * 0.68));
    CropWidth := Round(CropHeight * Bounds.Width / Max(1, Bounds.Height));
    if CropWidth < Source.Right then
      Source := Rect((Source.Right - CropWidth) div 2, 0,
        (Source.Right + CropWidth) div 2, CropHeight);
  end;
  if SameText(FProfile.BackgroundMode, 'tile') then
  begin
    Y := Bounds.Top;
    while Y < Bounds.Bottom do
    begin
      X := Bounds.Left;
      while X < Bounds.Right do
      begin
        ACanvas.Draw(X, Y, FBackground.Graphic);
        Inc(X, Source.Right);
      end;
      Inc(Y, Source.Bottom);
    end;
    Exit;
  end;
  if SameText(FProfile.BackgroundMode, 'fit') then
  begin
    Scale := Min(Bounds.Width / Source.Width, Bounds.Height / Source.Height);
    Destination.Width := Round(Source.Width * Scale);
    Destination.Height := Round(Source.Height * Scale);
    Destination.Left := Bounds.Left + (Bounds.Width - Destination.Width) div 2;
    Destination.Top := Bounds.Top + (Bounds.Height - Destination.Height) div 2;
    Destination.Right := Destination.Left + Destination.Width;
    Destination.Bottom := Destination.Top + Destination.Height;
    ACanvas.StretchDraw(Destination, FBackground.Graphic);
    Exit;
  end;
  if (Source.Left <> 0) or (Source.Top <> 0) or
     (Source.Right <> FBackground.Graphic.Width) or
     (Source.Bottom <> FBackground.Graphic.Height) then
  begin
    Cropped := TBitmap.Create;
    try
      Cropped.SetSize(Source.Width, Source.Height);
      Cropped.Canvas.Draw(-Source.Left, -Source.Top, FBackground.Graphic);
      ACanvas.StretchDraw(Bounds, Cropped);
    finally
      Cropped.Free;
    end;
  end
  else
    ACanvas.StretchDraw(Bounds, FBackground.Graphic);
end;

procedure TMainForm.DrawOverlay(const ACanvas: TCanvas; const Bounds: TRect);
type
  PRgbQuadArray = ^TRgbQuadArray;
  TRgbQuadArray = array[0..0] of TRGBQuad;
var
  Blend: TBitmap;
  Alpha, InverseAlpha, X, Y: Integer;
  Overlay: COLORREF;
  Pixels: PRgbQuadArray;
begin
  Alpha := FProfile.OverlayAlpha;
  if Alpha = 0 then Exit;
  Blend := TBitmap.Create;
  try
    Blend.PixelFormat := pf32bit;
    Blend.SetSize(Max(1, Bounds.Width), Max(1, Bounds.Height));
    BitBlt(Blend.Canvas.Handle, 0, 0, Blend.Width, Blend.Height, ACanvas.Handle,
      Bounds.Left, Bounds.Top, SRCCOPY);
    Overlay := ColorToRGB(FProfile.OverlayColor);
    InverseAlpha := 255 - Alpha;
    for Y := 0 to Blend.Height - 1 do
    begin
      Pixels := PRgbQuadArray(Blend.ScanLine[Y]);
      for X := 0 to Blend.Width - 1 do
      begin
        Pixels[X].rgbRed := (Pixels[X].rgbRed * InverseAlpha + GetRValue(Overlay) * Alpha) div 255;
        Pixels[X].rgbGreen := (Pixels[X].rgbGreen * InverseAlpha + GetGValue(Overlay) * Alpha) div 255;
        Pixels[X].rgbBlue := (Pixels[X].rgbBlue * InverseAlpha + GetBValue(Overlay) * Alpha) div 255;
      end;
    end;
    ACanvas.Draw(Bounds.Left, Bounds.Top, Blend);
  finally
    Blend.Free;
  end;
end;

procedure TMainForm.PaintBackground(Sender: TObject);
begin
  DrawBackground(Canvas, ClientRect);
  DrawOverlay(Canvas, ClientRect);
end;

function TMainForm.Scaled(const Value: Integer): Integer;
begin
  Result := MulDiv(Value, FCurrentDpi, 96);
end;

// 2026-11-14：统一清理项目和栏目图标，避免选择、撤销及恢复后残留旧预览。
procedure TMainForm.ClearIconCache;
begin
  FIconCache.Clear;
  if Assigned(FCategoryIcons) then FCategoryIcons.Clear;
end;

function TMainForm.IconForItem(const Item: TLaunchItem): TIcon;
var
  Key, SourcePath: string;
  Info: TSHFileInfo;
  Flags: UINT;
begin
  SourcePath := Item.IconPath;
  if SourcePath = '' then SourcePath := Item.Target;
  if (SourcePath = '') and Item.IsPanelFolder then SourcePath := 'ICOStart.panel-folder';
  Key := LowerCase(SourcePath) + '|' + IntToStr(FCurrentDpi);
  if FIconCache.TryGetValue(Key, Result) then Exit;
  Result := TIcon.Create;
  FillChar(Info, SizeOf(Info), 0);
  Flags := SHGFI_ICON or SHGFI_LARGEICON;
  if not FileExists(SourcePath) and not DirectoryExists(SourcePath) then
    Flags := Flags or SHGFI_USEFILEATTRIBUTES;
  var Attributes: DWORD := FILE_ATTRIBUTE_NORMAL;
  if Item.IsPanelFolder then Attributes := FILE_ATTRIBUTE_DIRECTORY;
  if SHGetFileInfo(PChar(SourcePath), Attributes, Info, SizeOf(Info), Flags) <> 0 then
  begin
    Result.Handle := Info.hIcon;
    Info.hIcon := 0;
  end;
  FIconCache.Add(Key, Result);
end;
function TMainForm.GridColumnCount: Integer;
begin
  Result := EnsureRange((ClientWidth - Scaled(24)) div Scaled(108), 3, 8);
end;

function TMainForm.GridRowCount: Integer;
var
  AvailableHeight: Integer;
begin
  AvailableHeight := ClientHeight - GridTop - Scaled(72);
  Result := EnsureRange(AvailableHeight div Scaled(96), 2, 8);
end;

function TMainForm.ItemsPerPage: Integer;
begin
  Result := GridColumnCount * GridRowCount;
end;

function TMainForm.LaunchItemRect(const Index: Integer): TRect;
var
  IconAreaWidth, Column, Row, ColumnWidth, RowHeight, TopOffset: Integer;
begin
  IconAreaWidth := ClientWidth - Scaled(24);
  Column := Index mod GridColumnCount;
  Row := Index div GridColumnCount;
  ColumnWidth := IconAreaWidth div GridColumnCount;
  RowHeight := (ClientHeight - GridTop - Scaled(72)) div GridRowCount;
  TopOffset := GridTop;
  Result := Rect(Scaled(12) + Column * ColumnWidth, TopOffset + Row * RowHeight,
    Scaled(12) + (Column + 1) * ColumnWidth, TopOffset + Row * RowHeight +
    Min(Scaled(88), Max(Scaled(76), RowHeight - Scaled(6))));
end;

procedure TMainForm.DrawLaunchTile(const ACanvas: TCanvas; const ARect: TRect;
  const Item: TLaunchItem; const Selected, Hovered: Boolean);
var
  IconRect, TextRect, SelectionRect: TRect;
  Icon: TIcon;
begin
  IconRect := Rect(ARect.Left + (ARect.Width - Scaled(54)) div 2, ARect.Top + Scaled(1),
    ARect.Left + (ARect.Width + Scaled(54)) div 2, ARect.Top + Scaled(55));
  TextRect := Rect(ARect.Left + Scaled(2), ARect.Top + Scaled(59),
    ARect.Right - Scaled(2), ARect.Bottom - Scaled(2));
  if Selected then
  begin
    ACanvas.Brush.Style := bsSolid;
    SelectionRect := Rect(ARect.Left + Scaled(5), ARect.Top - Scaled(2), ARect.Right - Scaled(5),
      ARect.Bottom - Scaled(3));
    ACanvas.Brush.Color := FTheme.TabSelected;
    ACanvas.Pen.Color := FTheme.TileBorder;
    ACanvas.Pen.Width := 1;
    ACanvas.RoundRect(SelectionRect.Left, SelectionRect.Top, SelectionRect.Right,
      SelectionRect.Bottom, Scaled(6), Scaled(6));
  end
  else if Hovered then
  begin
    SelectionRect := Rect(IconRect.Left - Scaled(5), IconRect.Top - Scaled(4),
      IconRect.Right + Scaled(5), IconRect.Bottom + Scaled(5));
    ACanvas.Brush.Style := bsClear;
    ACanvas.Pen.Color := FTheme.TileBorder;
    ACanvas.Pen.Width := 2;
    ACanvas.RoundRect(SelectionRect.Left, SelectionRect.Top, SelectionRect.Right,
      SelectionRect.Bottom, Scaled(6), Scaled(6));
    ACanvas.Brush.Style := bsSolid;
    ACanvas.Pen.Width := 1;
  end;
  Icon := IconForItem(Item);
  if Assigned(Icon) and (Icon.Handle <> 0) then
    DrawIconEx(ACanvas.Handle, IconRect.Left, IconRect.Top, Icon.Handle,
      IconRect.Width, IconRect.Height, 0, 0, DI_NORMAL)
  else
  begin
    ACanvas.Brush.Color := clWhite;
    ACanvas.Pen.Style := psClear;
    ACanvas.Ellipse(IconRect);
    ACanvas.Pen.Style := psSolid;
    SetBkMode(ACanvas.Handle, TRANSPARENT);
  ACanvas.Font.Assign(Font);
    ACanvas.Font.Color := FTheme.Glass;
    ACanvas.Font.Size := Max(9, Scaled(18));
    ACanvas.Font.Style := [fsBold];
    DrawText(ACanvas.Handle, PChar(Copy(UpperCase(Item.Name), 1, 1)), -1, IconRect,
      DT_CENTER or DT_VCENTER or DT_SINGLELINE);
  end;
  SetBkMode(ACanvas.Handle, TRANSPARENT);
  ACanvas.Font.Assign(Font);
  ACanvas.Font.Color := RGB(28, 67, 105);
  ACanvas.Font.Size := Max(7, Scaled(9));
  ACanvas.Font.Style := [fsBold];
  OffsetRect(TextRect, Scaled(1), Scaled(1));
  DrawText(ACanvas.Handle, PChar(Item.Name), -1, TextRect,
    DT_CENTER or DT_WORDBREAK or DT_END_ELLIPSIS);
  OffsetRect(TextRect, -Scaled(1), -Scaled(1));
  ACanvas.Font.Color := clWhite;
  DrawText(ACanvas.Handle, PChar(Item.Name), -1, TextRect,
    DT_CENTER or DT_WORDBREAK or DT_END_ELLIPSIS);
end;

// 2026-11-14：右上按钮从20增至26逻辑像素，图标与点击热区同步放大。
function TMainForm.TopButtonRect(const Index: Integer): TRect;
var
  LeftValue: Integer;
begin
  LeftValue := ClientWidth - Scaled(93) + Index * Scaled(29);
  Result := Rect(LeftValue, Scaled(4), LeftValue + Scaled(26), Scaled(30));
end;

function TMainForm.CategoryPreviousRect: TRect;
begin
  Result := Rect(Scaled(4), Scaled(39), Scaled(23), Scaled(61));
end;

function TMainForm.CategoryNextRect: TRect;
begin
  Result := Rect(ClientWidth - Scaled(23), Scaled(39), ClientWidth - Scaled(4), Scaled(61));
end;

function TMainForm.CategoryOverflow: Boolean;
const
  TabWidth = 92;
begin
  Result := FProfile.Categories.Count * Scaled(TabWidth) >
    CategoryAddRect.Left - Scaled(4);
end;

function TMainForm.CategoryAddRect: TRect;
begin
  Result := Rect(ClientWidth - Scaled(48), Scaled(39), ClientWidth - Scaled(28), Scaled(61));
end;

function TMainForm.TabRect(const Index: Integer): TRect;
const
  TabWidth = 92;
var
  VisibleIndex, StartLeft: Integer;
begin
  if CategoryOverflow then
  begin
    VisibleIndex := Index - FCategoryOffset;
    StartLeft := Scaled(27);
  end
  else
  begin
    VisibleIndex := Index;
    StartLeft := Scaled(4);
  end;
  Result := Rect(StartLeft + VisibleIndex * Scaled(TabWidth), Scaled(36),
    StartLeft + (VisibleIndex + 1) * Scaled(TabWidth) - Scaled(2), Scaled(64));
end;

// 2026-12-06：分页圆点使用固定大小的点击区，滑动时也能准确选择目标页。
function TMainForm.PageDotRect(const Index: Integer): TRect;
var
  CenterX, CenterY, SizeValue: Integer;
begin
  CenterX := (ClientWidth - PageCount * Scaled(16)) div 2 + Index * Scaled(16) + Scaled(8);
  CenterY := ClientHeight - Scaled(56);
  SizeValue := Scaled(16);
  Result := Rect(CenterX - SizeValue div 2, CenterY - SizeValue div 2,
    CenterX + SizeValue div 2, CenterY + SizeValue div 2);
end;
// 2026-11-14：底部四个命令按钮放大至26逻辑像素，保持搜索框固定宽度。
function TMainForm.BottomCommandRect(const Index: Integer): TRect;
var
  LeftValue: Integer;
begin
  LeftValue := ClientWidth - Scaled(123) + Index * Scaled(30);
  Result := Rect(LeftValue, ClientHeight - Scaled(32), LeftValue + Scaled(26),
    ClientHeight - Scaled(6));
end;
function TMainForm.SearchBoxRect: TRect;
var
  SearchLeft: Integer;
begin
  SearchLeft := Scaled(8);
  Result := Rect(SearchLeft, ClientHeight - Scaled(31),
    SearchLeft + Scaled(150), ClientHeight - Scaled(6));
end;

function TMainForm.HintForPart(const Part: Integer): string;
var
  Index: Integer;
begin
  case Part of
    PartSettings: Result := '设置菜单';
    PartTheme: Result := '切换皮肤';
    PartClose: Result := '关闭 ICOStart';
    PartCategoryPrevious: Result := '显示前面的栏目';
    PartCategoryNext: Result := '显示后面的栏目';
    PartCategoryAdd: Result := '新建栏目';
    PartSearch: Result := '搜索启动项目';
    PartFolderBack: Result := '返回上一级（Backspace），拖到此处可移出文件夹';
    PartFolderClose: Result := '返回栏目根目录（Esc），拖到此处可移至栏目根目录';
    PartCommandBase: Result := '添加项目';
    PartCommandBase + 1: Result := '热键管理';
    PartCommandBase + 2: Result := '计划任务';
    PartCommandBase + 3: Result := '电源操作';
  else
    Result := '';
  end;
  if (Result = '') and (Part >= PartDotBase) and (Part < PartItemBase) then
    Result := Format('第 %d 页', [Part - PartDotBase + 1]);
  if (Result = '') and (Part >= PartTabBase) and (Part < PartDotBase) then
  begin
    Index := Part - PartTabBase;
    if (Index >= 0) and (Index < FProfile.Categories.Count) then
      Result := '切换栏目：' + FProfile.Categories[Index].Name;
  end
  else if (Result = '') and (Part >= PartItemBase) and (Part < PartCommandBase) then
  begin
    Index := Part - PartItemBase;
    if (Index >= 0) and (Index < FVisibleItems.Count) then
      Result := '启动项目：' + FVisibleItems[Index].Name;
  end;
end;
// 2026-12-06：内容或布局变化时结束滑动，清除旧页面的位移。
procedure TMainForm.StopPageSlide;
begin
  if Assigned(FPageTimer) then FPageTimer.Enabled := False;
  FPageDragging := False;
  FPageOffset := 0;
end;

// 2026-12-06：以正在显示的位置为起点，使松手、点选和连续按键都能平滑衔接。
procedure TMainForm.SlideToPage(const Target: Integer);
var
  Position: Double;
begin
  Position := FCurrentPage + FPageOffset;
  FPageDragging := False;
  FCurrentPage := EnsureRange(Target, 0, PageCount - 1);
  FPageOffset := Position - FCurrentPage;
  FPageStartOffset := FPageOffset;
  FPageStartTick := GetTickCount64;
  FHoverPart := PartNone;
  FPageTimer.Enabled := FPageOffset <> 0;
  FLaunchSurface.Invalidate;
end;

// 2026-12-06：使用实际经过的时间计算减速曲线，绘制变慢时仍能准时停靠。
procedure TMainForm.PageSlideTick(Sender: TObject);
const
  DurationMs = 220;
var
  Remaining: Double;
begin
  Remaining := 1.0 - (GetTickCount64 - FPageStartTick) / DurationMs;
  if Remaining <= 0 then
    StopPageSlide
  else
    FPageOffset := FPageStartOffset * Remaining * Remaining * Remaining;
  FLaunchSurface.Invalidate;
end;

// 2026-12-06：将鼠标横向位移换算为页宽，首尾页向外拖动时仅轻微偏移。
procedure TMainForm.UpdateSwipe(const X: Integer);
begin
  FPageOffset := EnsureRange((FPageDragStart.X - X) / Max(1, ClientWidth), -1.0, 1.0);
  if ((FCurrentPage = 0) and (FPageOffset < 0)) or
    ((FCurrentPage = PageCount - 1) and (FPageOffset > 0)) then
    FPageOffset := FPageOffset * 0.15;
  FLaunchSurface.Invalidate;
end;

// 2026-12-06：只绘制进入视口的图标页，活动圆点按同一滑动进度移动。
procedure TMainForm.DrawPageStrip(const Surface: TCanvas);
var
  Position: Double;
  Page, Slot, Index, Capacity, LastPage, OffsetX, Radius, I: Integer;
  Bounds: TRect;
  Center: TPoint;
begin
  Position := FCurrentPage + FPageOffset;
  Capacity := ItemsPerPage;
  LastPage := PageCount - 1;
  for Page := Max(0, Floor(Position)) to Min(LastPage, Ceil(Position)) do
  begin
    OffsetX := Round((Page - Position) * ClientWidth);
    for Slot := 0 to Capacity - 1 do
    begin
      Index := Page * Capacity + Slot;
      if Index >= FVisibleItems.Count then Break;
      Bounds := LaunchItemRect(Slot);
      OffsetRect(Bounds, OffsetX, 0);
      if (Bounds.Right <= 0) or (Bounds.Left >= ClientWidth) then Continue;
      DrawLaunchTile(Surface, Bounds, FVisibleItems[Index], IsSelected(FVisibleItems[Index]),
        (FHoverPart = PartItemBase + Index) or (FItemDragging and (FItemDragTargetIndex = Index)));
    end;
  end;
  if LastPage = 0 then Exit;
  Surface.Brush.Style := bsSolid;
  Surface.Brush.Color := FTheme.TileBorder;
  Surface.Pen.Color := FTheme.Glass;
  Surface.Pen.Width := 1;
  Radius := Scaled(3);
  for I := 0 to LastPage do
  begin
    Center := PageDotRect(I).CenterPoint;
    Surface.Ellipse(Center.X - Radius, Center.Y - Radius, Center.X + Radius, Center.Y + Radius);
  end;
  Center := PageDotRect(0).CenterPoint;
  Inc(Center.X, Round(EnsureRange(Position, 0.0, Double(LastPage)) * Scaled(16)));
  Radius := Scaled(6);
  Surface.Brush.Color := FTheme.Foreground;
  Surface.Pen.Color := FTheme.TileBorder;
  Surface.Pen.Width := 2;
  Surface.Ellipse(Center.X - Radius, Center.Y - Radius, Center.X + Radius, Center.Y + Radius);
end;

function TMainForm.PageCount: Integer;
begin
  Result := Max(1, (FVisibleItems.Count + ItemsPerPage - 1) div ItemsPerPage);
end;

function TMainForm.PageItemIndex(const Slot: Integer): Integer;
begin
  Result := FCurrentPage * ItemsPerPage + Slot;
end;

function TMainForm.PartAt(const PointValue: TPoint): Integer;
var
  I, Slot, ItemIndex: Integer;
begin
  for I := 0 to 2 do
    if PtInRect(TopButtonRect(I), PointValue) then Exit(PartSettings + I);
  if CategoryOverflow and PtInRect(CategoryPreviousRect, PointValue) then Exit(PartCategoryPrevious);
  if CategoryOverflow and PtInRect(CategoryNextRect, PointValue) then Exit(PartCategoryNext);
  if PtInRect(CategoryAddRect, PointValue) then Exit(PartCategoryAdd);
  for I := FCategoryOffset to FProfile.Categories.Count - 1 do
  begin
    if TabRect(I).Right >= CategoryAddRect.Left then Break;
    if PtInRect(TabRect(I), PointValue) then Exit(PartTabBase + I);
  end;
  if FCurrentFolderId <> '' then
  begin
    if PtInRect(FolderNavigationRect(False), PointValue) then Exit(PartFolderBack);
    if PtInRect(FolderNavigationRect(True), PointValue) then Exit(PartFolderClose);
  end;
  if PageCount > 1 then
    for I := 0 to PageCount - 1 do
      if PtInRect(PageDotRect(I), PointValue) then Exit(PartDotBase + I);
  if (FPageOffset <> 0) and (PointValue.Y >= GridTop - Scaled(4)) and
    (PointValue.Y < ClientHeight - Scaled(64)) then Exit(PartNone);
  for Slot := 0 to ItemsPerPage - 1 do
  begin
    ItemIndex := PageItemIndex(Slot);
    if (ItemIndex < FVisibleItems.Count) and PtInRect(LaunchItemRect(Slot), PointValue) then
      Exit(PartItemBase + ItemIndex);
  end;
  if PtInRect(SearchBoxRect, PointValue) then Exit(PartSearch);
  for I := 0 to 3 do
    if PtInRect(BottomCommandRect(I), PointValue) then Exit(PartCommandBase + I);
  Result := PartNone;
end;
function TMainForm.ResizeCursorAt(const PointValue: TPoint): TCursor;
var
  ResizeMargin: Integer;
  IsLeft, IsTop, IsRight, IsBottom: Boolean;
begin
  ResizeMargin := Max(ResizeBorder, Scaled(8));
  IsLeft := PointValue.X < ResizeMargin;
  IsTop := PointValue.Y < ResizeMargin;
  IsRight := PointValue.X >= ClientWidth - ResizeMargin;
  IsBottom := PointValue.Y >= ClientHeight - ResizeMargin;
  if (IsLeft and IsTop) or (IsRight and IsBottom) then
    Result := crSizeNWSE
  else if (IsRight and IsTop) or (IsLeft and IsBottom) then
    Result := crSizeNESW
  else if IsLeft or IsRight then
    Result := crSizeWE
  else if IsTop or IsBottom then
    Result := crSizeNS
  else
    Result := crDefault;
end;
// 2026-11-14：主面板复用抗锯齿图标及随皮肤变化的悬停底色，布局与命令命中区保持一致。
procedure TMainForm.LaunchSurfacePaint(Sender: TObject);
var
  I: Integer;
  Surface: TCanvas;
  Category: TCategory;
  RectValue, HeaderRect, NavigationRect, BottomRect, SearchRect: TRect;
const
  TopGlyphs: array[0..2] of TUiGlyph = (ugSettings, ugPalette, ugClose);
  BottomGlyphs: array[0..3] of TUiGlyph = (ugPlus, ugKeyboard, ugCalendar, ugPower);
begin
  Surface := FLaunchSurface.Canvas;
  DrawBackground(Surface, FLaunchSurface.ClientRect);
  DrawOverlay(Surface, FLaunchSurface.ClientRect);
  SetBkMode(Surface.Handle, TRANSPARENT);
  HeaderRect := Rect(0, 0, ClientWidth, Scaled(34));
  NavigationRect := Rect(0, Scaled(34), ClientWidth, Scaled(67));
  BottomRect := Rect(0, ClientHeight - Scaled(35), ClientWidth, ClientHeight);
  if not Assigned(FBackground) then
  begin
    Surface.Brush.Color := FTheme.Glass;
    Surface.FillRect(HeaderRect);
    Surface.Brush.Color := FTheme.Tile;
    Surface.FillRect(NavigationRect);
    Surface.FillRect(BottomRect);
  end;
  Surface.Pen.Color := FTheme.TileBorder;
  Surface.Pen.Width := 1;
  Surface.MoveTo(0, HeaderRect.Bottom); Surface.LineTo(ClientWidth, HeaderRect.Bottom);
  Surface.MoveTo(0, NavigationRect.Bottom); Surface.LineTo(ClientWidth, NavigationRect.Bottom);
  Surface.Font.Assign(Font);
  Surface.Brush.Style := bsClear;
  Surface.Font.Color := FTheme.Foreground;
  Surface.Font.Style := [fsBold];
  Surface.Font.Size := Max(10, Scaled(12));
  Surface.TextOut(Scaled(13), Scaled(8), 'V  ICOStart 6');

  for I := 0 to 2 do
  begin
    RectValue := TopButtonRect(I);
    DrawUiCommand(Surface, RectValue, TopGlyphs[I],
      FHoverPart = PartSettings + I, FTheme.Glass, FTheme.Foreground);
  end;

  Surface.Pen.Color := FTheme.TileBorder;
  if CategoryOverflow then
  begin
    DrawUiCommand(Surface, CategoryPreviousRect, ugPrevious,
      FHoverPart = PartCategoryPrevious, FTheme.Tile, FTheme.Foreground);
    DrawUiCommand(Surface, CategoryNextRect, ugNext,
      FHoverPart = PartCategoryNext, FTheme.Tile, FTheme.Foreground);
  end;
  DrawUiCommand(Surface, CategoryAddRect, ugPlus,
    FHoverPart = PartCategoryAdd, FTheme.Glass, FTheme.Foreground);
  for I := FCategoryOffset to FProfile.Categories.Count - 1 do
  begin
    RectValue := TabRect(I);
    if RectValue.Right >= CategoryAddRect.Left then Break;
    Category := FProfile.Categories[I];
    if SameText(Category.Id, FCurrentCategoryId) then
    begin
      Surface.Brush.Style := bsSolid;
      Surface.Brush.Color := FTheme.TabSelected;
      Surface.RoundRect(RectValue.Left, RectValue.Top, RectValue.Right, RectValue.Bottom, 5, 5);
    end;
    DrawCategoryTab(Surface, RectValue, Category);
  end;
  if FCurrentFolderId <> '' then
  begin
    DrawUiCommand(Surface, FolderNavigationRect(False), ugPrevious,
      (FHoverPart = PartFolderBack) or (FItemDragging and (FItemDragDropPart = PartFolderBack)),
      FTheme.Glass, FTheme.Foreground);
    DrawUiCommand(Surface, FolderNavigationRect(True), ugClose,
      (FHoverPart = PartFolderClose) or (FItemDragging and (FItemDragDropPart = PartFolderClose)),
      FTheme.Glass, FTheme.Foreground);
    RectValue := Rect(Scaled(42), Scaled(75), ClientWidth - Scaled(44), Scaled(101));
    Surface.Brush.Style := bsClear;
    Surface.Font.Style := [];
    Surface.Font.Size := Max(7, Scaled(9));
    DrawText(Surface.Handle, PChar(FolderPathCaption), -1, RectValue,
      DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_PATH_ELLIPSIS or DT_NOPREFIX);
  end;
  DrawPageStrip(Surface);
  Surface.Pen.Width := 1;

  SearchRect := SearchBoxRect;
  Surface.Brush.Style := bsClear;
  Surface.Pen.Color := FTheme.TileBorder;
  Surface.RoundRect(SearchRect.Left, SearchRect.Top, SearchRect.Right, SearchRect.Bottom, 12, 12);
  Surface.Pen.Color := FTheme.Foreground;
  Surface.Ellipse(SearchRect.Left + 8, SearchRect.Top + 7, SearchRect.Left + 16, SearchRect.Top + 15);
  Surface.MoveTo(SearchRect.Left + 15, SearchRect.Top + 14); Surface.LineTo(SearchRect.Left + 20, SearchRect.Top + 19);
  RectValue := SearchRect;
  Inc(RectValue.Left, Scaled(25));
  Dec(RectValue.Right, Scaled(6));
  Surface.Font.Assign(Font);
  Surface.Font.Style := [];
  Surface.Font.Size := Max(7, Scaled(8));
  if (FSearch.Text = '') and not FSearch.Focused then
  begin
    Surface.Font.Color := FTheme.TileBorder;
    DrawText(Surface.Handle, '搜索启动项目...', -1, RectValue,
      DT_LEFT or DT_VCENTER or DT_SINGLELINE or DT_END_ELLIPSIS);
  end;
  Surface.Brush.Style := bsSolid;
  for I := 0 to 3 do
  begin
    RectValue := BottomCommandRect(I);
    DrawUiCommand(Surface, RectValue, BottomGlyphs[I],
      FHoverPart = PartCommandBase + I, FTheme.Glass, FTheme.Foreground);
  end;
  Surface.Pen.Width := 1;
end;

// 2026-12-18：仅将命中的项目区域映射为启动项，栏目按钮和空白区域不返回选中项。
function TMainForm.ItemForPart(Part: Integer): TLaunchItem;
begin
  Result := nil;
  if (Part >= PartItemBase) and (Part < PartCommandBase) then
    Result := FVisibleItems[Part - PartItemBase];
end;

// 2026-12-18：按实际落点分发双击，左右箭头的第二次按下仍执行栏目滚动。
procedure TMainForm.LaunchSurfaceMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  Part: Integer;
  PointValue: TPoint;
begin
  if (Button = mbLeft) and Assigned(FItemDragItem) then ResetItemDrag;
  Part := PartAt(Point(X, Y));
  if ssDouble in Shift then
  begin
    if Button <> mbLeft then Exit;
    if (Part <> PartCategoryPrevious) and (Part <> PartCategoryNext) then
    begin
      var HitItem := ItemForPart(Part);
      if Assigned(HitItem) and (HitItem = FSelectedItem) and not FProfile.SingleClickRun and
        not FPageDragging and (FPageOffset = 0) and not (ssCtrl in Shift) and not (ssShift in Shift) then
        LaunchItem(HitItem);
      Exit;
    end;
  end;
  // 2026-11-14：画布点击把焦点交还主窗，避免隐藏编辑框吞掉复制、撤销和返回键。
  if Part <> PartSearch then ActiveControl := nil;
  if Button = mbRight then
  begin
    PointValue := ClientToScreen(Point(X, Y));
    if (Part >= PartTabBase) and (Part < PartDotBase) then
      ShowCategoryMenu(Part - PartTabBase, PointValue)
    else if (Part >= PartItemBase) and (Part < PartCommandBase) then
    begin
      // 2026-11-14：右键已选项目保留多选，未选项目才替换选择集合。
      if not IsSelected(FVisibleItems[Part - PartItemBase]) then
        SetSingleSelection(FVisibleItems[Part - PartItemBase])
      else
        FSelectedItem := FVisibleItems[Part - PartItemBase];
      FItemMenu.Popup(PointValue.X, PointValue.Y);
    end;
    Exit;
  end;
  if Button <> mbLeft then Exit;
  if Part = PartSettings then ShowSettingsMenu
  else if Part = PartTheme then ShowThemeMenu
  else if Part = PartClose then CloseClick(Self)
  else if Part = PartCategoryPrevious then
  begin
    FCategoryOffset := Max(0, FCategoryOffset - 1);
    FLaunchSurface.Invalidate;
  end
  else if Part = PartCategoryNext then
  begin
    FCategoryOffset := Min(Max(0, FProfile.Categories.Count - 1), FCategoryOffset + 1);
    FLaunchSurface.Invalidate;
  end
  else if Part = PartCategoryAdd then
    AddCategory
  else if Part = PartSearch then
  begin
    FSearch.SetFocus;
    // 透明色键区域的点击由画布收到，转交原生编辑框以支持光标定位和鼠标选字。
    FSearch.Perform(WM_LBUTTONDOWN, MK_LBUTTON,
      MakeLParam(EnsureRange(X - FSearch.Left, 0, FSearch.Width - 1),
        EnsureRange(Y - FSearch.Top, 0, FSearch.Height - 1)));
  end
  else if Part = PartFolderBack then
  begin
    var Folder := TItemTree.FindItem(FProfile, FCurrentFolderId);
    if Assigned(Folder) then NavigateFolder(Folder.ParentFolderId);
  end
  else if Part = PartFolderClose then NavigateFolder('')
  else if (Part >= PartTabBase) and (Part < PartDotBase) then
  begin
    FCurrentCategoryId := FProfile.Categories[Part - PartTabBase].Id;
    NavigateFolder('');
  end
  else if (Part >= PartDotBase) and (Part < PartItemBase) then
  begin
    SlideToPage(Part - PartDotBase);
  end
  else if (Part >= PartItemBase) and (Part < PartCommandBase) then
  begin
    var ClickedItem := FVisibleItems[Part - PartItemBase];
    if ssShift in Shift then SelectRange(ClickedItem)
    else if ssCtrl in Shift then ToggleSelection(ClickedItem)
    else if not IsSelected(ClickedItem) then SetSingleSelection(ClickedItem)
    else FSelectedItem := ClickedItem;
    if not (ssShift in Shift) and not (ssCtrl in Shift) then
    begin
      FItemDragItem := ClickedItem;
      FItemDragStart := Point(X, Y);
      FItemDragTargetIndex := Part - PartItemBase;
      FItemDragging := False;
      FItemDragDropPart := Part;
      FItemDragIntoFolder := False;
    end
    else
      FItemDragItem := nil;
    FLaunchSurface.Invalidate;
  end
  else if Part = PartNone then
  begin
    if FPageTimer.Enabled then Exit;
    DismissTransientPanels;
    ClearSelection;
    FIsSelecting := True;
    FSelectionStart := Point(X, Y);
    FSelectionRect := Rect(X, Y, X, Y);
    FPageDragStart := Point(X, Y);
    FPageDragging := False;
    FItemDragItem := nil;
    FItemDragging := False;
    FLaunchSurface.Invalidate;
  end
  else if Part >= PartCommandBase then
    case Part - PartCommandBase of
      0:
        begin
          PointValue := ClientToScreen(Point(BottomCommandRect(0).Left, BottomCommandRect(0).Top));
          Dec(PointValue.Y, Scaled(170));
          ShowCommandPopup(PointValue, AddCommands);
        end;
      1: ShowHotkeyManager;
      2: ShowScheduleManager;
      3:
        begin
          PointValue := ClientToScreen(Point(BottomCommandRect(3).Left, BottomCommandRect(3).Top));
          Dec(PointValue.Y, Scaled(125));
          ShowCommandPopup(PointValue, PowerCommands);
        end;
    end;
end;
procedure TMainForm.LaunchSurfaceMouseMove(Sender: TObject; Shift: TShiftState;
  X, Y: Integer);
var
  NewHover, Slot, ItemIndex: Integer;
  TileRect: TRect;
  ResizeCursor: TCursor;
begin
  // 2026-11-14：窗口外释放或丢失捕获后终止拖动，不让无按键移动继续改顺序。
  if not (ssLeft in Shift) and (Assigned(FItemDragItem) or FIsSelecting or FPageDragging) then
    ResetItemDrag;
  if FIsSelecting and (PageCount > 1) and
    (FPageDragStart.Y >= GridTop - Scaled(4)) and
    (FPageDragStart.Y < ClientHeight - Scaled(35)) and
    (Abs(X - FPageDragStart.X) >= Scaled(8)) and
    (Abs(X - FPageDragStart.X) > 2 * Abs(Y - FPageDragStart.Y)) then
  begin
    FIsSelecting := False;
    FPageDragging := True;
    FSelectedItems.Clear;
    FSelectedItem := nil;
    FHoverPart := PartNone;
    Application.HideHint;
  end;
  if FPageDragging then
  begin
    UpdateSwipe(X);
    Exit;
  end;
  if FIsSelecting then
  begin
    FSelectionRect := Rect(Min(FSelectionStart.X, X), Min(FSelectionStart.Y, Y),
      Max(FSelectionStart.X, X), Max(FSelectionStart.Y, Y));
    FSelectedItems.Clear;
    for Slot := 0 to ItemsPerPage - 1 do
    begin
      ItemIndex := PageItemIndex(Slot);
      if ItemIndex >= FVisibleItems.Count then Break;
      TileRect := LaunchItemRect(Slot);
      if IntersectRect(TileRect, TileRect, FSelectionRect) then
        FSelectedItems.Add(FVisibleItems[ItemIndex]);
    end;
    if FSelectedItems.Count > 0 then FSelectedItem := FSelectedItems.Last
    else FSelectedItem := nil;
    FLaunchSurface.Invalidate;
    Exit;
  end;
  if Assigned(FItemDragItem) then
  begin
    if not FItemDragging and ((Abs(X - FItemDragStart.X) >= Scaled(8)) or
      (Abs(Y - FItemDragStart.Y) >= Scaled(8))) then
      FItemDragging := True;
    if FItemDragging then
    begin
      FItemDragDropPart := PartAt(Point(X, Y));
      FItemDragTargetIndex := -1;
      FItemDragIntoFolder := False;
      if (FItemDragDropPart >= PartItemBase) and (FItemDragDropPart < PartCommandBase) then
      begin
        FItemDragTargetIndex := FItemDragDropPart - PartItemBase;
        TileRect := LaunchItemRect(FItemDragTargetIndex mod ItemsPerPage);
        InflateRect(TileRect, -Scaled(20), -Scaled(12));
        FItemDragIntoFolder := FVisibleItems[FItemDragTargetIndex].IsPanelFolder and
          PtInRect(TileRect, Point(X, Y));
      end;
      if (FItemDragDropPart >= PartDotBase) and (FItemDragDropPart < PartItemBase) then
      begin
        FCurrentPage := FItemDragDropPart - PartDotBase;
        FItemDragDropPart := PartNone;
      end;
      if FItemDragIntoFolder then
        FLaunchSurface.Hint := '移入文件夹：' + FVisibleItems[FItemDragTargetIndex].Name
      else if FItemDragDropPart = PartFolderBack then FLaunchSurface.Hint := '移出到上一级'
      else if FItemDragDropPart = PartFolderClose then FLaunchSurface.Hint := '移至栏目根目录'
      else FLaunchSurface.Hint := '拖到图标边缘调整顺序；拖到文件夹中央移入';
      FLaunchSurface.ShowHint := True;
      FLaunchSurface.Cursor := crHandPoint;
      FLaunchSurface.Invalidate;
      Exit;
    end;
  end;
  ResizeCursor := ResizeCursorAt(Point(X, Y));
  if ResizeCursor <> crDefault then
  begin
    FLaunchSurface.Cursor := ResizeCursor;
    FLaunchSurface.ShowHint := False;
    Application.HideHint;
    Exit;
  end;
  NewHover := PartAt(Point(X, Y));
  if NewHover = PartSearch then FLaunchSurface.Cursor := crIBeam
  else FLaunchSurface.Cursor := crHandPoint;
  if NewHover <> FHoverPart then
  begin
    FHoverPart := NewHover;
    FLaunchSurface.Hint := HintForPart(NewHover);
    FLaunchSurface.ShowHint := FLaunchSurface.Hint <> '';
    Application.HideHint;
    FLaunchSurface.Invalidate;
  end;
end;

procedure TMainForm.LaunchSurfaceMouseLeave(Sender: TObject);
begin
  if FHoverPart <> PartNone then
  begin
    FHoverPart := PartNone;
    FLaunchSurface.Invalidate;
  end;
  if FProfile.AutoHide and not FIsHiddenAtEdge and not FItemDragging then
  begin
    FHideTimer.Enabled := False;
    FHideTimer.Interval := 500;
    FHideTimer.Enabled := True;
  end;
end;

// 2026-12-18：单击运行要求按下和释放命中同一项目，启动前清除待处理的按下状态。
procedure TMainForm.LaunchSurfaceMouseUp(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
begin
  if (Button = mbLeft) and FItemDragging then
  begin
    try
      CommitItemDrag;
    finally
      ResetItemDrag;
      FLaunchSurface.Invalidate;
    end;
    Exit;
  end;
  if (Button = mbLeft) and Assigned(FItemDragItem) then
  begin
    var PressedItem := FItemDragItem;
    FItemDragItem := nil;
    if FProfile.SingleClickRun and not (ssCtrl in Shift) and not (ssShift in Shift) and
      (ItemForPart(PartAt(Point(X, Y))) = PressedItem) then
      LaunchItem(PressedItem);
  end;
  if (Button = mbLeft) and FPageDragging then
  begin
    UpdateSwipe(X);
    var Target := FCurrentPage;
    if Abs(X - FPageDragStart.X) >= Min(Scaled(64), Max(1, ClientWidth div 4)) then
      Inc(Target, Sign(FPageOffset));
    SlideToPage(Target);
    Exit;
  end;
  if (Button = mbLeft) and FIsSelecting then
  begin
    FIsSelecting := False;
    if FSelectedItems.Count > 0 then FSelectionAnchor := FSelectedItems[0];
    FLaunchSurface.Invalidate;
  end;
end;

procedure TMainForm.DismissTransientPanels;
begin
  if Assigned(FCommandPopup) and FCommandPopup.Visible then
    FCommandPopup.Hide;
  if Assigned(FThemePanel) and FThemePanel.Visible then
    FThemePanel.Hide;
end;
// 2026-11-14：浮层菜单传递稳定命令 ID，不再依赖文字或含分隔线的数组下标。
procedure TMainForm.ShowCommandPopup(const ScreenPoint: TPoint; const Commands: array of TAppCommand);
var
  I, TopValue, HeightValue: Integer;
  Row: TLabel;
  WorkRect: TRect;
begin
  if Assigned(FThemePanel) and FThemePanel.Visible then
    FThemePanel.Hide;
  FreeAndNil(FCommandPopup);
  FCommandPopup := TForm.Create(Self);
  FCommandPopup.BorderStyle := bsNone;
  FCommandPopup.Position := poDesigned;
  FCommandPopup.Color := RGB(43, 43, 43);
  FCommandPopup.AlphaBlend := True;
  FCommandPopup.AlphaBlendValue := 238;
  FCommandPopup.DoubleBuffered := True;
  FCommandPopup.PopupMode := pmExplicit;
  FCommandPopup.PopupParent := Self;
  FCommandPopup.ClientWidth := 142;
  TopValue := 5;
  for I := 0 to High(Commands) do
  begin
    if Commands[I] = acSeparator then
    begin
      Inc(TopValue, 8);
      Continue;
    end;
    Row := TLabel.Create(FCommandPopup);
    Row.Parent := FCommandPopup;
    Row.Tag := Ord(Commands[I]);
    Row.Caption := AppCommandCaption(Commands[I]);
    Row.Alignment := taLeftJustify;
    Row.Layout := tlCenter;
    Row.Font.Color := clWhite;
    Row.Font.Size := 10;
    Row.Color := RGB(43, 43, 43);
    Row.Transparent := False;
    Row.SetBounds(8, TopValue, 126, 28);
    Row.OnClick := CommandPopupClick;
    Inc(TopValue, 28);
  end;
  FCommandPopup.ClientHeight := TopValue + 5;
  WorkRect := WorkArea;
  HeightValue := ScreenPoint.Y;
  if HeightValue + FCommandPopup.ClientHeight > WorkRect.Bottom then
    HeightValue := Max(WorkRect.Top, WorkRect.Bottom - FCommandPopup.ClientHeight);
  FCommandPopup.SetBounds(ScreenPoint.X, HeightValue, FCommandPopup.ClientWidth, FCommandPopup.ClientHeight);
  FCommandPopup.Show;
  FCommandPopup.BringToFront;
end;

procedure TMainForm.CustomDialogHeaderMouseDown(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Integer);
var
  Dialog: TCustomForm;
begin
  if Button <> mbLeft then Exit;
  Dialog := GetParentForm(TControl(Sender));
  if not Assigned(Dialog) then Exit;
  ReleaseCapture;
  SendMessage(Dialog.Handle, WM_NCLBUTTONDOWN, HTCAPTION, 0);
end;
// 2026-11-14：自绘浮层与标准弹出菜单使用同一处理分支。
procedure TMainForm.CommandPopupClick(Sender: TObject);
var
  Command: TAppCommand;
begin
  if not Assigned(FCommandPopup) then Exit;
  Command := TAppCommand(CommandTag(Sender));
  FCommandPopup.Hide;
  case Command of
    acSettings, acCheckUpdate, acFeedback, acHomepage, acAbout, acExit:
      SettingsMenuClick(Sender);
    acAddFile, acAddUrl, acAddSystem, acCreateFolder, acImportShortcut:
      AddMenuClick(Sender);
    acLogoff, acHibernate, acRestart, acShutdown: PowerMenuClick(Sender);
  end;
  FreeAndNil(FCommandPopup);
end;procedure TMainForm.ShowSettingsMenu;
var
  PointValue: TPoint;
begin
  PointValue := ClientToScreen(Point(TopButtonRect(0).Left, TopButtonRect(0).Bottom));
  ShowCommandPopup(PointValue, SettingsCommands);
end;
// 2026-11-14：皮肤、颜色、图片分别切换；未配置在线图库时准确禁用入口。
// 2026-11-14：深色皮肤面板使用浅灰文字，局部关闭单选项主题覆盖以保证字体颜色生效。
procedure TMainForm.BuildThemePanel;
var
  LabelValue: TLabel;
  ButtonValue: TButton;
begin
  if Assigned(FThemePanel) then Exit;
  FThemePanel := TForm.Create(Self);
  FThemePanel.BorderStyle := bsNone;
  FThemePanel.Position := poDesigned;
  FThemePanel.ClientWidth := 318;
  FThemePanel.ClientHeight := 320;
  FThemePanel.Color := RGB(50, 50, 50);
  FThemePanel.Font.Color := RGB(231, 237, 244);
  FThemePanel.AlphaBlend := True;
  FThemePanel.AlphaBlendValue := 242;
  FThemePanel.DoubleBuffered := True;
  FThemePanel.PopupMode := pmExplicit;
  FThemePanel.PopupParent := Self;

  FThemeCanvas := TPaintBox.Create(FThemePanel);
  FThemeCanvas.Parent := FThemePanel;
  FThemeCanvas.SetBounds(6, 6, 306, 180);
  FThemeCanvas.OnPaint := ThemePanelPaint;
  FThemeCanvas.OnMouseDown := ThemePanelMouseDown;

  FThemeUseSkin := TThemeModeRadioButton.Create(FThemePanel);
  FThemeUseSkin.Parent := FThemePanel;
  FThemeUseSkin.Caption := '皮肤';
  FThemeUseSkin.Font.Color := FThemePanel.Font.Color;
  FThemeUseSkin.StyleElements := FThemeUseSkin.StyleElements - [seFont];
  FThemeUseSkin.SetBounds(12, 192, 60, 20);
  FThemeUseSkin.Checked := SameText(FProfile.SkinMode, 'skin');
  FThemeUseSkin.OnClick := ThemeModeClick;
  FThemeUseColor := TThemeModeRadioButton.Create(FThemePanel);
  FThemeUseColor.Parent := FThemePanel;
  FThemeUseColor.Caption := '颜色';
  FThemeUseColor.Font.Color := FThemePanel.Font.Color;
  FThemeUseColor.StyleElements := FThemeUseColor.StyleElements - [seFont];
  FThemeUseColor.SetBounds(80, 192, 60, 20);
  FThemeUseColor.Checked := SameText(FProfile.SkinMode, 'color');
  FThemeUseColor.OnClick := ThemeModeClick;

  FThemeUseImage := TThemeModeRadioButton.Create(FThemePanel);
  FThemeUseImage.Parent := FThemePanel;
  FThemeUseImage.Caption := '背景图';
  FThemeUseImage.Font.Color := FThemePanel.Font.Color;
  FThemeUseImage.StyleElements := FThemeUseImage.StyleElements - [seFont];
  FThemeUseImage.Checked := SameText(FProfile.SkinMode, 'picture');
  FThemeUseImage.SetBounds(148, 192, 64, 20);
  FThemeUseImage.OnClick := ThemeModeClick;

  ButtonValue := TUiButton.Create(FThemePanel);
  ButtonValue.Parent := FThemePanel;
  ButtonValue.Caption := '浏览';
  ButtonValue.SetBounds(224, 192, 42, 23);
  ButtonValue.OnClick := ThemeBrowseClick;
  ButtonValue := TUiButton.Create(FThemePanel);
  ButtonValue.Parent := FThemePanel;
  ButtonValue.Caption := '在线';
  ButtonValue.SetBounds(270, 192, 42, 23);
  ButtonValue.Enabled := False;
  ButtonValue.Hint := '尚未配置 ICOStart 在线图库服务';
  ButtonValue.ShowHint := True;

  LabelValue := TLabel.Create(FThemePanel);
  LabelValue.Parent := FThemePanel;
  LabelValue.Caption := '窗口：';
  LabelValue.Font.Color := FThemePanel.Font.Color;
  LabelValue.SetBounds(12, 232, 45, 18);
  FThemeOpacity := TTrackBar.Create(FThemePanel);
  FThemeOpacity.Parent := FThemePanel;
  FThemeOpacity.Min := 50;
  FThemeOpacity.Max := 255;
  FThemeOpacity.Position := AlphaBlendValue;
  FThemeOpacity.TickStyle := tsNone;
  FThemeOpacity.SetBounds(55, 226, 118, 28);
  FThemeOpacity.OnChange := ThemeOpacityChange;

  LabelValue := TLabel.Create(FThemePanel);
  LabelValue.Parent := FThemePanel;
  LabelValue.Caption := '列表：';
  LabelValue.Font.Color := FThemePanel.Font.Color;
  LabelValue.SetBounds(184, 232, 40, 18);
  FThemeOverlayOpacity := TTrackBar.Create(FThemePanel);
  FThemeOverlayOpacity.Parent := FThemePanel;
  FThemeOverlayOpacity.Min := 0;
  FThemeOverlayOpacity.Max := 255;
  FThemeOverlayOpacity.Position := FProfile.OverlayAlpha;
  FThemeOverlayOpacity.TickStyle := tsNone;
  FThemeOverlayOpacity.SetBounds(223, 226, 88, 28);
  FThemeOverlayOpacity.OnChange := ThemeOpacityChange;
end;

procedure TMainForm.ThemePanelPaint(Sender: TObject);
const
  ThemeIds: array[0..5] of string = ('school', 'blue-sky', 'eclipse', 'wood', 'dark-glass', 'light-clean');
  ThemeFiles: array[0..5] of string = ('School.jpg', 'blue-sky.jpg', 'Eclipse.png', 'Wood.jpg', '', '');
var
  I: Integer;
  PreviewRect, BorderRect: TRect;
  Png: TPngImage;
  Jpeg: TJPEGImage;
  Path: string;
begin
  FThemeCanvas.Canvas.Brush.Color := RGB(52, 52, 52);
  FThemeCanvas.Canvas.FillRect(FThemeCanvas.ClientRect);
  for I := 0 to High(ThemeIds) do
  begin
    PreviewRect := Rect((I mod 3) * 101, (I div 3) * 88, (I mod 3) * 101 + 98, (I div 3) * 88 + 84);
    if ThemeFiles[I] = '' then
    begin
      if SameText(ThemeIds[I], 'dark-glass') then FThemeCanvas.Canvas.Brush.Color := RGB(40, 48, 60)
      else FThemeCanvas.Canvas.Brush.Color := RGB(225, 236, 245);
      FThemeCanvas.Canvas.FillRect(PreviewRect);
    end
    else
    begin
      Path := ThemeResourcePath(ThemeFiles[I]);
      if TFile.Exists(Path) then
      try
        if SameText(ExtractFileExt(Path), '.png') then
        begin
          Png := TPngImage.Create;
          try
            Png.LoadFromFile(Path);
            FThemeCanvas.Canvas.StretchDraw(PreviewRect, Png);
          finally
            Png.Free;
          end;
        end
        else
        begin
          Jpeg := TJPEGImage.Create;
          try
            Jpeg.LoadFromFile(Path);
            FThemeCanvas.Canvas.StretchDraw(PreviewRect, Jpeg);
          finally
            Jpeg.Free;
          end;
        end;
      except
        on E: Exception do LogException('THEME-PREVIEW-001', E);
      end;
    end;
    BorderRect := PreviewRect;
    FThemeCanvas.Canvas.Brush.Style := bsClear;
    if SameText(FProfile.SkinMode, 'skin') and SameText(FProfile.ThemeId, ThemeIds[I]) then
    begin
      FThemeCanvas.Canvas.Pen.Color := clWhite;
      FThemeCanvas.Canvas.Pen.Width := 2;
      FThemeCanvas.Canvas.Rectangle(BorderRect);
      FThemeCanvas.Canvas.Brush.Style := bsSolid;
      FThemeCanvas.Canvas.Brush.Color := RGB(93, 143, 73);
      FThemeCanvas.Canvas.Ellipse(PreviewRect.Right - 20, PreviewRect.Bottom - 20,
        PreviewRect.Right - 4, PreviewRect.Bottom - 4);
    end
    else
    begin
      FThemeCanvas.Canvas.Pen.Color := RGB(190, 190, 190);
      FThemeCanvas.Canvas.Pen.Width := 1;
      FThemeCanvas.Canvas.Rectangle(BorderRect);
    end;
    FThemeCanvas.Canvas.Brush.Style := bsSolid;
  end;
end;
procedure TMainForm.ThemePanelMouseDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
const
  ThemeIds: array[0..5] of string = ('school', 'blue-sky', 'eclipse', 'wood', 'dark-glass', 'light-clean');
var
  Index: Integer;
begin
  if Button <> mbLeft then Exit;
  if (X < 0) or (Y < 0) or (X >= 303) or (Y >= 176) then Exit;
  Index := (Y div 88) * 3 + (X div 101);
  if (Index < 0) or (Index > High(ThemeIds)) then Exit;
  FProfile.ThemeId := ThemeIds[Index];
  FProfile.SkinMode := 'skin';
  FThemeUseSkin.Checked := True;
  SaveProfile;
  ApplyTheme;
  RefreshItems;
  FThemeCanvas.Invalidate;
end;

// 2026-11-14：先完整校验图片再替换配置，取消或图片损坏时保留原背景。
procedure TMainForm.ThemeBrowseClick(Sender: TObject);
var
  Dialog: TOpenDialog;
  Preview: TPicture;
begin
  Dialog := TOpenDialog.Create(Self);
  try
    Dialog.Filter := 'Image files|*.bmp;*.png;*.jpg;*.jpeg|All files|*.*';
    if not Dialog.Execute then Exit;
    Preview := TPicture.Create;
    try
      try
        Preview.LoadFromFile(Dialog.FileName);
        if (Preview.Width = 0) or (Preview.Height = 0) then
          raise Exception.Create('图片没有有效尺寸。');
      except
        on E: Exception do
        begin
          MessageDlg('无法载入图片：' + E.Message, mtError, [mbOK], 0);
          Exit;
        end;
      end;
    finally
      Preview.Free;
    end;
    FProfile.CustomBackgroundPath := Dialog.FileName;
    FProfile.SkinMode := 'picture';
    FThemeUseImage.Checked := True;
    SaveProfile;
    ApplyTheme;
    RefreshItems;
  finally
    Dialog.Free;
  end;
end;

// 2026-11-14：模式切换立即生效，切换不会清空其他模式已选的图片或颜色。
procedure TMainForm.ThemeModeClick(Sender: TObject);
var
  Dialog: TColorDialog;
begin
  if Sender = FThemeUseColor then
  begin
    Dialog := TColorDialog.Create(Self);
    try
      Dialog.Color := FProfile.SkinColor;
      if not Dialog.Execute then
      begin
        FThemeUseSkin.Checked := SameText(FProfile.SkinMode, 'skin');
        FThemeUseColor.Checked := SameText(FProfile.SkinMode, 'color');
        FThemeUseImage.Checked := SameText(FProfile.SkinMode, 'picture');
        Exit;
      end;
      FProfile.SkinColor := Dialog.Color;
      FProfile.SkinMode := 'color';
    finally
      Dialog.Free;
    end;
  end
  else if Sender = FThemeUseImage then
    FProfile.SkinMode := 'picture'
  else
    FProfile.SkinMode := 'skin';
  SaveProfile;
  ApplyTheme;
  FThemeCanvas.Invalidate;
end;

// 2026-11-14：两种 Alpha 分别保存，切换皮肤及重启均保持设置。
procedure TMainForm.ThemeOpacityChange(Sender: TObject);
begin
  if Sender = FThemeOpacity then
  begin
    FProfile.WindowAlpha := FThemeOpacity.Position;
    AlphaBlendValue := FProfile.WindowAlpha;
    SaveProfile;
  end
  else if Sender = FThemeOverlayOpacity then
  begin
    FProfile.OverlayAlpha := FThemeOverlayOpacity.Position;
    SaveProfile;
    ApplyTheme;
  end;
end;

procedure TMainForm.ShowThemeMenu;
var
  PointValue: TPoint;
begin
  BuildThemePanel;
  if FThemePanel.Visible then
  begin
    FThemePanel.Hide;
    Exit;
  end;
  if Assigned(FCommandPopup) and FCommandPopup.Visible then
    FCommandPopup.Hide;
  // 2026-11-14：恢复备份或从其他入口改主题后，重开面板同步真实配置且不触发编辑事件。
  FThemeUseSkin.OnClick := nil;
  FThemeUseColor.OnClick := nil;
  FThemeUseImage.OnClick := nil;
  FThemeOpacity.OnChange := nil;
  FThemeOverlayOpacity.OnChange := nil;
  try
    FThemeUseSkin.Checked := SameText(FProfile.SkinMode, 'skin');
    FThemeUseColor.Checked := SameText(FProfile.SkinMode, 'color');
    FThemeUseImage.Checked := SameText(FProfile.SkinMode, 'picture');
    FThemeOpacity.Position := FProfile.WindowAlpha;
    FThemeOverlayOpacity.Position := FProfile.OverlayAlpha;
  finally
    FThemeUseSkin.OnClick := ThemeModeClick;
    FThemeUseColor.OnClick := ThemeModeClick;
    FThemeUseImage.OnClick := ThemeModeClick;
    FThemeOpacity.OnChange := ThemeOpacityChange;
    FThemeOverlayOpacity.OnChange := ThemeOpacityChange;
  end;
  PointValue := ClientToScreen(Point(Max(0, TopButtonRect(1).Left - FThemePanel.ClientWidth + Scaled(22)),
    TopButtonRect(1).Bottom + Scaled(4)));
  FThemePanel.SetBounds(PointValue.X, PointValue.Y, FThemePanel.ClientWidth, FThemePanel.ClientHeight);
  FThemePanel.Show;
  FThemePanel.BringToFront;
  FThemeCanvas.Invalidate;
end;
procedure TMainForm.ThemeMenuClick(Sender: TObject);
begin
  // 2026-11-14：传统主题菜单也明确切回内置皮肤模式。
  FProfile.SkinMode := 'skin';
  if SameText(TMenuItem(Sender).Caption, '蓝天') then FProfile.ThemeId := 'blue-sky'
  else if SameText(TMenuItem(Sender).Caption, '日蚀') then FProfile.ThemeId := 'eclipse'
  else if SameText(TMenuItem(Sender).Caption, '校园') then FProfile.ThemeId := 'school'
  else if SameText(TMenuItem(Sender).Caption, '木纹') then FProfile.ThemeId := 'wood'
  else if SameText(TMenuItem(Sender).Caption, '浅色') then FProfile.ThemeId := 'light-clean'
  else if SameText(TMenuItem(Sender).Caption, '经典绿') then FProfile.ThemeId := 'green-classic'
  else FProfile.ThemeId := 'dark-glass';
  SaveProfile;
  ApplyTheme;
  RefreshItems;
end;

procedure TMainForm.RefreshCategories;
begin
  if CategoryOverflow then
    FCategoryOffset := EnsureRange(FCategoryOffset, 0, Max(0, FProfile.Categories.Count - 1))
  else
    FCategoryOffset := 0;
  if Assigned(FLaunchSurface) then FLaunchSurface.Invalidate;
end;

procedure TMainForm.AddCategory;
var
  Category: TCategory;
  Name: string;
begin
  Name := Prompt('新建栏目', '新栏目');
  if Trim(Name) = '' then Exit;
  Category := TCategory.Create;
  Category.Name := Trim(Name);
  Category.SortOrder := FProfile.Categories.Count;
  FProfile.Categories.Add(Category);
  FCurrentCategoryId := Category.Id;
  FCurrentFolderId := '';
  ClearSelection;
  FCategoryOffset := Max(0, FProfile.Categories.Count - 4);
  SaveProfile;
  RefreshCategories;
  RefreshItems;
end;

// 2026-11-14：栏目三种显示方式真实参与绘制；长标题省略，完整标题由提示显示。
procedure TMainForm.DrawCategoryTab(const Surface: TCanvas; const Bounds: TRect;
  const Category: TCategory);
var
  TextBounds, IconBounds: TRect;
  IconSize, ContentWidth, TextWidth: Integer;
  ShowIcon, ShowText: Boolean;
begin
  ShowIcon := not SameText(Category.DisplayMode, 'text-only');
  ShowText := not SameText(Category.DisplayMode, 'icon-only');
  Surface.Font.Assign(Font);
  Surface.Font.Size := Max(7, Scaled(9));
  Surface.Font.Style := [fsBold];
  Surface.Font.Color := FTheme.Foreground;
  Surface.Brush.Style := bsClear;
  TextBounds := Bounds;
  InflateRect(TextBounds, -Scaled(5), 0);
  IconSize := Scaled(18);
  if ShowIcon then
  begin
    if ShowText then
    begin
      TextWidth := Min(Surface.TextWidth(Category.Name),
        TextBounds.Width - IconSize - Scaled(4));
      ContentWidth := IconSize + Scaled(4) + TextWidth;
      IconBounds.Left := Bounds.Left + (Bounds.Width - ContentWidth) div 2;
    end
    else IconBounds.Left := Bounds.Left + (Bounds.Width - IconSize) div 2;
    IconBounds.Top := Bounds.Top + (Bounds.Height - IconSize) div 2;
    IconBounds.Right := IconBounds.Left + IconSize;
    IconBounds.Bottom := IconBounds.Top + IconSize;
    FCategoryIcons.Draw(Surface, IconBounds, Category.IconName, FTheme.Foreground);
    if ShowText then TextBounds.Left := IconBounds.Right + Scaled(4);
  end;
  if ShowText then
    DrawText(Surface.Handle, PChar(Category.Name), -1, TextBounds,
      DT_CENTER or DT_VCENTER or DT_SINGLELINE or DT_END_ELLIPSIS or DT_NOPREFIX);
end;

// 2026-11-14：按枚举恢复勾选和可用状态；非当前栏目右键始终操作该栏目ID。
procedure TMainForm.ShowCategoryMenu(const Index: Integer; const ScreenPoint: TPoint);
var
  Category: TCategory;
  Command: TCategoryCommand;
  MenuItem: TMenuItem;
begin
  if (Index < 0) or (Index >= FProfile.Categories.Count) then Exit;
  ResetItemDrag;
  FIsSelecting := False;
  Category := FProfile.Categories[Index];
  FCategoryMenuId := Category.Id;
  for var I := 0 to FCategoryMenu.Items.Count - 1 do
  begin
    MenuItem := FCategoryMenu.Items[I];
    if MenuItem.IsLine then Continue;
    Command := TCategoryCommand(MenuItem.Tag);
    MenuItem.Enabled := TCategoryService.CanExecute(FProfile, Category.Id, Command);
    MenuItem.Checked := False;
    case Command of
      ccTextOnly: MenuItem.Checked := SameText(Category.DisplayMode, 'text-only');
      ccIconOnly: MenuItem.Checked := SameText(Category.DisplayMode, 'icon-only');
      ccIconAndText: MenuItem.Checked := not SameText(Category.DisplayMode, 'text-only') and
        not SameText(Category.DisplayMode, 'icon-only');
      ccToggleLock: MenuItem.Checked := Category.IsLocked;
    end;
  end;
  FHideTimer.Enabled := False;
  FCategoryPopupOpen := True;
  try
    FCategoryMenu.Popup(ScreenPoint.X, ScreenPoint.Y);
  finally
    FCategoryPopupOpen := False;
  end;
end;

// 2026-11-14：取消不写入；确认后统一持久化与撤销，删除仅移除启动记录及后代。
procedure TMainForm.CategoryMenuClick(Sender: TObject);
var
  Category: TCategory;
  Name, IconName, SelectedIcon, OldUndo, NextId: string;
  Command: TCategoryCommand;
  Changed: Boolean;
  ItemCount: Integer;
begin
  if not (Sender is TMenuItem) then Exit;
  if (TMenuItem(Sender).Tag < Ord(Low(TCategoryCommand))) or
    (TMenuItem(Sender).Tag > Ord(High(TCategoryCommand))) then Exit;
  Command := TCategoryCommand(TMenuItem(Sender).Tag);
  Category := TCategoryService.Find(FProfile, FCategoryMenuId);
  if not Assigned(Category) then Exit;
  if not TCategoryService.CanExecute(FProfile, Category.Id, Command) then
  begin
    MessageDlg('此栏目当前不能执行该操作。请先解除禁止修改，并至少保留一个栏目。',
      mtInformation, [mbOK], 0);
    Exit;
  end;
  Name := Category.Name;
  IconName := Category.IconName;
  if Command = ccRename then
    if not InputQuery('修改栏目标题', '栏目标题（1至128个字符）：', Name) then Exit;
  if Command = ccChooseIcon then
  begin
    try
      if not ChooseCategoryIcon(Self, IconName, FStore.Root, SelectedIcon) then Exit;
      IconName := SelectedIcon;
    except
      on E: Exception do
      begin
        MessageDlg('图标未应用：' + E.Message, mtWarning, [mbOK], 0);
        Exit;
      end;
    end;
  end;
  if Command = ccDelete then
  begin
    ItemCount := 0;
    for var Item in FProfile.Items do
      if SameText(Item.CategoryId, Category.Id) then Inc(ItemCount);
    if MessageDlg(Format('删除栏目“%s”及其中的%d条启动记录？' + sLineBreak +
      '仅删除栏目和启动记录，不会删除磁盘上的程序、文件或文件夹。' + sLineBreak +
      '删除后可立即按Ctrl+Z撤销。', [Category.Name, ItemCount]),
      mtConfirmation, [mbYes, mbNo], 0, mbNo) <> mrYes then Exit;
  end;
  OldUndo := FUndoSnapshot;
  if Command <> ccToggleLock then SaveUndoSnapshot;
  Changed := False;
  try
    try
      case Command of
        ccRename: Changed := TCategoryService.Rename(FProfile, FCategoryMenuId, Name);
        ccChooseIcon: Changed := TCategoryService.SetIcon(FProfile, FCategoryMenuId, IconName);
        ccTextOnly: Changed := TCategoryService.SetDisplayMode(FProfile, FCategoryMenuId, 'text-only');
        ccIconOnly: Changed := TCategoryService.SetDisplayMode(FProfile, FCategoryMenuId, 'icon-only');
        ccIconAndText: Changed := TCategoryService.SetDisplayMode(FProfile, FCategoryMenuId, 'icon-text');
        ccToggleLock: Changed := TCategoryService.ToggleLock(FProfile, FCategoryMenuId);
        ccDelete:
          begin
            ResetItemDrag;
            ClearSelection;
            NextId := TCategoryService.Delete(FProfile, FCategoryMenuId);
            if SameText(FCurrentCategoryId, FCategoryMenuId) then
            begin
              FCurrentCategoryId := NextId;
              FCurrentFolderId := '';
              FCurrentPage := 0;
            end;
            FPendingCutIds := nil;
            FPendingCutText := '';
            FCategoryOffset := Min(FCategoryOffset, Max(0, FProfile.Categories.Count - 1));
            Changed := True;
          end;
      end;
      if not Changed then Exit;
      ClearIconCache;
      ApplyItemHotkeys;
      SaveProfile;
      RefreshCategories;
      RefreshItems;
    except
      on E: Exception do MessageDlg('栏目操作未完成：' + E.Message, mtWarning, [mbOK], 0);
    end;
  finally
    if not Changed then FUndoSnapshot := OldUndo;
  end;
end;

procedure TMainForm.ImportDroppedFile(const FileName: string);
var
  Item: TLaunchItem;
  Extension: string;
  Shortcut: TShortcutInfo;
  Url: string;
begin
  if not FileExists(FileName) and not DirectoryExists(FileName) then Exit;
  if not CanModifyCategory(FCurrentCategoryId) then Exit;
  if FCurrentCategoryId = '' then
  begin
    if FProfile.Categories.Count = 0 then Exit;
    FCurrentCategoryId := FProfile.Categories[0].Id;
  end;
  Item := TLaunchItem.Create;
  Item.CategoryId := FCurrentCategoryId;
  Item.ParentFolderId := FCurrentFolderId;
  Item.Name := ChangeFileExt(ExtractFileName(ExcludeTrailingPathDelimiter(FileName)), '');
  Extension := LowerCase(ExtractFileExt(FileName));
  if DirectoryExists(FileName) then
  begin
    Item.Target := FileName;
    Item.Kind := lkFolder
  end
  else if (Extension = '.lnk') and TryResolveShortcut(FileName, Shortcut) then
  begin
    Item.Target := Shortcut.Target;
    Item.Arguments := Shortcut.Arguments;
    Item.WorkingDirectory := Shortcut.WorkingDirectory;
    Item.IconPath := Shortcut.IconPath;
    Item.Kind := lkFile;
  end
  else if (Extension = '.url') and TryResolveInternetShortcut(FileName, Url) then
  begin
    Item.Target := Url;
    Item.Kind := lkUrl;
  end
  else
  begin
    Item.Target := FileName;
    Item.Kind := lkFile;
  end;
  Item.SortOrder := FProfile.Items.Count;
  FProfile.Items.Add(Item);
end;

procedure TMainForm.WMDropFiles(var Message: TWMDropFiles);
var
  I, Count: Integer;
  FileName: array[0..MAX_PATH] of Char;
begin
  Count := DragQueryFile(Message.Drop, $FFFFFFFF, nil, 0);
  try
    for I := 0 to Count - 1 do
      if DragQueryFile(Message.Drop, I, FileName, Length(FileName)) > 0 then
        ImportDroppedFile(FileName);
    if Count > 0 then
    begin
      SaveProfile;
      RefreshItems;
    end;
  finally
    DragFinish(Message.Drop);
  end;
end;
procedure TMainForm.ApplyRoundedWindowRegion;
var
  Region: HRGN;
begin
  if not HandleAllocated then Exit;
  Region := CreateRoundRectRgn(0, 0, Width + 1, Height + 1, Scaled(12), Scaled(12));
  if SetWindowRgn(Handle, Region, True) = 0 then
    DeleteObject(Region);
end;
procedure TMainForm.FormResize(Sender: TObject);
var
  SearchRect: TRect;
begin
  ApplyRoundedWindowRegion;
  if Assigned(FSearch) then
  begin
    StopPageSlide;
    SearchRect := SearchBoxRect;
    FSearch.Font.Size := Max(7, Scaled(8));
    FSearch.SetBounds(SearchRect.Left + Scaled(25), SearchRect.Top + Scaled(5),
      SearchRect.Width - Scaled(31), SearchRect.Height - Scaled(10));
  end;
  if FCurrentPage >= PageCount then
    FCurrentPage := Max(0, PageCount - 1);
  if Assigned(FLaunchSurface) then
    FLaunchSurface.Invalidate;
end;
// 2026-11-14：文件夹导航条单独占位，避免与图标或栏目命中区域重叠。
function TMainForm.GridTop: Integer;
begin
  if FCurrentFolderId = '' then Result := Scaled(78)
  else Result := Scaled(108);
end;

// 2026-11-14：同一导航按钮同时作为移出文件夹的拖放目的地。
function TMainForm.FolderNavigationRect(const CloseButton: Boolean): TRect;
begin
  if CloseButton then
    Result := Rect(ClientWidth - Scaled(38), Scaled(75), ClientWidth - Scaled(12), Scaled(101))
  else
    Result := Rect(Scaled(12), Scaled(75), Scaled(38), Scaled(101));
end;

// 2026-11-14：从父链生成完整路径；长路径绘制时使用省略号并保留返回按钮。
function TMainForm.FolderPathCaption: string;
var
  Folder: TLaunchItem;
begin
  Result := '';
  Folder := TItemTree.FindItem(FProfile, FCurrentFolderId);
  while Assigned(Folder) do
  begin
    if Result = '' then Result := Folder.Name else Result := Folder.Name + ' / ' + Result;
    Folder := TItemTree.FindItem(FProfile, Folder.ParentFolderId);
  end;
  for var Category in FProfile.Categories do
    if Category.Id = FCurrentCategoryId then
    begin
      Result := Category.Name + ' / ' + Result;
      Break;
    end;
end;

// 2026-11-14：导航清理旧选择、拖动和搜索状态，每个栏目从自己的根容器开始。
procedure TMainForm.NavigateFolder(const FolderId: string);
var
  Folder: TLaunchItem;
begin
  if FolderId <> '' then
  begin
    Folder := TItemTree.FindItem(FProfile, FolderId);
    if not Assigned(Folder) or not Folder.IsPanelFolder or
      (Folder.CategoryId <> FCurrentCategoryId) then Exit;
  end;
  FCurrentFolderId := FolderId;
  FCurrentPage := 0;
  ClearSelection;
  FSearch.Clear;
  FSearchTimer.Enabled := False;
  RefreshItems;
end;

// 2026-11-14：正常视图只显示直接子项；搜索限定于当前栏目及当前文件夹子树。
procedure TMainForm.RefreshItems;
var
  Item, Folder: TLaunchItem;
  Needle: string;
begin
  Folder := TItemTree.FindItem(FProfile, FCurrentFolderId);
  if (FCurrentFolderId <> '') and (not Assigned(Folder) or
    not Folder.IsPanelFolder or (Folder.CategoryId <> FCurrentCategoryId)) then
    FCurrentFolderId := '';
  StopPageSlide;
  FVisibleItems.Clear;
  Needle := Trim(FSearch.Text).ToLower;
  for Item in FProfile.Items do
    if (Item.CategoryId = FCurrentCategoryId) and
       (((Needle = '') and (Item.ParentFolderId = FCurrentFolderId)) or
        ((Needle <> '') and TItemTree.IsWithin(FProfile, Item, FCurrentFolderId))) and
       ((Needle = '') or (Pos(Needle, Item.Name.ToLower) > 0) or
        (Pos(Needle, Item.Target.ToLower) > 0) or (Pos(Needle, Item.Arguments.ToLower) > 0)) then
      FVisibleItems.Add(Item);
  for var SelectedIndex := FSelectedItems.Count - 1 downto 0 do
    if not FVisibleItems.Contains(FSelectedItems[SelectedIndex]) then
      FSelectedItems.Delete(SelectedIndex);
  FVisibleItems.Sort(TComparer<TLaunchItem>.Construct(
    function(const LeftItem, RightItem: TLaunchItem): Integer
    begin
      Result := LeftItem.SortOrder - RightItem.SortOrder;
    end));
  if not FVisibleItems.Contains(FSelectedItem) then FSelectedItem := nil;
  if not FVisibleItems.Contains(FSelectionAnchor) then FSelectionAnchor := nil;
  FCurrentPage := EnsureRange(FCurrentPage, 0, PageCount - 1);
  FStatus.Caption := Format('  %d 个项目  |  %s', [FVisibleItems.Count, FProfile.ThemeId]);
  FLaunchSurface.Invalidate;
end;

// 2026-11-14：搜索焦点变化重画提示文字，输入内容由真实EDIT独立显示。
procedure TMainForm.SearchFocusChanged(Sender: TObject);
begin
  if Assigned(FLaunchSurface) then FLaunchSurface.Invalidate;
end;

// 2026-11-14：编辑区保留原生复制/选择/IME；搜索结果导航和清空使用明确快捷键。
procedure TMainForm.SearchKeyDown(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if TGlassEdit(FSearch).IsImeCommand(Key) then Exit;
  if Key = VK_ESCAPE then
  begin
    FSearch.Clear;
    FSearchTimer.Enabled := False;
    FCurrentPage := 0;
    RefreshItems;
    ActiveControl := nil;
    Key := 0;
  end
  else if (Key = VK_RETURN) and not (ssCtrl in Shift) then
  begin
    FSearchTimer.Enabled := False;
    RefreshItems;
    if not Assigned(FSelectedItem) and (FVisibleItems.Count > 0) then
      SetSingleSelection(FVisibleItems[0]);
    LaunchItem(FSelectedItem);
    Key := 0;
  end
  else if (Key = VK_UP) or (Key = VK_DOWN) then
  begin
    var Index := FVisibleItems.IndexOf(FSelectedItem);
    if Key = VK_DOWN then Inc(Index) else Dec(Index);
    if FVisibleItems.Count > 0 then
      SelectVisibleItem(EnsureRange(Index, 0, FVisibleItems.Count - 1));
    Key := 0;
  end;
end;

// 2026-11-14：输入变化后延迟过滤，组合文字通过真实编辑框显示而不是隐藏的1像素控件。
procedure TMainForm.SearchChange(Sender: TObject);
begin
  FSearchTimer.Enabled := False;
  FSearchTimer.Enabled := True;
end;

procedure TMainForm.SearchTimerTimer(Sender: TObject);
begin
  if TGlassEdit(FSearch).Composing then Exit;
  FSearchTimer.Enabled := False;
  FCurrentPage := 0;
  RefreshItems;
end;

// 2026-11-14：输入提示窗口的确认入口复用圆角按钮。
function TMainForm.Prompt(const Caption, Initial: string): string;
var
  Form: TForm;
  Edit: TEdit;
  Ok: TButton;
begin
  Result := '';
  Form := TForm.Create(Self);
  try
    Form.Caption := Caption;
    Form.Position := poOwnerFormCenter;
    Form.ClientWidth := 360;
    Form.ClientHeight := 82;
    Edit := TEdit.Create(Form);
    Edit.Parent := Form;
    Edit.Align := alTop;
    Edit.Text := Initial;
    Edit.SelectAll;
    Ok := TUiButton.Create(Form);
    Ok.Parent := Form;
    Ok.Caption := '确定';
    Ok.ModalResult := mrOk;
    Ok.Top := 42;
    Ok.Left := 272;
    if Form.ShowModal = mrOk then Result := Trim(Edit.Text);
  finally
    Form.Free;
  end;
end;

// 2026-11-14：普通项目与热键共用完整编辑器；普通项目允许不设置热键。
function EditLaunchItemDialog(const Owner: TComponent; const Item: TLaunchItem): Boolean;
begin
  Result := EditHotkeyDialog(Owner, Item, False);
end;
// 2026-11-14：设置热键在父窗口内录入，确定才提交，取消不会提前改写配置。
// 2026-12-18：读取并应用设置页选项，启动项修改失败时保留配置并提示。
procedure TMainForm.ShowSettingsDialog;
var
  Dialog: TForm;
  Pages: TPageControl;
  BasicPage, OtherPage: TTabSheet;
  StartupCheck, TopCheck, AutoHideCheck, StartHideCheck, RunHideCheck, SingleClickCheck, CenterCheck: TCheckBox;
  ComboValue: TComboBox;
  OkButton, CancelButton, ButtonValue: TButton;
  HotkeyEdit: THotkeyCaptureEdit;
  HotkeyEnabledCheck: TCheckBox;
  HotkeyChanged: Boolean;
  function AddCheck(const Parent: TWinControl; const TextValue: string; const LeftValue, TopValue: Integer): TCheckBox;
  begin
    Result := TCheckBox.Create(Dialog);
    Result.Parent := Parent;
    Result.Caption := TextValue;
    Result.Font.Color := clWindowText;
    Result.SetBounds(LeftValue, TopValue, 180, 22);
  end;
  function AddLabel(const Parent: TWinControl; const TextValue: string; const LeftValue, TopValue: Integer): TLabel;
  begin
    Result := TLabel.Create(Dialog);
    Result.Parent := Parent;
    Result.Caption := TextValue;
    Result.Font.Color := clWindowText;
    Result.SetBounds(LeftValue, TopValue, 110, 22);
  end;
begin
  Dialog := TForm.Create(Self);
  try
    Dialog.Caption := '设置';
    Dialog.BorderStyle := bsDialog;
    Dialog.Position := poOwnerFormCenter;
    Dialog.ClientWidth := 424;
    Dialog.ClientHeight := 318;
    Dialog.Color := RGB(52, 52, 52);
    Dialog.Font.Name := 'Microsoft YaHei UI';
    Pages := TPageControl.Create(Dialog);
    Pages.Parent := Dialog;
    Pages.SetBounds(8, 8, 408, 250);
    BasicPage := TTabSheet.Create(Dialog);
    BasicPage.PageControl := Pages;
    BasicPage.Caption := '基本';
    OtherPage := TTabSheet.Create(Dialog);
    OtherPage.PageControl := Pages;
    OtherPage.Caption := '其他';
    StartupCheck := AddCheck(BasicPage, '开机启动本软件', 18, 18);
    StartupCheck.Checked := IsStartupEnabled;
    TopCheck := AddCheck(BasicPage, '窗口总在最上', 18, 48);
    TopCheck.Checked := FProfile.AlwaysOnTop;
    AutoHideCheck := AddCheck(BasicPage, '靠边自动隐藏', 18, 78);
    AutoHideCheck.Checked := FProfile.AutoHide;
    CenterCheck := AddCheck(BasicPage, '窗口居中显示', 18, 108);
    CenterCheck.Checked := FProfile.ShowAtCenter;
    StartHideCheck := AddCheck(BasicPage, '启动后隐藏界面', 220, 18);
    StartHideCheck.Checked := FProfile.StartHide;
    RunHideCheck := AddCheck(BasicPage, '运行程序后隐藏界面', 220, 48);
    RunHideCheck.Checked := FProfile.RunHide;
    SingleClickCheck := AddCheck(BasicPage, '单击运行模式', 220, 78);
    SingleClickCheck.Checked := FProfile.SingleClickRun;
    AddLabel(BasicPage, '显示/隐藏热键：', 18, 148);
    HotkeyEdit := THotkeyCaptureEdit.Create(Dialog);
    HotkeyEdit.Parent := BasicPage;
    HotkeyEdit.SetBounds(130, 144, 230, 25);
    HotkeyEdit.SetHotkey(FProfile.ShowHotkeyModifiers, FProfile.ShowHotkeyKey);
    HotkeyEdit.Hint := '按组合键录入；Esc 清空';
    HotkeyEdit.ShowHint := True;
    HotkeyEnabledCheck := AddCheck(BasicPage, '启用显示/隐藏热键', 18, 182);
    HotkeyEnabledCheck.Checked := FProfile.ShowHotkeyEnabled;
    AddLabel(OtherPage, '语言：', 18, 18);
    ComboValue := TComboBox.Create(Dialog);
    ComboValue.Parent := OtherPage;
    ComboValue.Style := csDropDownList;
    ComboValue.Items.Add('简体中文');
    ComboValue.ItemIndex := 0;
    ComboValue.Enabled := False;
    ComboValue.Hint := '当前版本提供简体中文界面';
    ComboValue.ShowHint := True;
    ComboValue.SetBounds(126, 16, 165, 24);
    AddLabel(OtherPage, '性能模式：', 18, 52);
    ComboValue := TComboBox.Create(Dialog);
    ComboValue.Parent := OtherPage;
    ComboValue.Style := csDropDownList;
    ComboValue.Items.Add('平衡');
    ComboValue.Items.Add('高性能');
    ComboValue.ItemIndex := 0;
    ComboValue.Enabled := False;
    ComboValue.Hint := '性能档位尚未启用；当前使用统一缓存策略';
    ComboValue.ShowHint := True;
    ComboValue.SetBounds(126, 50, 165, 24);
    AddLabel(OtherPage, '数据与配置：', 18, 92);
    ButtonValue := TUiButton.Create(Dialog);
    ButtonValue.Parent := OtherPage;
    ButtonValue.Caption := '备份';
    ButtonValue.SetBounds(126, 88, 78, 26);
    ButtonValue.OnClick := BackupClick;
    ButtonValue := TUiButton.Create(Dialog);
    ButtonValue.Parent := OtherPage;
    ButtonValue.Caption := '恢复';
    ButtonValue.SetBounds(214, 88, 78, 26);
    ButtonValue.OnClick := RestoreClick;
    AddLabel(OtherPage, '其他：', 18, 128);
    ButtonValue := TUiButton.Create(Dialog);
    ButtonValue.Parent := OtherPage;
    ButtonValue.Caption := '创建开始菜单快捷方式';
    ButtonValue.SetBounds(126, 124, 196, 26);
    ButtonValue.OnClick := CreateStartMenuShortcutClick;
    OkButton := TUiButton.Create(Dialog);
    OkButton.Parent := Dialog;
    OkButton.Caption := '确定';
    OkButton.ModalResult := mrOk;
    OkButton.Default := True;
    OkButton.SetBounds(282, 276, 66, 27);
    CancelButton := TUiButton.Create(Dialog);
    CancelButton.Parent := Dialog;
    CancelButton.Caption := '取消';
    CancelButton.ModalResult := mrCancel;
    CancelButton.Cancel := True;
    CancelButton.SetBounds(354, 276, 62, 27);
    if Dialog.ShowModal <> mrOk then Exit;
    if HotkeyEnabledCheck.Checked and
      ((HotkeyEdit.KeyCode = 0) or (HotkeyEdit.Modifiers = 0)) then
    begin
      MessageDlg('启用热键前请录入有效组合键。设置尚未保存。', mtWarning, [mbOK], 0);
      Exit;
    end;
    HotkeyChanged := (FProfile.ShowHotkeyEnabled <> HotkeyEnabledCheck.Checked) or
      (FProfile.ShowHotkeyModifiers <> HotkeyEdit.Modifiers) or
      (FProfile.ShowHotkeyKey <> HotkeyEdit.KeyCode);
    if HotkeyEnabledCheck.Checked and HotkeyChanged then
    begin
      if not RegisterHotKey(Handle, 1999, HotkeyEdit.Modifiers, HotkeyEdit.KeyCode) then
      begin
        MessageDlg('热键已被占用，设置尚未保存。', mtWarning, [mbOK], 0);
        Exit;
      end;
      UnregisterHotKey(Handle, 1999);
    end;
    if StartupCheck.Checked <> IsStartupEnabled then
      try
        if StartupCheck.Checked then EnableStartup else DisableStartup;
      except
        on E: Exception do
        begin
          MessageDlg('开机启动设置失败：' + E.Message, mtError, [mbOK], 0);
          Exit;
        end;
      end;
    FProfile.AlwaysOnTop := TopCheck.Checked;
    FProfile.AutoHide := AutoHideCheck.Checked;
    FProfile.ShowAtCenter := CenterCheck.Checked;
    FProfile.StartHide := StartHideCheck.Checked;
    FProfile.RunHide := RunHideCheck.Checked;
    FProfile.SingleClickRun := SingleClickCheck.Checked;
    FProfile.ShowHotkeyEnabled := HotkeyEnabledCheck.Checked;
    FProfile.ShowHotkeyModifiers := HotkeyEdit.Modifiers;
    FProfile.ShowHotkeyKey := HotkeyEdit.KeyCode;
    if HotkeyChanged then ApplyShowHotkey;
    if FProfile.AlwaysOnTop then FormStyle := fsStayOnTop else FormStyle := fsNormal;
    if FProfile.ShowAtCenter then
    begin
      Position := poScreenCenter;
      Left := (WorkArea.Left + WorkArea.Right - Width) div 2;
      Top := (WorkArea.Top + WorkArea.Bottom - Height) div 2;
    end;
    FHideTimer.Enabled := False;
    SaveProfile;
    FLaunchSurface.Invalidate;
  finally
    Dialog.Free;
  end;
end;
procedure TMainForm.SettingsMenuClick(Sender: TObject);
var
  Command: TAppCommand;
begin
  Command := TAppCommand(CommandTag(Sender));
  if Command = acSettings then
    ShowSettingsDialog
  else if Command = acCheckUpdate then
  begin
    FStatus.Caption := '  更新服务未配置，未执行联机检查。';
    MessageDlg('尚未配置 ICOStart 发布源，当前不能检查更新。', mtInformation, [mbOK], 0);
  end
  else if Command = acFeedback then
    MessageDlg('尚未配置 ICOStart 反馈服务，当前未提交任何建议。', mtInformation, [mbOK], 0)
  else if Command = acHomepage then
    MessageDlg('项目主页地址尚未配置。发布版本将提供正式支持地址。', mtInformation, [mbOK], 0)
  else if Command = acAbout then
    MessageDlg('ICOStart 6' + sLineBreak + 'Delphi 12.3 VCL 启动面板' + sLineBreak +
      '支持透明皮肤、分类、项目快捷方式与系统命令。', mtInformation, [mbOK], 0)
  else if Command = acExit then
  begin
    FExitRequested := True;
    Close;
  end;
end;

procedure TMainForm.AddMenuClick(Sender: TObject);
var
  Dialog: TOpenDialog;
  Item: TLaunchItem;
  Value: string;
  CaptionText, TargetText: string;
  I: Integer;
  function AddSystemItem(const CaptionText, TargetText: string): Boolean;
  begin
    Result := False;
    if FCurrentCategoryId = '' then Exit;
    Item := TLaunchItem.Create;
    try
      Item.CategoryId := FCurrentCategoryId;
      Item.ParentFolderId := FCurrentFolderId;
      Item.Name := CaptionText;
      Item.Target := TargetText;
      Item.Kind := lkSystem;
      Item.SortOrder := FProfile.Items.Count;
      FProfile.Items.Add(Item);
      Item := nil;
      Result := True;
    finally
      Item.Free;
    end;
  end;
begin
  if not CanModifyCategory(FCurrentCategoryId) then Exit;
  case TAppCommand(CommandTag(Sender)) of
    acAddFile:
      begin
        Dialog := TOpenDialog.Create(Self);
        try
          Dialog.Options := Dialog.Options + [ofAllowMultiSelect, ofFileMustExist];
          Dialog.Filter := 'Programs and files|*.exe;*.lnk;*.url;*.*|All files|*.*';
          if not Dialog.Execute then Exit;
          for I := 0 to Dialog.Files.Count - 1 do ImportDroppedFile(Dialog.Files[I]);
          SaveProfile;
          RefreshItems;
        finally
          Dialog.Free;
        end;
      end;
    acAddUrl:
      begin
        Item := TLaunchItem.Create;
        try
          Item.CategoryId := FCurrentCategoryId;
          Item.ParentFolderId := FCurrentFolderId;
          Item.Name := '新网址';
          Item.Target := 'https://';
          Item.Kind := lkUrl;
          Item.SortOrder := FProfile.Items.Count;
          if not EditLaunchItemDialog(Self, Item) then Exit;
          FProfile.Items.Add(Item);
          Item := nil;
          SaveProfile;
          RefreshItems;
        finally
          Item.Free;
        end;
      end;
    acAddSystem:
      begin
        if not ChooseHotkeySystemFunction(CaptionText, TargetText) then Exit;
        if AddSystemItem(CaptionText, TargetText) then
        begin
          SaveProfile;
          RefreshItems;
        end;
      end;
    acCreateFolder:
      begin
        Value := '新文件夹';
        if not InputQuery('创建面板文件夹', '文件夹名称：', Value) or (Trim(Value) = '') then Exit;
        SaveUndoSnapshot;
        Item := TItemTree.CreateFolder(FProfile, FCurrentCategoryId, FCurrentFolderId, Value);
        SetSingleSelection(Item);
        SaveProfile;
        RefreshItems;
      end;
    acImportShortcut:
      begin
        Dialog := TOpenDialog.Create(Self);
        try
          Dialog.Filter := '快捷方式|*.lnk;*.url|All files|*.*';
          if not Dialog.Execute then Exit;
          ImportDroppedFile(Dialog.FileName);
          SaveProfile;
          RefreshItems;
        finally
          Dialog.Free;
        end;
      end;
  end;
end;

// 2026-11-14：热键管理的新增、编辑、删除与关闭按钮统一外观，沿用现有模态结果。
procedure TMainForm.ShowHotkeyManager;
var
  Dialog: TForm;
  List: TListView;
  AddButton, EditButton, DeleteButton, CloseButton: TButton;
  HeaderLabel: TLabel;
  Row: TListItem;
  Item: TLaunchItem;
  ResultCode: Integer;
  procedure RefreshList;
  var
    HotkeyItem: TLaunchItem;
  begin
    List.Items.BeginUpdate;
    try
      List.Items.Clear;
      Row := List.Items.Add;
      Row.Caption := HotkeyCaption(FProfile.ShowHotkeyModifiers, FProfile.ShowHotkeyKey);
      Row.SubItems.Add('显示或唤出 ICOStart 面板');
      Row.SubItems.Add(BoolToStr(FProfile.ShowHotkeyEnabled, True));
      Row.Data := nil;
      for HotkeyItem in FProfile.Items do
        if HotkeyItem.HotkeyEnabled then
        begin
          Row := List.Items.Add;
          Row.Caption := HotkeyCaption(HotkeyItem.HotkeyModifiers, HotkeyItem.HotkeyKey);
          Row.SubItems.Add(HotkeyItem.Name);
          Row.SubItems.Add('已启用');
          Row.Data := HotkeyItem;
        end;
    finally
      List.Items.EndUpdate;
    end;
  end;
  function SelectedItem: TLaunchItem;
  begin
    Result := nil;
    if Assigned(List.Selected) then Result := TLaunchItem(List.Selected.Data);
  end;
begin
  Dialog := TForm.Create(Self);
  try
    Dialog.Caption := '';
    Dialog.BorderStyle := bsNone;
    Dialog.Position := poOwnerFormCenter;
    Dialog.ClientWidth := 590;
    Dialog.ClientHeight := 380;
    Dialog.Color := RGB(42, 42, 42);
    Dialog.Font.Name := 'Microsoft YaHei UI';
    HeaderLabel := TLabel.Create(Dialog);
    HeaderLabel.Parent := Dialog;
    HeaderLabel.Caption := '热键管理';
    HeaderLabel.Font.Color := clWhite;
    HeaderLabel.Font.Style := [fsBold];
    HeaderLabel.Color := RGB(31, 31, 31);
    HeaderLabel.Transparent := False;
    HeaderLabel.Layout := tlCenter;
    HeaderLabel.SetBounds(0, 0, 590, 38);
    HeaderLabel.OnMouseDown := CustomDialogHeaderMouseDown;
    AddButton := TUiButton.Create(Dialog);
    AddButton.Parent := Dialog;
    AddButton.Caption := '添加热键';
    AddButton.ModalResult := mrRetry;
    AddButton.SetBounds(14, 50, 92, 28);
    EditButton := TUiButton.Create(Dialog);
    EditButton.Parent := Dialog;
    EditButton.Caption := '编辑';
    EditButton.ModalResult := mrYes;
    EditButton.SetBounds(114, 50, 70, 28);
    DeleteButton := TUiButton.Create(Dialog);
    DeleteButton.Parent := Dialog;
    DeleteButton.Caption := '删除';
    DeleteButton.ModalResult := mrNo;
    DeleteButton.SetBounds(192, 50, 70, 28);
    CloseButton := TUiButton.Create(Dialog);
    CloseButton.Parent := Dialog;
    CloseButton.Caption := '关闭';
    CloseButton.ModalResult := mrClose;
    CloseButton.SetBounds(496, 338, 80, 28);
    List := TListView.Create(Dialog);
    List.Parent := Dialog;
    List.ViewStyle := vsReport;
    List.ReadOnly := True;
    List.RowSelect := True;
    List.GridLines := True;
    List.Color := RGB(53, 53, 53);
    List.Font.Color := clWhite;
    List.SetBounds(14, 90, 562, 232);
    List.Columns.Add.Caption := '热键';
    List.Columns[0].Width := 170;
    List.Columns.Add.Caption := '快捷方式';
    List.Columns[1].Width := 286;
    List.Columns.Add.Caption := '状态';
    List.Columns[2].Width := 90;
    repeat
      RefreshList;
      ResultCode := Dialog.ShowModal;
      if ResultCode = mrRetry then
      begin
        if not CanModifyCategory(FCurrentCategoryId) then Continue;
        Item := TLaunchItem.Create;
        try
          Item.CategoryId := FCurrentCategoryId;
          if Item.CategoryId = '' then Item.CategoryId := FProfile.Categories[0].Id;
          if Item.CategoryId = FCurrentCategoryId then Item.ParentFolderId := FCurrentFolderId;
          Item.Name := '新快捷方式';
          Item.Target := TPath.Combine(GetEnvironmentVariable('WINDIR'), 'explorer.exe');
          Item.SortOrder := FProfile.Items.Count;
          if EditHotkeyDialog(Dialog, Item) then
          begin
            if (Pos('http://', LowerCase(Item.Target)) = 1) or (Pos('https://', LowerCase(Item.Target)) = 1) then Item.Kind := lkUrl;
            FProfile.Items.Add(Item);
            Item := nil;
            ApplyItemHotkeys;
            SaveProfile;
            RefreshItems;
          end;
        finally
          Item.Free;
        end;
      end
      else if ResultCode = mrYes then
      begin
        Item := SelectedItem;
        if Assigned(Item) and not CanModifyCategory(Item.CategoryId) then Continue;
        if Assigned(List.Selected) and not Assigned(Item) then
          ConfigureShowHotkeyClick(Self)
        else if Assigned(Item) and EditHotkeyDialog(Dialog, Item) then
        begin
          ApplyItemHotkeys;
          SaveProfile;
          RefreshItems;
        end;
      end
      else if ResultCode = mrNo then
      begin
        Item := SelectedItem;
        if Assigned(Item) and not CanModifyCategory(Item.CategoryId) then Continue;
        if not Assigned(Item) then
          MessageDlg('显示主面板热键不能删除；请选择“编辑”修改或禁用。', mtInformation, [mbOK], 0)
        else if MessageDlg('删除“' + Item.Name + '”的热键？', mtConfirmation, [mbYes, mbNo], 0) = mrYes then
        begin
          Item.HotkeyEnabled := False;
          Item.HotkeyModifiers := 0;
          Item.HotkeyKey := 0;
          ApplyItemHotkeys;
          SaveProfile;
        end;
      end
      else
        Break;
    until False;
  finally
    Dialog.Free;
  end;
end;

// 2026-11-14：计划任务窗口复用统一按钮及图标关闭入口。
procedure TMainForm.ShowScheduleManager;
var
  Dialog: TForm;
  ActionBox: TComboBox;
  DatePicker, TimePicker: TDateTimePicker;
  LabelValue: TLabel;
  CreateButton, CloseButton: TButton;
  TaskName, TaskCommand, CommandLine: string;
  HeaderLabel: TLabel;
  HeaderClose: TUiButton;
begin
  Dialog := TForm.Create(Self);
  try
    Dialog.Caption := '';
    Dialog.BorderStyle := bsNone;
    Dialog.Position := poOwnerFormCenter;
    Dialog.ClientWidth := 390;
    Dialog.ClientHeight := 220;
    Dialog.Color := RGB(48, 48, 48);
    Dialog.Font.Color := clWhite;
    HeaderLabel := TLabel.Create(Dialog);
    HeaderLabel.Parent := Dialog;
    HeaderLabel.Caption := '计划任务';
    HeaderLabel.Font.Color := clWhite;
    HeaderLabel.Font.Style := [fsBold];
    HeaderLabel.Color := RGB(35, 35, 35);
    HeaderLabel.Transparent := False;
    HeaderLabel.SetBounds(0, 0, 390, 32);
    HeaderLabel.OnMouseDown := CustomDialogHeaderMouseDown;
    HeaderClose := TUiButton.Create(Dialog);
    HeaderClose.Parent := Dialog;
    HeaderClose.Caption := '关闭';
    HeaderClose.Glyph := ugClose;
    HeaderClose.IconOnly := True;
    HeaderClose.Hint := '关闭';
    HeaderClose.ShowHint := True;
    HeaderClose.ModalResult := mrCancel;
    HeaderClose.SetBounds(358, 0, 32, 32);
    LabelValue := TLabel.Create(Dialog);
    LabelValue.Parent := Dialog;
    LabelValue.Caption := '执行操作：';
    LabelValue.Font.Color := clWhite;
    LabelValue.SetBounds(18, 50, 80, 20);
    ActionBox := TComboBox.Create(Dialog);
    ActionBox.Parent := Dialog;
    ActionBox.Style := csDropDownList;
    ActionBox.Items.Add('锁定');
    ActionBox.Items.Add('注销');
    ActionBox.Items.Add('休眠');
    ActionBox.Items.Add('重启');
    ActionBox.Items.Add('关机');
    ActionBox.ItemIndex := 0;
    ActionBox.SetBounds(104, 46, 250, 24);
    LabelValue := TLabel.Create(Dialog);
    LabelValue.Parent := Dialog;
    LabelValue.Caption := '执行日期：';
    LabelValue.Font.Color := clWhite;
    LabelValue.SetBounds(18, 96, 80, 20);
    DatePicker := TDateTimePicker.Create(Dialog);
    DatePicker.Parent := Dialog;
    DatePicker.Date := Date;
    DatePicker.SetBounds(104, 92, 150, 24);
    TimePicker := TDateTimePicker.Create(Dialog);
    TimePicker.Parent := Dialog;
    TimePicker.Kind := dtkTime;
    TimePicker.Time := Now + EncodeTime(0, 5, 0, 0);
    TimePicker.SetBounds(264, 92, 90, 24);
    CreateButton := TUiButton.Create(Dialog);
    CreateButton.Parent := Dialog;
    CreateButton.Caption := '创建计划任务';
    CreateButton.ModalResult := mrOk;
    CreateButton.SetBounds(220, 172, 100, 27);
    CloseButton := TUiButton.Create(Dialog);
    CloseButton.Parent := Dialog;
    CloseButton.Caption := '取消';
    CloseButton.ModalResult := mrCancel;
    CloseButton.SetBounds(328, 172, 54, 27);
    if Dialog.ShowModal <> mrOk then Exit;
    case ActionBox.ItemIndex of
      0: TaskCommand := 'rundll32.exe user32.dll,LockWorkStation';
      1: TaskCommand := 'shutdown.exe /l';
      2: TaskCommand := 'rundll32.exe powrprof.dll,SetSuspendState 0,1,0';
      3: TaskCommand := 'shutdown.exe /r /t 0';
    else
      TaskCommand := 'shutdown.exe /s /t 0';
    end;
    TaskName := 'ICOStart-' + FormatDateTime('yyyymmdd-hhnnss', Now);
    CommandLine := 'schtasks.exe /Create /TN "' + TaskName + '" /TR "' + TaskCommand +
      '" /SC ONCE /SD ' + FormatDateTime('MM/dd/yyyy', DatePicker.Date) +
      ' /ST ' + FormatDateTime('hh:nn', TimePicker.Time) + ' /F';
    if RunCommandLine(CommandLine) then
    begin
      LogEvent(llInfo, 'SCHEDULE-CREATE-001', TaskName + ' ' + ActionBox.Text);
      FStatus.Caption := '  已创建计划任务：' + TaskName;
      MessageDlg('已在 Windows 计划任务中创建：' + TaskName, mtInformation, [mbOK], 0);
    end
    else
      MessageDlg('创建计划任务失败。请确认当前用户有任务计划程序权限。', mtError, [mbOK], 0);
  finally
    Dialog.Free;
  end;
end;

// 2026-11-14：菜单、热键和启动项目复用同一确认与系统执行器。
procedure TMainForm.ExecuteSystemAction(const Action: TSystemAction);
var
  Info: TSystemActionInfo;
  ErrorText: string;
begin
  Info := GetSystemActionInfo(Action);
  if not Info.IsAvailable then
  begin
    MessageDlg(Info.UnavailableReason, mtWarning, [mbOK], 0);
    Exit;
  end;
  if Info.RequiresConfirmation and
    (MessageDlg('确定要' + SystemActionCaption(Action) + '吗？未保存的数据可能丢失。',
      mtConfirmation, [mbYes, mbNo], 0) <> mrYes) then Exit;
  if TryExecuteSystemAction(Action, True, ErrorText) then
    LogEvent(llInfo, Info.AuditEventId, SystemActionCaption(Action) + ' 已请求。')
  else
  begin
    LogEvent(llError, Info.AuditEventId, SystemActionCaption(Action) + ' 请求失败。');
    MessageDlg(SystemActionCaption(Action) + '请求失败：' + ErrorText, mtError, [mbOK], 0);
  end;
end;

procedure TMainForm.PowerMenuClick(Sender: TObject);
begin
  case TAppCommand(CommandTag(Sender)) of
    acLogoff: ExecuteSystemAction(saLogoff);
    acHibernate: ExecuteSystemAction(saHibernate);
    acRestart: ExecuteSystemAction(saRestart);
    acShutdown: ExecuteSystemAction(saShutdown);
  end;
end;
procedure TMainForm.AddItemClick(Sender: TObject);
var
  Item: TLaunchItem;
begin
  if FCurrentCategoryId = '' then Exit;
  if not CanModifyCategory(FCurrentCategoryId) then Exit;
  Item := TLaunchItem.Create;
  try
    Item.CategoryId := FCurrentCategoryId;
    Item.ParentFolderId := FCurrentFolderId;
    Item.Name := 'New item';
    Item.SortOrder := FProfile.Items.Count;
    if not EditLaunchItemDialog(Self, Item) then Exit;
    FProfile.Items.Add(Item);
    Item := nil;
    SaveProfile;
    RefreshItems;
  finally
    Item.Free;
  end;
end;

procedure TMainForm.EditSelectedItem;
begin
  if not Assigned(FSelectedItem) or (FSelectedItems.Count <> 1) then Exit;
  if not CanModifyCategory(FSelectedItem.CategoryId) then Exit;
  if FSelectedItem.IsPanelFolder then
  begin
    RenameSelectedItem;
    Exit;
  end;
  if EditLaunchItemDialog(Self, FSelectedItem) then
  begin
    ClearIconCache;
    ApplyItemHotkeys;
    SaveProfile;
    RefreshItems;
  end;
end;

// 2026-12-18：定位是只读操作，锁定栏目仍允许定位，编辑命令继续受锁定及多选限制。
procedure TMainForm.UpdateItemMenu(Sender: TObject);
var
  Editable, SingleItem: Boolean;
begin
  Editable := False;
  for var Category in FProfile.Categories do
    if Category.Id = FCurrentCategoryId then Editable := not Category.IsLocked;
  SingleItem := (FSelectedItems.Count = 1) and Assigned(FSelectedItem);
  for var I := 0 to FItemMenu.Items.Count - 1 do
    FItemMenu.Items[I].Enabled := Editable;
  FEditItemCommand.Enabled := Editable and SingleItem;
  FRenameItemCommand.Enabled := Editable and SingleItem;
  FGroupItemCommand.Enabled := Editable and (FSearch.Text = '') and (FSelectedItems.Count > 1);
  FLocateItemCommand.Enabled := SingleItem and CanLocateItem(FSelectedItem);
end;

// 2026-12-18：仅在用户点击时访问磁盘，失效路径给出提示，不执行项目或其参数。
procedure TMainForm.OpenItemLocationClick(Sender: TObject);
begin
  if (FSelectedItems.Count <> 1) or not CanLocateItem(FSelectedItem) then Exit;
  try
    OpenItemLocation(FSelectedItem, FProfile);
  except
    on E: Exception do
      MessageDlg('无法打开所在文件夹：' + E.Message, mtWarning, [mbOK], 0);
  end;
end;

procedure TMainForm.EditSelectedItemClick(Sender: TObject);
begin
  EditSelectedItem;
end;

procedure TMainForm.RenameSelectedItem;
var
  Value: string;
begin
  if not Assigned(FSelectedItem) or (FSelectedItems.Count <> 1) then Exit;
  if not CanModifyCategory(FSelectedItem.CategoryId) then Exit;
  Value := Prompt('重命名项目', FSelectedItem.Name);
  if Trim(Value) = '' then Exit;
  SaveUndoSnapshot;
  FSelectedItem.Name := Trim(Value);
  FSelectedItem.UpdatedAtUtc := TTimeZone.Local.ToUniversalTime(Now);
  SaveProfile;
  RefreshItems;
end;

procedure TMainForm.RenameSelectedItemClick(Sender: TObject);
begin
  RenameSelectedItem;
end;

// 2026-11-14：批量删除完整子树，并重建热键映射以清除已释放的项目引用。
procedure TMainForm.DeleteSelectedItem;
var
  Items: TArray<TLaunchItem>;
begin
  if FSelectedItems.Count = 0 then Exit;
  for var Selected in FSelectedItems do
    if not CanModifyCategory(Selected.CategoryId) then Exit;
  Items := TItemTree.Subtree(FProfile, FSelectedItems.ToArray);
  if MessageDlg(Format('删除所选项目及其子项，共 %d 条启动记录？不会删除磁盘文件。',
    [Length(Items)]), mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
  SaveUndoSnapshot;
  TItemTree.Remove(FProfile, FSelectedItems.ToArray);
  ClearSelection;
  FPendingCutIds := nil;
  FPendingCutText := '';
  ClearIconCache;
  ApplyItemHotkeys;
  SaveProfile;
  RefreshItems;
end;

procedure TMainForm.DeleteSelectedItemClick(Sender: TObject);
begin
  DeleteSelectedItem;
end;

const
  ClipboardFormatName = 'ICOStart.LaunchItems.v2';
  LegacyClipboardFormatName = 'ICOStart.LaunchItems.v1';

function ProfileSnapshot(const Profile: TProfile): string;
var
  Json: TJSONObject;
begin
  Json := Profile.ToJson;
  try
    Result := Json.ToJSON;
  finally
    Json.Free;
  end;
end;

procedure TMainForm.SaveUndoSnapshot;
begin
  FUndoSnapshot := ProfileSnapshot(FProfile);
end;

procedure TMainForm.UndoLastChange;
var
  Value: TJSONValue;
begin
  if FUndoSnapshot = '' then Exit;
  for var Category in FProfile.Categories do
    if Category.IsLocked then
    begin
      MessageDlg('请先解除栏目编辑锁后再撤销。', mtInformation, [mbOK], 0);
      Exit;
    end;
  Value := TJSONObject.ParseJSONValue(FUndoSnapshot);
  try
    if not (Value is TJSONObject) then Exit;
    FProfile.FromJson(TJSONObject(Value));
    FCurrentFolderId := '';
    FPendingCutIds := nil;
    FPendingCutText := '';
    FCurrentCategoryId := FProfile.LastCategoryId;
    FCurrentPage := 0;
    ClearSelection;
    ClearIconCache;
    ApplyShowHotkey;
    ApplyItemHotkeys;
    ApplyTheme;
    SaveProfile;
    RefreshCategories;
    RefreshItems;
    FUndoSnapshot := '';
  finally
    Value.Free;
  end;
end;

// 2026-11-14：剪切仅登记待移动记录；取消粘贴或退出程序不会删除原项目。
procedure TMainForm.CopySelectionToClipboard(const Cut: Boolean);
var
  Items: TArray<TLaunchItem>;
  Text: string;
begin
  if Cut then
    for var Selected in FSelectedItems do
      if not CanModifyCategory(Selected.CategoryId) then Exit;
  if FSelectedItems.Count = 0 then Exit;
  Text := ClipboardFormatName + #13#10 + TItemTree.ExportItems(FProfile, FSelectedItems.ToArray);
  Clipboard.AsText := Text;
  FPendingCutIds := nil;
  FPendingCutText := '';
  if Cut then
  begin
    Items := TItemTree.Roots(FProfile, FSelectedItems.ToArray);
    SetLength(FPendingCutIds, Length(Items));
    for var I := 0 to High(Items) do FPendingCutIds[I] := Items[I].Id;
    FPendingCutText := Text;
    FStatus.Caption := '  已剪切，粘贴成功后移动；Esc取消剪切。';
  end;
end;

// 2026-11-14：整批校验后复制，或在原记录仍与剪贴板一致时移动，保留层级及热键一致性。
procedure TMainForm.PasteFromClipboard;
var
  Text, Payload, Snapshot: string;
  Items: TArray<TLaunchItem>;
  MovePending: Boolean;
begin
  if FCurrentCategoryId = '' then Exit;
  if not CanModifyCategory(FCurrentCategoryId) then Exit;
  Text := Clipboard.AsText;
  if Text.StartsWith(ClipboardFormatName + #13#10) then
    Payload := Copy(Text, Length(ClipboardFormatName) + 3, MaxInt)
  else if Text.StartsWith(LegacyClipboardFormatName + #13#10) then
    Payload := Copy(Text, Length(LegacyClipboardFormatName) + 3, MaxInt)
  else Exit;
  try
    MovePending := (Text = FPendingCutText) and (Length(FPendingCutIds) > 0);
    if MovePending then
    begin
      SetLength(Items, Length(FPendingCutIds));
      for var I := 0 to High(Items) do
      begin
        Items[I] := TItemTree.FindItem(FProfile, FPendingCutIds[I]);
        if not Assigned(Items[I]) then MovePending := False;
      end;
      if MovePending then MovePending := TItemTree.ExportItems(FProfile, Items) = Payload;
    end;
    Snapshot := ProfileSnapshot(FProfile);
    if MovePending then TItemTree.Move(FProfile, Items, FCurrentCategoryId, FCurrentFolderId)
    else Items := TItemTree.ImportItems(FProfile, Payload, FCurrentCategoryId, FCurrentFolderId);
    FUndoSnapshot := Snapshot;
    FPendingCutIds := nil;
    FPendingCutText := '';
    ClearSelection;
    for var Item in Items do FSelectedItems.Add(Item);
    if Length(Items) > 0 then
    begin
      FSelectedItem := Items[0];
      FSelectionAnchor := Items[0];
    end;
    ApplyItemHotkeys;
    SaveProfile;
    RefreshItems;
  except
    on E: Exception do
      MessageDlg('粘贴失败：' + E.Message, mtError, [mbOK], 0);
  end;
end;

// 2026-11-14：清理所有图标和分页拖动状态，供取消、导航、恢复及选择清空复用。
procedure TMainForm.ResetItemDrag;
begin
  FItemDragItem := nil;
  FItemDragging := False;
  FItemDragTargetIndex := -1;
  FItemDragDropPart := PartNone;
  FItemDragIntoFolder := False;
  FIsSelecting := False;
  StopPageSlide;
end;

procedure TMainForm.ClearSelection;
begin
  ResetItemDrag;
  FSelectedItems.Clear;
  FSelectedItem := nil;
  FSelectionAnchor := nil;
end;

function TMainForm.IsSelected(const Item: TLaunchItem): Boolean;
begin
  Result := Assigned(Item) and FSelectedItems.Contains(Item);
end;

procedure TMainForm.SetSingleSelection(const Item: TLaunchItem);
begin
  FSelectedItems.Clear;
  if Assigned(Item) then
    FSelectedItems.Add(Item);
  FSelectedItem := Item;
  FSelectionAnchor := Item;
end;

procedure TMainForm.ToggleSelection(const Item: TLaunchItem);
begin
  if not Assigned(Item) then Exit;
  if FSelectedItems.Contains(Item) then
    FSelectedItems.Remove(Item)
  else
    FSelectedItems.Add(Item);
  FSelectedItem := Item;
  if not Assigned(FSelectionAnchor) then
    FSelectionAnchor := Item;
end;

procedure TMainForm.SelectRange(const Item: TLaunchItem);
var
  FirstIndex, LastIndex, I: Integer;
begin
  if not Assigned(Item) then Exit;
  if not Assigned(FSelectionAnchor) then
  begin
    SetSingleSelection(Item);
    Exit;
  end;
  FirstIndex := FVisibleItems.IndexOf(FSelectionAnchor);
  LastIndex := FVisibleItems.IndexOf(Item);
  if (FirstIndex < 0) or (LastIndex < 0) then
  begin
    SetSingleSelection(Item);
    Exit;
  end;
  FSelectedItems.Clear;
  if FirstIndex > LastIndex then
  begin
    I := FirstIndex;
    FirstIndex := LastIndex;
    LastIndex := I;
  end;
  for I := FirstIndex to LastIndex do
    FSelectedItems.Add(FVisibleItems[I]);
  FSelectedItem := Item;
end;
procedure TMainForm.SelectVisibleItem(const Index: Integer);
begin
  if (Index < 0) or (Index >= FVisibleItems.Count) then Exit;
  SetSingleSelection(FVisibleItems[Index]);
  StopPageSlide;
  FCurrentPage := Index div ItemsPerPage;
  FLaunchSurface.Invalidate;
end;

procedure TMainForm.SendTextToForeground(const Value: string);
  procedure PasteChunk(const TextValue: string);
  begin
    if TextValue = '' then Exit;
    Clipboard.AsText := TextValue;
    keybd_event(VK_CONTROL, 0, 0, 0);
    keybd_event(Ord('V'), 0, 0, 0);
    keybd_event(Ord('V'), 0, KEYEVENTF_KEYUP, 0);
    keybd_event(VK_CONTROL, 0, KEYEVENTF_KEYUP, 0);
  end;
  function TokenKey(const Token: string): Word;
  begin
    if SameText(Token, 'Enter') then Exit(VK_RETURN);
    if SameText(Token, 'Tab') then Exit(VK_TAB);
    if SameText(Token, 'Up') then Exit(VK_UP);
    if SameText(Token, 'Down') then Exit(VK_DOWN);
    if SameText(Token, 'Left') then Exit(VK_LEFT);
    if SameText(Token, 'Right') then Exit(VK_RIGHT);
    if SameText(Token, 'Home') then Exit(VK_HOME);
    if SameText(Token, 'End') then Exit(VK_END);
    if SameText(Token, 'PageUp') then Exit(VK_PRIOR);
    if SameText(Token, 'PageDown') then Exit(VK_NEXT);
    if SameText(Token, 'Backspace') then Exit(VK_BACK);
    if SameText(Token, 'Esc') then Exit(VK_ESCAPE);
    if SameText(Token, 'Delete') then Exit(VK_DELETE);
    if SameText(Token, 'CapsLock') then Exit(VK_CAPITAL);
    Result := 0;
  end;
  procedure SendKey(const KeyCode: Word);
  begin
    keybd_event(KeyCode, 0, 0, 0);
    keybd_event(KeyCode, 0, KEYEVENTF_KEYUP, 0);
  end;
var
  PositionValue, TokenEnd: Integer;
  Chunk, Token: string;
  KeyCode: Word;
begin
  PositionValue := 1;
  Chunk := '';
  while PositionValue <= Length(Value) do
  begin
    if Value[PositionValue] = '{' then
    begin
      TokenEnd := PosEx('}', Value, PositionValue + 1);
      if TokenEnd > 0 then
      begin
        Token := Copy(Value, PositionValue + 1, TokenEnd - PositionValue - 1);
        KeyCode := TokenKey(Token);
        if KeyCode <> 0 then
        begin
          PasteChunk(Chunk);
          Chunk := '';
          SendKey(KeyCode);
          PositionValue := TokenEnd + 1;
          Continue;
        end;
      end;
    end;
    Chunk := Chunk + Value[PositionValue];
    Inc(PositionValue);
  end;
  PasteChunk(Chunk);
end;
// 2026-11-14：按请求中的运行方式、环境变量和相对路径执行，失败时保持主界面。
procedure TMainForm.LaunchItem(const Item: TLaunchItem);
var
  Request: TLaunchRequest;
  SystemAction: TSystemAction;
  Link: TSystemLink;
  TemporaryItem: TLaunchItem;
  VolumeInput: TInput;
  VolumeKey: Word;
  MessageResult: DWORD_PTR;
begin
  if not Assigned(Item) then Exit;
  if Item.IsPanelFolder then
  begin
    if not Visible or FIsHiddenAtEdge then Reveal;
    FCurrentCategoryId := Item.CategoryId;
    NavigateFolder(Item.Id);
    Exit;
  end;
  if Item.Target.StartsWith('systemlink:') then
  begin
    if not FindSystemLink(Item.Target, Link) then
    begin
      MessageDlg('系统功能不在当前目录中：' + Item.Target, mtError, [mbOK], 0);
      Exit;
    end;
    case Link.Kind of
      slkPower:
        if TrySystemActionTarget(Link.Target, SystemAction) then ExecuteSystemAction(SystemAction);
      slkLaunch:
        begin
          TemporaryItem := TLaunchItem.Create;
          try
            TemporaryItem.Name := Item.Name;
            TemporaryItem.Target := Link.Target;
            TemporaryItem.Arguments := Link.Arguments;
            TemporaryItem.RunMode := Item.RunMode;
            LaunchItem(TemporaryItem);
          finally
            TemporaryItem.Free;
          end;
        end;
      slkVolume:
        begin
          if Link.Target = '>1+' then VolumeKey := VK_VOLUME_UP
          else if Link.Target = '>1-' then VolumeKey := VK_VOLUME_DOWN
          else VolumeKey := VK_VOLUME_MUTE;
          VolumeInput := Default(TInput);
          VolumeInput.Itype := INPUT_KEYBOARD;
          VolumeInput.ki.wVk := VolumeKey;
          if SendInput(1, VolumeInput, SizeOf(VolumeInput)) = 1 then
          begin
            VolumeInput.ki.dwFlags := KEYEVENTF_KEYUP;
            SendInput(1, VolumeInput, SizeOf(VolumeInput));
          end
          else MessageDlg('系统拒绝了音量操作。', mtError, [mbOK], 0);
        end;
      slkScreenSaver:
        if MessageDlg('确定启动当前屏幕保护吗？', mtConfirmation, [mbYes, mbNo], 0) = mrYes then
          if SendMessageTimeout(Handle, WM_SYSCOMMAND, SC_SCREENSAVE, 0,
            SMTO_ABORTIFHUNG, 2000, @MessageResult) = 0 then
            MessageDlg('屏幕保护请求失败。', mtError, [mbOK], 0);
      slkUnavailable: MessageDlg(Link.UnavailableReason, mtInformation, [mbOK], 0);
    end;
    Exit;
  end;
  if (Item.Kind = lkSystem) and TrySystemActionTarget(Item.Target, SystemAction) then
  begin
    ExecuteSystemAction(SystemAction);
    Exit;
  end;
  if Item.Kind = lkText then
  begin
    SendTextToForeground(Item.Target);
    Exit;
  end;
  if Item.Target = '' then
  begin
    MessageDlg('项目没有可启动的目标。', mtWarning, [mbOK], 0);
    Exit;
  end;
  try
    Request := BuildLaunchRequest(Item, FProfile);
    if ShellExecute(Handle, 'open', PChar(Request.Target), PChar(Request.Arguments),
      PChar(Request.WorkingDirectory), Request.ShowCommand) <= 32 then
      MessageDlg('无法启动：' + Request.Target, mtError, [mbOK], 0)
    else if FProfile.RunHide then Hide;
  except
    on E: Exception do
    begin
      LogException('LAUNCH-REQUEST-001', E);
      MessageDlg('无法启动：' + E.Message, mtError, [mbOK], 0);
    end;
  end;
end;

procedure TMainForm.ToggleTopClick(Sender: TObject);
begin
  FProfile.AlwaysOnTop := not FProfile.AlwaysOnTop;
  if FProfile.AlwaysOnTop then
    FormStyle := fsStayOnTop
  else
    FormStyle := fsNormal;
  SaveProfile;
end;

procedure TMainForm.CloseClick(Sender: TObject);
begin
  Close;
end;

// 2026-11-14：关闭自动隐藏时立即还原展开位置，打开后由持续巡检负责触发。
procedure TMainForm.ToggleAutoHideClick(Sender: TObject);
begin
  FProfile.AutoHide := not FProfile.AutoHide;
  FHideTimer.Enabled := False;
  if not FProfile.AutoHide then StopEdgeAnimation;
  SaveProfile;
  FStatus.Caption := '  自动隐藏：' + BoolToStr(FProfile.AutoHide, True);
end;

procedure TMainForm.TrayOpenClick(Sender: TObject);
begin
  Reveal;
end;

procedure TMainForm.TrayHideClick(Sender: TObject);
begin
  Hide;
end;

procedure TMainForm.TrayExitClick(Sender: TObject);
begin
  FExitRequested := True;
  Close;
end;

procedure TMainForm.TrayDblClick(Sender: TObject);
begin
  Reveal;
end;

procedure TMainForm.BackupClick(Sender: TObject);
var
  Dialog: TSaveDialog;
begin
  Dialog := TSaveDialog.Create(Self);
  try
    Dialog.DefaultExt := 'icostart-backup';
    Dialog.Filter := 'ICOStart 备份|*.icostart-backup';
    Dialog.FileName := 'ICOStart-' + FormatDateTime('yyyymmdd-hhnnss', Now) + '.icostart-backup';
    if not Dialog.Execute then Exit;
    FBackupService.ExportToFile(Dialog.FileName, FProfile);
    FStatus.Caption := '  备份已创建：' + ExtractFileName(Dialog.FileName);
  except
    on E: Exception do
    begin
      LogException('BACKUP-EXPORT-001', E);
      MessageDlg('备份失败：' + E.Message, mtError, [mbOK], 0);
    end;
  end;
  Dialog.Free;
end;

procedure TMainForm.MoveSelectionToCategory(const CategoryId: string);
begin
  if not CanModifyCategory(CategoryId) then Exit;
  for var Selected in FSelectedItems do
    if not CanModifyCategory(Selected.CategoryId) then Exit;
  if (CategoryId = '') or (FSelectedItems.Count = 0) then Exit;
  SaveUndoSnapshot;
  TItemTree.Move(FProfile, FSelectedItems.ToArray, CategoryId, '');
  FCurrentCategoryId := CategoryId;
  FCurrentFolderId := '';
  FCurrentPage := 0;
  SaveProfile;
  RefreshItems;
end;

procedure TMainForm.ApplyShowHotkey;
begin
  UnregisterHotKey(Handle, ShowHotkeyId);
  if not FProfile.ShowHotkeyEnabled then Exit;
  if not RegisterHotKey(Handle, ShowHotkeyId, FProfile.ShowHotkeyModifiers,
    FProfile.ShowHotkeyKey) then
  begin
    FProfile.ShowHotkeyEnabled := False;
    FStatus.Caption := '  显示面板热键已被其他程序占用。';
  end;
end;

procedure TMainForm.ApplyItemHotkeys;
var
  HotkeyId, Index: Integer;
  Item: TLaunchItem;
  HasConflict: Boolean;
begin
  for HotkeyId in FItemHotkeys.Keys do
    UnregisterHotKey(Handle, HotkeyId);
  FItemHotkeys.Clear;
  HasConflict := False;
  Index := 0;
  for Item in FProfile.Items do
  begin
    Inc(Index);
    if not Item.HotkeyEnabled or (Item.HotkeyKey = 0) or
       (Item.HotkeyModifiers = 0) then
      Continue;
    HotkeyId := 2000 + Index;
    if RegisterHotKey(Handle, HotkeyId, Item.HotkeyModifiers, Item.HotkeyKey) then
      FItemHotkeys.Add(HotkeyId, Item)
    else
      HasConflict := True;
  end;
  if HasConflict then
    FStatus.Caption := '  部分快捷方式热键已被其他程序或现有热键占用。';
end;

// 2026-11-14：显示热键使用组合键录入；检测冲突后提交，取消不产生副作用。
procedure TMainForm.ConfigureShowHotkeyClick(Sender: TObject);
var
  Dialog: TForm;
  Capture: THotkeyCaptureEdit;
  EnabledCheck: TCheckBox;
  Button: TButton;
  Changed: Boolean;
begin
  Dialog := TForm.Create(Self);
  try
    Dialog.Caption := '显示/隐藏热键';
    Dialog.BorderStyle := bsDialog;
    Dialog.Position := poOwnerFormCenter;
    Dialog.ClientWidth := 320;
    Dialog.ClientHeight := 142;
    Capture := THotkeyCaptureEdit.Create(Dialog);
    Capture.Parent := Dialog;
    Capture.SetBounds(20, 20, 280, 26);
    Capture.SetHotkey(FProfile.ShowHotkeyModifiers, FProfile.ShowHotkeyKey);
    EnabledCheck := TCheckBox.Create(Dialog);
    EnabledCheck.Parent := Dialog;
    EnabledCheck.Caption := '启用热键（Esc 清空组合键）';
    EnabledCheck.Checked := FProfile.ShowHotkeyEnabled;
    EnabledCheck.SetBounds(20, 57, 280, 22);
    Button := TUiButton.Create(Dialog);
    Button.Parent := Dialog;
    Button.Caption := '确定';
    Button.ModalResult := mrOk;
    Button.SetBounds(144, 100, 72, 27);
    Button := TUiButton.Create(Dialog);
    Button.Parent := Dialog;
    Button.Caption := '取消';
    Button.ModalResult := mrCancel;
    Button.Cancel := True;
    Button.SetBounds(228, 100, 72, 27);
    if Dialog.ShowModal <> mrOk then Exit;
    if EnabledCheck.Checked and ((Capture.KeyCode = 0) or (Capture.Modifiers = 0)) then
    begin
      MessageDlg('启用前请录入有效组合键。', mtWarning, [mbOK], 0);
      Exit;
    end;
    Changed := (Capture.KeyCode <> FProfile.ShowHotkeyKey) or
      (Capture.Modifiers <> FProfile.ShowHotkeyModifiers) or not FProfile.ShowHotkeyEnabled;
    if EnabledCheck.Checked and Changed then
    begin
      if not RegisterHotKey(Handle, 1999, Capture.Modifiers, Capture.KeyCode) then
      begin
        MessageDlg('热键已被占用，原设置已保留。', mtWarning, [mbOK], 0);
        Exit;
      end;
      UnregisterHotKey(Handle, 1999);
    end;
    FProfile.ShowHotkeyEnabled := EnabledCheck.Checked;
    FProfile.ShowHotkeyModifiers := Capture.Modifiers;
    FProfile.ShowHotkeyKey := Capture.KeyCode;
    ApplyShowHotkey;
    SaveProfile;
  finally
    Dialog.Free;
  end;
end;
procedure TMainForm.CreateStartMenuShortcutClick(Sender: TObject);
var
  ProgramsPath, ShortcutPath: string;
begin
  ProgramsPath := TPath.Combine(GetEnvironmentVariable('APPDATA'),
    'Microsoft\Windows\Start Menu\Programs\ICOStart');
  ShortcutPath := TPath.Combine(ProgramsPath, 'ICOStart.lnk');
  CreateApplicationShortcut(ShortcutPath, ParamStr(0), '--show');
  FStatus.Caption := '  Start Menu shortcut created.';
end;
procedure TMainForm.ToggleStartupClick(Sender: TObject);
begin
  if IsStartupEnabled then
    DisableStartup
  else
    EnableStartup;
  FStatus.Caption := '  Startup: ' + BoolToStr(IsStartupEnabled, True);
end;

procedure TMainForm.RepairStartupClick(Sender: TObject);
begin
  RepairStartup;
  FStatus.Caption := '  Startup repaired.';
end;
procedure TMainForm.MoveSelectionMenuClick(Sender: TObject);
begin
  MoveSelectionToCategory(TMenuItem(Sender).Hint);
end;

procedure TMainForm.SortUpClick(Sender: TObject);
begin
  SortSelection(-1);
end;

procedure TMainForm.SortDownClick(Sender: TObject);
begin
  SortSelection(1);
end;
procedure TMainForm.MoveSelectionClick(Sender: TObject);
var
  Menu: TPopupMenu;
  Category: TCategory;
  MenuItem: TMenuItem;
  PointValue: TPoint;
begin
  if FSelectedItems.Count = 0 then Exit;
  Menu := TPopupMenu.Create(Self);
  try
    for Category in FProfile.Categories do
    begin
      MenuItem := TMenuItem.Create(Menu);
      MenuItem.Caption := Category.Name;
      MenuItem.Hint := Category.Id;
      MenuItem.OnClick := MoveSelectionMenuClick;

      Menu.Items.Add(MenuItem);
    end;
    PointValue := Mouse.CursorPos;
    Menu.Popup(PointValue.X, PointValue.Y);
  finally
    Menu.Free;
  end;
end;

// 2026-11-14：拖放支持多选排序、移入/移出文件夹和直接拖至可见栏目。
procedure TMainForm.CommitItemDrag;
var
  CategoryId, FolderId, BeforeId, Snapshot: string;
  Target: TLaunchItem;
begin
  if not Assigned(FItemDragItem) then Exit;
  if not CanModifyCategory(FItemDragItem.CategoryId) then Exit;
  CategoryId := FCurrentCategoryId;
  FolderId := FCurrentFolderId;
  BeforeId := '';
  if (FItemDragDropPart >= PartTabBase) and (FItemDragDropPart < PartDotBase) then
  begin
    CategoryId := FProfile.Categories[FItemDragDropPart - PartTabBase].Id;
    FolderId := '';
  end
  else if FItemDragDropPart = PartFolderBack then
  begin
    Target := TItemTree.FindItem(FProfile, FCurrentFolderId);
    if not Assigned(Target) then Exit;
    FolderId := Target.ParentFolderId;
  end
  else if FItemDragDropPart = PartFolderClose then FolderId := ''
  else if (FItemDragTargetIndex >= 0) and (FItemDragTargetIndex < FVisibleItems.Count) then
  begin
    Target := FVisibleItems[FItemDragTargetIndex];
    if IsSelected(Target) then Exit;
    if FItemDragIntoFolder then FolderId := Target.Id
    else
    begin
      if FSearch.Text <> '' then Exit;
      FolderId := Target.ParentFolderId;
      BeforeId := Target.Id;
      // 向后拖动插在目标之后，向前拖动插在目标之前。
      if FVisibleItems.IndexOf(FItemDragItem) < FItemDragTargetIndex then
      begin
        BeforeId := '';
        for var I := FItemDragTargetIndex + 1 to FVisibleItems.Count - 1 do
          if not IsSelected(FVisibleItems[I]) then
          begin
            BeforeId := FVisibleItems[I].Id;
            Break;
          end;
      end;
    end;
  end
  else Exit;
  try
    Snapshot := ProfileSnapshot(FProfile);
    TItemTree.Move(FProfile, FSelectedItems.ToArray, CategoryId, FolderId, BeforeId);
    FUndoSnapshot := Snapshot;
    FCurrentCategoryId := CategoryId;
    FCurrentFolderId := FolderId;
    FSearch.Clear;
    FSearchTimer.Enabled := False;
    SaveProfile;
    RefreshItems;
  except
    on E: Exception do MessageDlg('无法移动：' + E.Message, mtInformation, [mbOK], 0);
  end;
end;

// 2026-11-14：所选同级项目整体调整顺序，保留各自的内部子树。
procedure TMainForm.SortSelection(const MoveDelta: Integer);
begin
  if (FSelectedItems.Count = 0) or (MoveDelta = 0) then Exit;
  if FSearch.Text <> '' then Exit;
  if not CanModifyCategory(FCurrentCategoryId) then Exit;
  try
    SaveUndoSnapshot;
    TItemTree.Step(FProfile, FSelectedItems.ToArray, MoveDelta);
    SaveProfile;
    RefreshItems;
  except
    on E: Exception do MessageDlg(E.Message, mtInformation, [mbOK], 0);
  end;
end;

// 2026-11-14：即时命名后归组，取消不改数据；快照可撤销整个组合操作。
procedure TMainForm.GroupSelectionClick(Sender: TObject);
var
  Name: string;
  Folder: TLaunchItem;
begin
  if (FSelectedItems.Count = 0) or not CanModifyCategory(FCurrentCategoryId) then Exit;
  Name := '新文件夹';
  if not InputQuery('组合为面板文件夹', '文件夹名称：', Name) or (Trim(Name) = '') then Exit;
  try
    SaveUndoSnapshot;
    Folder := TItemTree.GroupSelection(FProfile, FSelectedItems.ToArray, Name);
    SetSingleSelection(Folder);
    ActiveControl := nil;
    SaveProfile;
    RefreshItems;
  except
    on E: Exception do MessageDlg(E.Message, mtInformation, [mbOK], 0);
  end;
end;
procedure TMainForm.ConfigureBackgroundClick(Sender: TObject);
var
  Dialog: TOpenDialog;
  ColorDialog: TColorDialog;
  ModeText, AlphaText: string;
begin
  Dialog := TOpenDialog.Create(Self);
  try
    Dialog.Filter := 'Image files|*.bmp;*.png;*.jpg;*.jpeg|All files|*.*';
    Dialog.FileName := FProfile.CustomBackgroundPath;
    if Dialog.Execute then
      FProfile.CustomBackgroundPath := Dialog.FileName;
  finally
    Dialog.Free;
  end;
  ModeText := FProfile.BackgroundMode;
  if InputQuery('Custom background', 'Mode: fill, fit, or tile', ModeText) then
  begin
    ModeText := LowerCase(Trim(ModeText));
    if (ModeText <> 'fill') and (ModeText <> 'fit') and (ModeText <> 'tile') then
      raise Exception.Create('Background mode must be fill, fit, or tile.');
    FProfile.BackgroundMode := ModeText;
  end;
  ColorDialog := TColorDialog.Create(Self);
  try
    ColorDialog.Color := FProfile.OverlayColor;
    if ColorDialog.Execute then FProfile.OverlayColor := ColorDialog.Color;
  finally
    ColorDialog.Free;
  end;
  AlphaText := IntToStr(FProfile.OverlayAlpha);
  if InputQuery('Custom background', 'Overlay alpha (0-255)', AlphaText) then
    FProfile.OverlayAlpha := EnsureRange(StrToIntDef(AlphaText, FProfile.OverlayAlpha), 0, 255);
  SaveProfile;
  ApplyTheme;
end;
procedure TMainForm.RestoreClick(Sender: TObject);
var
  Dialog: TOpenDialog;
  Area: TRect;
  RestoredWidth, RestoredHeight: Integer;
begin
  Dialog := TOpenDialog.Create(Self);
  try
    Dialog.DefaultExt := 'icostart-backup';
    Dialog.Filter := '支持的备份|*.icostart-backup;*.vbk6|VStart6 备份|*.vbk6|ICOStart 备份|*.icostart-backup';
    if not Dialog.Execute then Exit;
    if MessageDlg('恢复会替换当前配置，是否继续？', mtConfirmation, [mbYes, mbNo], 0) <> mrYes then Exit;
    FBackupService.ImportFromFile(Dialog.FileName, FProfile);
    // 2026-11-14：恢复后清除旧选择与缓存，重新注册热键并应用窗口状态。
    ClearSelection;
    FCurrentFolderId := '';
    FPendingCutIds := nil;
    FPendingCutText := '';
    FUndoSnapshot := '';
    ClearIconCache;
    FCurrentCategoryId := FProfile.LastCategoryId;
    FCurrentPage := 0;
    Area := WorkArea;
    RestoredWidth := EnsureRange(FProfile.PanelWidth, Constraints.MinWidth, Area.Width);
    RestoredHeight := EnsureRange(FProfile.PanelHeight, Constraints.MinHeight, Area.Height);
    SetBounds(EnsureRange(FProfile.PanelLeft, Area.Left, Area.Right - RestoredWidth),
      EnsureRange(FProfile.PanelTop, Area.Top, Area.Bottom - RestoredHeight),
      RestoredWidth, RestoredHeight);
    if FProfile.AlwaysOnTop then FormStyle := fsStayOnTop else FormStyle := fsNormal;
    if FProfile.ShowAtCenter then
    begin
      Left := (Area.Left + Area.Right - RestoredWidth) div 2;
      Top := (Area.Top + Area.Bottom - RestoredHeight) div 2;
    end;
    ApplyShowHotkey;
    ApplyItemHotkeys;
    ApplyTheme;
    RefreshCategories;
    RefreshItems;
    FStatus.Caption := '  已恢复备份：' + ExtractFileName(Dialog.FileName);
    // 2026-12-18：恢复会替换整份配置，关闭旧值仍在的设置窗，避免随后点确定覆盖恢复结果。
    if Sender is TComponent then
      if TComponent(Sender).Owner is TForm then
        TForm(TComponent(Sender).Owner).ModalResult := mrCancel;
  except
    on E: Exception do
    begin
      LogException('BACKUP-IMPORT-001', E);
      MessageDlg('恢复失败：' + E.Message, mtError, [mbOK], 0);
    end;
  end;
  Dialog.Free;
end;

// 2026-11-14：移出后延迟收起；子控件漏发离开消息时由边缘巡检补偿。
procedure TMainForm.FormMouseLeave(Sender: TObject);
begin
  if FProfile.AutoHide and not FIsHiddenAtEdge then
  begin
    FHideTimer.Interval := 500;
    FHideTimer.Enabled := True;
  end;
end;

// 2026-11-14：进入正在收缩的窗体时从当前位置平滑反向展开。
procedure TMainForm.FormMouseEnter(Sender: TObject);
begin
  FHideTimer.Enabled := False;
  if FIsHiddenAtEdge then RevealFromEdge;
end;

function TMainForm.WorkArea: TRect;
var
  Monitor: HMONITOR;
  Info: MONITORINFO;
begin
  Monitor := MonitorFromWindow(Handle, MONITOR_DEFAULTTONEAREST);
  Info.cbSize := SizeOf(Info);
  if GetMonitorInfo(Monitor, @Info) then
    Result := Info.rcWork
  else
    SystemParametersInfo(SPI_GETWORKAREA, 0, @Result, 0);
end;

// 2026-11-14：启动或反向播放非阻塞滑动；整个动画不改变透明度、大小及焦点。
procedure TMainForm.StartEdgeAnimation(const Target: TPoint;
  const Revealing: Boolean);
var
  Distance, FullDistance, DurationMs: Integer;
begin
  FHideTimer.Enabled := False;
  FEdgeAnimationTimer.Enabled := False;
  Inc(FEdgeAnimationSerial);
  FEdgeRevealing := Revealing;
  Distance := Max(Abs(Target.X - Left), Abs(Target.Y - Top));
  if FHiddenEdge in [EdgeLeft, EdgeRight] then FullDistance := Width
  else FullDistance := Height;
  DurationMs := EnsureRange(MulDiv(220, Distance, Max(1, FullDistance)), 70, 220);
  FEdgeSlide.BeginSlide(Point(Left, Top), Target, GetTickCount64, DurationMs);
  FEdgeAnimationTimer.Enabled := True;
end;

// 2026-11-14：每帧按单调时间计算缓动位置，展开结束后继续巡检鼠标离开。
procedure TMainForm.EdgeAnimationTimerTimer(Sender: TObject);
var
  Tick: UInt64;
  Serial: Cardinal;
  PositionValue: TPoint;
begin
  // 2026-11-14：KillTimer不会清除已排队WM_TIMER；取消后拒绝执行旧帧。
  if not FEdgeAnimationTimer.Enabled or not FIsHiddenAtEdge then Exit;
  Serial := FEdgeAnimationSerial;
  Tick := GetTickCount64;
  PositionValue := FEdgeSlide.PositionAt(Tick);
  SetBounds(PositionValue.X, PositionValue.Y, Width, Height);
  if Serial <> FEdgeAnimationSerial then Exit;
  if not FEdgeSlide.Finished(Tick) then Exit;
  FEdgeAnimationTimer.Enabled := False;
  if FEdgeRevealing then
  begin
    FIsHiddenAtEdge := False;
    FHiddenEdge := EdgeNone;
    FEdgeRevealing := False;
  end;
end;

// 2026-11-14：拖动、缩放、托盘隐藏前结束动画并还原，防止保存半途坐标。
procedure TMainForm.StopEdgeAnimation;
var
  WasHidden: Boolean;
begin
  Inc(FEdgeAnimationSerial);
  if Assigned(FEdgeAnimationTimer) then FEdgeAnimationTimer.Enabled := False;
  if Assigned(FHideTimer) then FHideTimer.Enabled := False;
  WasHidden := FIsHiddenAtEdge;
  FIsHiddenAtEdge := False;
  FEdgeRevealing := False;
  FHiddenEdge := EdgeNone;
  if WasHidden then
    SetBounds(FExpandedBounds.Left, FExpandedBounds.Top,
      FExpandedBounds.Width, FExpandedBounds.Height);
end;

// 2026-11-14：鼠标唤回只提升层次不抢输入焦点，反向动画从实际位置继续。
procedure TMainForm.RevealFromEdge;
begin
  if not FIsHiddenAtEdge or FEdgeRevealing then Exit;
  SetWindowPos(Handle, HWND_TOP, 0, 0, 0, 0,
    SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE);
  StartEdgeAnimation(FExpandedBounds.TopLeft, True);
end;

// 2026-11-14：托盘、热键及重复启动共用展开入口，重新显示后仍支持移开收起。
procedure TMainForm.Reveal;
begin
  FHideTimer.Enabled := False;
  Show;
  WindowState := wsNormal;
  RevealFromEdge;
  BringToFront;
end;

procedure TMainForm.ProcessStartupCommand(const Command: string);
begin
  if SameText(Command, '--show') then
    Reveal
  else if SameText(Command, '--tray') then
    Hide
  else if SameText(Command, '--settings') then
  begin
    Reveal;
    ShowSettingsMenu;
  end;
end;

// 2026-11-14：持续巡检指针，补偿子控件、非客户区及重启后贴边未触发的问题。
procedure TMainForm.EdgeRevealTimerTimer(Sender: TObject);
var
  CursorPoint: TPoint;
  RevealArea: TRect;
begin
  if not Visible or FInSizeMove then Exit;
  if not FProfile.AutoHide then
  begin
    if FIsHiddenAtEdge then StopEdgeAnimation;
    FHideTimer.Enabled := False;
    Exit;
  end;
  if not GetCursorPos(CursorPoint) then Exit;
  if FIsHiddenAtEdge then
  begin
    RevealArea := EdgeRevealArea(FExpandedBounds, FDockedWorkArea,
      FHiddenEdge, Scaled(18));
    if PtInRect(RevealArea, CursorPoint) then RevealFromEdge;
    Exit;
  end;
  if PtInRect(BoundsRect, CursorPoint) then
  begin
    FHideTimer.Enabled := False;
    Exit;
  end;
  if (DetectDockEdge(BoundsRect, WorkArea, Scaled(DockTolerance)) <> EdgeNone) and
    not FHideTimer.Enabled then
  begin
    FHideTimer.Interval := 500;
    FHideTimer.Enabled := True;
  end;
end;

// 2026-11-14：四边均支持延迟滑出；菜单、选择及拖动期间不收缩。
procedure TMainForm.HideTimerTimer(Sender: TObject);
var
  CursorPoint: TPoint;
begin
  FHideTimer.Enabled := False;
  if not FProfile.AutoHide then Exit;
  if not Visible or FIsHiddenAtEdge or FInSizeMove then Exit;
  // 2026-11-14：菜单和模态窗口操作期间暂停贴边收缩，结束后重新检查。
  if FCategoryPopupOpen or (Application.ModalLevel > 0) or
    (Assigned(FCommandPopup) and FCommandPopup.Visible) or
    (Assigned(FThemePanel) and FThemePanel.Visible) then
  begin
    FHideTimer.Enabled := True;
    Exit;
  end;
  // 2026-11-14：子控件切换或弹窗关闭后再次核实指针，仍在主窗内时不收缩。
  if not GetCursorPos(CursorPoint) then Exit;
  if PtInRect(BoundsRect, CursorPoint) or FItemDragging or FIsSelecting or
    (GetCapture <> 0) or (GetAsyncKeyState(VK_LBUTTON) < 0) or
    (GetAsyncKeyState(VK_RBUTTON) < 0) then Exit;
  FDockedWorkArea := WorkArea;
  FHiddenEdge := DetectDockEdge(BoundsRect, FDockedWorkArea, Scaled(DockTolerance));
  FIsHiddenAtEdge := FHiddenEdge <> EdgeNone;
  if not FIsHiddenAtEdge then Exit;
  FExpandedBounds := BoundsRect;
  StartEdgeAnimation(HiddenEdgePosition(FExpandedBounds, FDockedWorkArea,
    FHiddenEdge, Scaled(RevealPixels)), False);
end;

// 2026-12-18：在系统确定拖动锚点前完成展开，避免边缘动画与鼠标同时移动窗体。
procedure TMainForm.WMNCLButtonDown(var Message: TWMNCLButtonDown);
begin
  if FIsHiddenAtEdge and (Message.HitTest = HTCAPTION) then StopEdgeAnimation;
  inherited;
end;

// 2026-12-18：只标记真实移动，拖动期间不改系统给出的矩形，避免窗口被反复拉回。
procedure TMainForm.WMMoving(var Message: TWMMoving);
begin
  if FInSizeMove then FWindowMoving := True;
  inherited;
end;

// 2026-12-18：先暂停隐藏，再以完整展开位置记录拖动起点，包括启动时已贴边的情况。
procedure TMainForm.WMEnterSizeMove(var Message: TMessage);
begin
  FInSizeMove := True;
  StopEdgeAnimation;
  FMoveStartBounds := BoundsRect;
  FWindowMoving := False;
  inherited;
end;

// 2026-12-18：松手时按落点显示器吸附一次，缩放不吸附；保存最终位置后再恢复自动隐藏。
procedure TMainForm.WMExitSizeMove(var Message: TMessage);
var
  Target: TPoint;
begin
  inherited;
  if FWindowMoving then
  begin
    FWindowMoving := False;
    Target := SnapAfterMove(FMoveStartBounds, BoundsRect, WorkArea,
      Scaled(SnapDistance), Scaled(DockTolerance));
    if (Target.X <> Left) or (Target.Y <> Top) then
      SetBounds(Target.X, Target.Y, Width, Height);
  end;
  FInSizeMove := False;
  SaveProfile;
  if not FProfile.AutoHide or FIsHiddenAtEdge then Exit;
  if DetectDockEdge(BoundsRect, WorkArea, Scaled(DockTolerance)) <> EdgeNone then
  begin
    FHideTimer.Enabled := False;
    FHideTimer.Interval := 350;
    FHideTimer.Enabled := True;
  end;
end;

// 2026-12-18：标题拖动区域随 DPI 缩放，保留四周拉伸和按钮原有命中优先级。
procedure TMainForm.WMNCHitTest(var Message: TWMNCHitTest);
var
  PointValue: TPoint;
  WidthValue, HeightValue, ResizeMargin: Integer;
begin
  PointValue := ScreenToClient(Point(Message.XPos, Message.YPos));
  WidthValue := ClientWidth;
  HeightValue := ClientHeight;
  ResizeMargin := Max(ResizeBorder, Scaled(8));
  if (PointValue.X < ResizeMargin) and (PointValue.Y < ResizeMargin) then
    Message.Result := HTTOPLEFT
  else if (PointValue.X >= WidthValue - ResizeMargin) and (PointValue.Y < ResizeMargin) then
    Message.Result := HTTOPRIGHT
  else if (PointValue.X < ResizeMargin) and (PointValue.Y >= HeightValue - ResizeMargin) then
    Message.Result := HTBOTTOMLEFT
  else if (PointValue.X >= WidthValue - ResizeMargin) and (PointValue.Y >= HeightValue - ResizeMargin) then
    Message.Result := HTBOTTOMRIGHT
  else if PointValue.X < ResizeMargin then
    Message.Result := HTLEFT
  else if PointValue.X >= WidthValue - ResizeMargin then
    Message.Result := HTRIGHT
  else if PointValue.Y < ResizeMargin then
    Message.Result := HTTOP
  else if PointValue.Y >= HeightValue - ResizeMargin then
    Message.Result := HTBOTTOM
  else if (PointValue.Y < Scaled(TitleDragHeight)) and (PartAt(PointValue) = PartNone) then
    Message.Result := HTCAPTION
  else
    Message.Result := HTCLIENT;
end;

procedure TMainForm.WMShowMainPanel(var Message: TMessage);
begin
  Reveal;
  Message.Result := 1;
end;
procedure TMainForm.WMHotKey(var Message: TMessage);
var
  Item: TLaunchItem;
begin
  if Message.WParam = ShowHotkeyId then
    Reveal
  else if FItemHotkeys.TryGetValue(Message.WParam, Item) then
  begin
    if Item.PromptOnHotkey and
      (MessageDlg('是否运行“' + Item.Name + '”？', mtConfirmation, [mbYes, mbNo], 0) <> mrYes) then Exit;
    LaunchItem(Item);
  end;
end;

procedure TMainForm.WMCopyData(var Message: TWMCopyData);
var
  Command: string;
begin
  if (Message.CopyDataStruct = nil) or (Message.CopyDataStruct.cbData = 0) then Exit;
  SetString(Command, PChar(Message.CopyDataStruct.lpData),
    Message.CopyDataStruct.cbData div SizeOf(Char));
  ProcessStartupCommand(Trim(Command));
  Message.Result := 1;
end;

procedure TMainForm.WMDpiChanged(var Message: TMessage);
var
  SuggestedBounds: PRect;
begin
  FCurrentDpi := HIWORD(Message.WParam);
  if FCurrentDpi = 0 then FCurrentDpi := 96;
  ClearIconCache;
  SuggestedBounds := PRect(Message.LParam);
  if Assigned(SuggestedBounds) then
    SetBounds(SuggestedBounds^.Left, SuggestedBounds^.Top,
      SuggestedBounds^.Right - SuggestedBounds^.Left,
      SuggestedBounds^.Bottom - SuggestedBounds^.Top);
  FormResize(Self);
end;

procedure TMainForm.WMKeyDown(var Message: TWMKey);
begin
  if FSearch.Focused then
  begin
    // VCL把Enter/Esc等对话键转给主窗；仍按搜索编辑区的IME状态处理。
    if Message.CharCode in [VK_RETURN, VK_ESCAPE, VK_UP, VK_DOWN] then
    begin
      var SearchKey := Word(Message.CharCode);
      SearchKeyDown(FSearch, SearchKey, KeyDataToShiftState(Message.KeyData));
      Message.Result := 0;
      Exit;
    end;
    inherited;
    Exit;
  end;
  if (Message.CharCode = Ord('C')) and (GetKeyState(VK_CONTROL) < 0) then
  begin
    CopySelectionToClipboard(False);
    Exit;
  end;
  if (Message.CharCode = Ord('X')) and (GetKeyState(VK_CONTROL) < 0) then
  begin
    CopySelectionToClipboard(True);
    Exit;
  end;
  if (Message.CharCode = Ord('V')) and (GetKeyState(VK_CONTROL) < 0) then
  begin
    PasteFromClipboard;
    Exit;
  end;
  if (Message.CharCode = Ord('Z')) and (GetKeyState(VK_CONTROL) < 0) then
  begin
    UndoLastChange;
    Exit;
  end;  if (Message.CharCode = Ord('F')) and (GetKeyState(VK_CONTROL) < 0) then
  begin
    FSearch.SetFocus;
    Exit;
  end;
  if (Message.CharCode = Ord('A')) and (GetKeyState(VK_CONTROL) < 0) then
  begin
    FSelectedItems.Clear;
    for var Item in FVisibleItems do FSelectedItems.Add(Item);
    if FVisibleItems.Count > 0 then FSelectedItem := FVisibleItems[0];
    FLaunchSurface.Invalidate;
    Exit;
  end;
  if Message.CharCode = VK_ESCAPE then
  begin
    ResetItemDrag;
    FPendingCutIds := nil;
    FPendingCutText := '';
    if FSearch.Focused and (FSearch.Text <> '') then
    begin
      FSearch.Clear;
      FSearchTimer.Enabled := False;
      FCurrentPage := 0;
      RefreshItems;
      Exit;
    end;
    if FCurrentFolderId <> '' then
    begin
      NavigateFolder('');
      Exit;
    end;
    ClearSelection;
    FLaunchSurface.Invalidate;
    Exit;
  end;
  if (Message.CharCode = VK_BACK) and not FSearch.Focused and (FCurrentFolderId <> '') then
  begin
    var Folder := TItemTree.FindItem(FProfile, FCurrentFolderId);
    if Assigned(Folder) then NavigateFolder(Folder.ParentFolderId);
    Exit;
  end;
  if Message.CharCode = VK_RETURN then
  begin
    LaunchItem(FSelectedItem);
    Exit;
  end;
  if Message.CharCode = VK_F2 then
  begin
    RenameSelectedItem;
    Exit;
  end;
  if Message.CharCode = VK_DELETE then
  begin
    DeleteSelectedItem;
    Exit;
  end;
  if Message.CharCode = VK_UP then
  begin
    if Assigned(FSelectedItem) then
      SelectVisibleItem(Max(0, FVisibleItems.IndexOf(FSelectedItem) - GridColumnCount))
    else if FVisibleItems.Count > 0 then
      SelectVisibleItem(0);
    Exit;
  end;
  if Message.CharCode = VK_DOWN then
  begin
    if Assigned(FSelectedItem) then
      SelectVisibleItem(Min(FVisibleItems.Count - 1, FVisibleItems.IndexOf(FSelectedItem) + GridColumnCount))
    else if FVisibleItems.Count > 0 then
      SelectVisibleItem(0);
    Exit;
  end;
  if (Message.CharCode = VK_LEFT) and (FCurrentPage > 0) then
  begin
    SlideToPage(FCurrentPage - 1);
    Exit;
  end;
  if (Message.CharCode = VK_RIGHT) and (FCurrentPage < PageCount - 1) then
  begin
    SlideToPage(FCurrentPage + 1);
    Exit;
  end;
  inherited;
end;


// 2026-11-14：任何隐藏入口均结束动画并恢复展开坐标；托盘唤回不遗留半屏状态。
procedure TMainForm.DoHide;
begin
  StopPageSlide;
  StopEdgeAnimation;
  inherited;
end;

// 2026-11-14：关闭仍隐藏到托盘，持续巡检保持有效以便再次显示后自动收起。
procedure TMainForm.DoClose(var Action: TCloseAction);
begin
  ResetItemDrag;
  if not FExitRequested then
  begin
    Action := caNone;
    DismissTransientPanels;
    FHideTimer.Enabled := False;
    FTrayIcon.Visible := True;
    Hide;
    Exit;
  end;
  FTrayIcon.Visible := False;
  SaveProfile;
  inherited;
end;

end.
