unit Desktop.ProbeForm;

interface

uses
  System.Classes, System.UITypes, FMX.Types, FMX.Forms, FMX.Controls,
  FMX.Objects, FMX.StdCtrls, FMX.Graphics, FMX.ListBox, FMX.Edit, FMX.Dialogs,
  Domain.Model, Infrastructure.ProfileStore;

type
  TDesktopProbeForm = class(TForm)
  private
    FPanel: TRectangle;
    FStore: TProfileStore;
    FProfile: TProfile;
    FList: TListBox;
    FSearch: TEdit;
    FFolderId: string;
    FUpButton: TButton;
    FCategories: TComboBox;
    procedure ChangeCategory(Sender: TObject);
    procedure EnterFolder(Sender: TObject);
    procedure LeaveFolder(Sender: TObject);
    procedure RebuildCategories;
    procedure FilterItems(Sender: TObject);
    procedure ImportBackup(Sender: TObject);
    procedure ExportBackup(Sender: TObject);
    procedure RelocateItem(Sender: TObject);
    procedure BeginTitleDrag(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Single);
    procedure BeginResize(Sender: TObject; Button: TMouseButton;
      Shift: TShiftState; X, Y: Single);
    procedure ToggleTransparency(Sender: TObject);
    procedure ClosePanel(Sender: TObject);
  public
    constructor Create(AOwner: TComponent); override;
    destructor Destroy; override;
  end;

var
  DesktopProbeForm: TDesktopProbeForm;

implementation

uses
  System.SysUtils, System.IOUtils, System.StrUtils, FMX.Layouts,
  Services.Backup, Services.DesktopBinding, Services.ItemTree;

// 2026-12-06：构建透明窗口，用实际输入事件验证标题拖动、缩放与透明度。
constructor TDesktopProbeForm.Create(AOwner: TComponent);
var
  Header: TRectangle;
  Title, Grip: TText;
  Tools: TLayout;
  CloseButton, AlphaButton: TButton;

  // 2026-12-06：把备份和重新定位操作绑定到工具栏按钮。
  procedure AddAction(const Caption: string; Handler: TNotifyEvent);
  var
    Action: TButton;
  begin
    Action := TButton.Create(Self);
    Action.Parent := Tools;
    Action.Align := TAlignLayout.Left;
    Action.Width := 80;
    Action.Text := Caption;
    Action.OnClick := Handler;
  end;
begin
  inherited CreateNew(AOwner);
  {$IFDEF MSWINDOWS}
  FStore := TProfileStore.Create(TPath.Combine(TPath.GetHomePath, 'ICOStart-DesktopProbe'));
  {$ELSE}
  FStore := TProfileStore.Create;
  {$ENDIF}
  FProfile := FStore.Load;
  Caption := 'ICOStart 桌面验证';
  BorderStyle := TFmxFormBorderStyle.None;
  Transparency := True;
  ClientWidth := 480;
  ClientHeight := 320;
  Position := TFormPosition.ScreenCenter;
  FPanel := TRectangle.Create(Self);
  FPanel.Parent := Self;
  FPanel.Align := TAlignLayout.Client;
  FPanel.XRadius := 12;
  FPanel.YRadius := 12;
  FPanel.Fill.Color := $DF263448;
  FPanel.Stroke.Color := $FF70859F;

  Header := TRectangle.Create(Self);
  Header.Parent := FPanel;
  Header.Align := TAlignLayout.Top;
  Header.Height := 44;
  Header.Fill.Color := $AA263448;
  Header.Stroke.Kind := TBrushKind.None;
  Header.OnMouseDown := BeginTitleDrag;
  CloseButton := TButton.Create(Self);
  CloseButton.Parent := Header;
  CloseButton.Align := TAlignLayout.Right;
  CloseButton.Width := 64;
  CloseButton.Text := '关闭';
  CloseButton.OnClick := ClosePanel;
  Title := TText.Create(Self);
  Title.Parent := Header;
  Title.Align := TAlignLayout.Client;
  Title.HitTest := False;
  Title.Text := Caption;
  Title.TextSettings.FontColor := TAlphaColorRec.White;

  Grip := TText.Create(Self);
  Grip.Parent := FPanel;
  Grip.Align := TAlignLayout.Bottom;
  Grip.Height := 32;
  Grip.Text := '◢';
  Grip.TextSettings.HorzAlign := TTextAlign.Trailing;
  Grip.TextSettings.FontColor := TAlphaColorRec.White;
  Grip.HitTest := True;
  Grip.OnMouseDown := BeginResize;
  AlphaButton := TButton.Create(Self);
  AlphaButton.Parent := FPanel;
  AlphaButton.Align := TAlignLayout.Bottom;
  AlphaButton.Height := 40;
  AlphaButton.Text := '切换面板透明度';
  AlphaButton.OnClick := ToggleTransparency;
  Tools := TLayout.Create(Self);
  Tools.Parent := FPanel;
  Tools.Align := TAlignLayout.Bottom;
  Tools.Height := 32;
  AddAction('恢复备份', ImportBackup);
  AddAction('导出备份', ExportBackup);
  AddAction('重新定位', RelocateItem);
  FUpButton := TButton.Create(Self);
  FUpButton.Parent := Tools;
  FUpButton.Align := TAlignLayout.Left;
  FUpButton.Width := 60;
  FUpButton.Text := '上一级';
  FUpButton.OnClick := LeaveFolder;
  FCategories := TComboBox.Create(Self);
  FCategories.Parent := FPanel;
  FCategories.Align := TAlignLayout.Top;
  FCategories.Position.Y := Header.Height;
  FSearch := TEdit.Create(Self);
  FSearch.Parent := Tools;
  FSearch.Align := TAlignLayout.Right;
  FSearch.Width := 120;
  FSearch.TextPrompt := '搜索';
  FList := TListBox.Create(Self);
  FList.Parent := FPanel;
  FList.Align := TAlignLayout.Client;
  RebuildCategories;
  FSearch.OnChangeTracking := FilterItems;
  FCategories.OnChange := ChangeCategory;
  FList.OnDblClick := EnterFolder;
end;

// 2026-12-06：释放模型及配置存储，视图由窗体管理。
destructor TDesktopProbeForm.Destroy;
begin
  if Assigned(FCategories) then FCategories.OnChange := nil;
  if Assigned(FSearch) then FSearch.OnChangeTracking := nil;
  FProfile.Free;
  FStore.Free;
  inherited;
end;

// 2026-12-06：恢复配置后重建栏目，并定位到备份中的活动栏目。
procedure TDesktopProbeForm.RebuildCategories;
var
  Selected: Integer;
begin
  Selected := 0;
  FFolderId := '';
  FCategories.Items.Clear;
  for var Category in FProfile.Categories do
  begin
    if Category.Id = FProfile.LastCategoryId then Selected := FCategories.Items.Count;
    FCategories.Items.Add(Category.Name);
  end;
  FCategories.ItemIndex := Selected;
  FilterItems(nil);
end;

// 2026-12-06：切换栏目后返回栏目根目录。
procedure TDesktopProbeForm.ChangeCategory(Sender: TObject);
begin
  FFolderId := '';
  FilterItems(nil);
end;

// 2026-12-06：从搜索结果或当前列表进入面板文件夹。
procedure TDesktopProbeForm.EnterFolder(Sender: TObject);
var
  Item: TLaunchItem;
begin
  if FList.Selected = nil then Exit;
  Item := TItemTree.FindItem(FProfile, FList.Selected.TagString);
  if not Assigned(Item) or not Item.IsPanelFolder then Exit;
  FFolderId := Item.Id;
  FSearch.Text := '';
  FilterItems(nil);
end;

// 2026-12-06：通过模型中的父目录 ID 返回上一层。
procedure TDesktopProbeForm.LeaveFolder(Sender: TObject);
var
  Item: TLaunchItem;
begin
  Item := TItemTree.FindItem(FProfile, FFolderId);
  if Assigned(Item) then FFolderId := Item.ParentFolderId;
  FSearch.Text := '';
  FilterItems(nil);
end;

// 2026-12-06：按栏目筛选启动项，搜索同时检查显示名称与本机绑定的路径。
procedure TDesktopProbeForm.FilterItems(Sender: TObject);
var
  Binding: TDesktopBinding;
  Entry: TListBoxItem;
  Children: TArray<TLaunchItem>;
  CategoryId: string;
begin
  FList.Clear;
  FUpButton.Enabled := FFolderId <> '';
  if (FCategories.ItemIndex < 0) or (FCategories.ItemIndex >= FProfile.Categories.Count) then Exit;
  CategoryId := FProfile.Categories[FCategories.ItemIndex].Id;
  if FSearch.Text = '' then Children := TItemTree.Children(FProfile, CategoryId, FFolderId)
  else Children := FProfile.Items.ToArray;
  for var Item in Children do
  begin
    if Item.CategoryId <> CategoryId then Continue;
    Binding := ReadDesktopBinding(Item, DesktopKey);
    if (FSearch.Text <> '') and not ContainsText(Item.Name, FSearch.Text) and
      not ContainsText(Binding.Target, FSearch.Text) then Continue;
    Entry := TListBoxItem.Create(FList);
    Entry.Text := Item.Name;
    if Item.IsPanelFolder then Entry.Text := Item.Name + '  ›';
    Entry.TagString := Item.Id;
    Entry.Hint := Binding.Target;
    Entry.ShowHint := True;
    FList.AddObject(Entry);
  end;
end;

// 2026-12-06：由共享恢复服务验证归档，成功后同步显示栏目和启动项。
procedure TDesktopProbeForm.ImportBackup(Sender: TObject);
var
  Dialog: TOpenDialog;
  Backup: TBackupService;
begin
  Dialog := TOpenDialog.Create(Self);
  Backup := TBackupService.Create(FStore);
  try
    Dialog.Filter := 'ICOStart 备份|*.icostart-backup|VStart6 备份|*.vbk6';
    if Dialog.Execute then
    begin
      Backup.ImportFromFile(Dialog.FileName, FProfile);
      RebuildCategories;
    end;
  finally
    Backup.Free;
    Dialog.Free;
  end;
end;

// 2026-12-06：导出当前面板及所有支持的资源，覆盖文件前请求桌面对话框确认。
procedure TDesktopProbeForm.ExportBackup(Sender: TObject);
var
  Dialog: TSaveDialog;
  Backup: TBackupService;
begin
  Dialog := TSaveDialog.Create(Self);
  Backup := TBackupService.Create(FStore);
  try
    Dialog.Filter := 'ICOStart 备份|*.icostart-backup';
    Dialog.DefaultExt := 'icostart-backup';
    Dialog.Options := Dialog.Options + [TOpenOption.ofOverwritePrompt];
    if Dialog.Execute then Backup.ExportToFile(Dialog.FileName, FProfile);
  finally
    Backup.Free;
    Dialog.Free;
  end;
end;

// 2026-12-06：保存新的本机文件绑定，成功后才替换当前模型。
procedure TDesktopProbeForm.RelocateItem(Sender: TObject);
var
  Draft: TProfile;
  Dialog: TOpenDialog;
  Item: TLaunchItem;
  Binding: TDesktopBinding;
begin
  if FList.Selected = nil then raise EArgumentException.Create('请先选择一个启动项。');
  Item := TItemTree.FindItem(FProfile, FList.Selected.TagString);
  if Item.Kind <> lkFile then raise EArgumentException.Create('请选择文件类型的启动项。');
  Dialog := TOpenDialog.Create(Self);
  Draft := TProfile.Create;
  try
    if not Dialog.Execute then Exit;
    var Json := FProfile.ToJson;
    try
      Draft.FromJson(Json);
    finally
      Json.Free;
    end;
    Item := TItemTree.FindItem(Draft, Item.Id);
    Binding := ReadDesktopBinding(Item, DesktopKey);
    Binding.Target := Dialog.FileName;
    WriteDesktopBinding(Item, DesktopKey, Binding);
    FStore.Save(Draft);
    FProfile.Free;
    FProfile := Draft;
    Draft := nil;
    FilterItems(nil);
  finally
    Draft.Free;
    Dialog.Free;
  end;
end;

// 2026-12-06：由桌面后端处理当前显示器上的窗口移动。
procedure TDesktopProbeForm.BeginTitleDrag(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Single);
begin
  if Button = TMouseButton.mbLeft then StartWindowDrag;
end;

// 2026-12-06：发起桌面原生的交互式尺寸调整。
procedure TDesktopProbeForm.BeginResize(Sender: TObject; Button: TMouseButton;
  Shift: TShiftState; X, Y: Single);
begin
  if Button = TMouseButton.mbLeft then StartWindowResize;
end;

// 2026-12-06：切换实际绘制的透明通道，便于跨桌面比较背景合成。
procedure TDesktopProbeForm.ToggleTransparency(Sender: TObject);
begin
  if FPanel.Fill.Color = $DF263448 then FPanel.Fill.Color := $80263448
  else FPanel.Fill.Color := $DF263448;
end;

// 2026-12-06：从样机主窗关闭事件退出应用。
procedure TDesktopProbeForm.ClosePanel(Sender: TObject);
begin
  Close;
end;

end.
