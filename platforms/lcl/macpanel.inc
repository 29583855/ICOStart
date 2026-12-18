const
  ThemeFiles: array[0..3] of string = ('blue-sky.jpg', 'School.jpg', 'Eclipse.png', 'Wood.jpg');
  ThemeIds: array[0..3] of string = ('blue-sky', 'school', 'eclipse', 'wood');
  ThemeNames: array[0..3] of string = ('蓝天', '校园', '日蚀', '木纹');

function ico_mac_icon(Target, Kind: PChar; out Bytes: PtrUInt): Pointer; cdecl; external name 'ico_mac_icon';
procedure ico_mac_free(Data: Pointer); cdecl; external name 'ico_mac_free';

// 2026-12-18：只在原配置名称确实是应用包文件名时去除后缀，保留用户别名。
function TLauncher.DisplayName(Row: TJSONObject): string;
var
  ExplicitAlias: TJSONData;
begin
  Result := Row.Get('name', '');
  ExplicitAlias := Row.FindPath('legacyMetadata.icostartDisplayNameEdited');
  if Assigned(ExplicitAlias) and ExplicitAlias.AsBoolean then Exit;
  if SameText(ExtractFileExt(Result), '.app') and
     (SameText(Result, ExtractFileName(TargetOf(Row))) or
      SameText(Result, ExtractFileName(Row.Get('target', '')))) then
    Result := ChangeFileExt(Result, '');
end;

// 2026-12-18：菜单与键盘共用命令编号，菜单不包含路径或原始文件名。
procedure AddCommand(Menu: TPopupMenu; const Title: string; Code: Integer; Handler: TNotifyEvent);
var
  Item: TMenuItem;
begin
  Item := TMenuItem.Create(Menu);
  Item.Caption := Title;
  Item.Tag := Code;
  Item.OnClick := Handler;
  Menu.Items.Add(Item);
end;

// 2026-12-18：采用与 Windows 面板一致的默认尺寸、整窗皮肤和浮动搜索框。
procedure TLauncher.InitMacPanel;
var
  I: Integer;
begin
  BorderStyle := bsNone;
  SetBounds(0, 0, 480, 494);
  Constraints.MinWidth := 340;
  Constraints.MinHeight := 300;
  AlphaBlend := True;
  AlphaBlendValue := 225;
  Wallpaper := TPicture.Create;
  Icons := TStringList.Create;
  Icons.OwnsObjects := True;
  Hover := -1;
  // 原生列表只保存现有排序、选中项和栏目状态，不创建可见的列表视图。
  Tabs := TTabControl.Create(Self);
  Tabs.Visible := False;
  Tabs.Parent := Self;
  Entries := TListBox.Create(Self);
  Entries.Visible := False;
  Entries.Parent := Self;
  Up := TButton.Create(Self);
  Up.Visible := False;
  Up.Parent := Self;
  Surface := TPaintBox.Create(Self);
  Surface.Parent := Self;
  Surface.Align := alClient;
  Surface.OnPaint := @PaintPanel;
  Surface.OnMouseDown := @PanelDown;
  Surface.OnMouseMove := @PanelMove;
  Surface.OnMouseUp := @PanelUp;
  Surface.OnMouseLeave := @LeavePanel;
  Search := TEdit.Create(Self);
  Search.Parent := Self;
  Search.AutoSize := False;
  Search.SetBounds(28, ClientHeight - 31, 128, 25);
  Search.Anchors := [akLeft, akBottom];
  Search.TextHint := '搜索启动项目…';
  Search.OnChange := @RefreshList;
  Search.Visible := False;
  Search.OnExit := @FinishSearch;
  ItemMenu := TPopupMenu.Create(Self);
  AddCommand(ItemMenu, '打开', 1, @MenuAction);
  AddCommand(ItemMenu, '编辑显示名称…', 2, @MenuAction);
  AddCommand(ItemMenu, '重新定位…', 3, @MenuAction);
  SettingsMenu := TPopupMenu.Create(Self);
  AddCommand(SettingsMenu, '添加项目…', 4, @MenuAction);
  AddCommand(SettingsMenu, '导入配置或备份…', 5, @MenuAction);
  AddCommand(SettingsMenu, '导出备份…', 6, @MenuAction);
  PowerMenu := TPopupMenu.Create(Self);
  AddCommand(PowerMenu, '打开节能设置…', 20, @MenuAction);
  AddCommand(PowerMenu, '退出 ICOStart', 21, @MenuAction);
  ThemeMenu := TPopupMenu.Create(Self);
  for I := Low(ThemeFiles) to High(ThemeFiles) do
    AddCommand(ThemeMenu, ThemeNames[I], 10 + I, @MenuAction);
  KeyPreview := True;
  OnKeyDown := @PanelKey;
  AllowDropFiles := True;
  OnDropFiles := @PanelDrop;
end;

// 2026-12-18：先解除重绘回调，再释放背景和系统图标缓存。
procedure TLauncher.FreeMacPanel;
begin
  if Assigned(Surface) then Surface.OnPaint := nil;
  Icons.Free;
  Wallpaper.Free;
end;

// 2026-12-18：每列约 108 逻辑像素，随面板宽度变化。
function TLauncher.Columns: Integer;
begin
  Result := EnsureRange((ClientWidth - 24) div 108, 1, 8);
end;

// 2026-12-18：标题、标签区和底栏不计入每页的图标容量。
function TLauncher.Capacity: Integer;
begin
  Result := Columns * EnsureRange((ClientHeight - 154) div 96, 1, 8);
end;

// 2026-12-18：计算当前栏目或搜索结果的总页数。
function TLauncher.PageCount: Integer;
begin
  Result := Max(1, (Entries.Items.Count + Capacity - 1) div Capacity);
end;

// 2026-12-18：绘制和命中共用同一图标矩形。
function TLauncher.TileRect(Index: Integer): TRect;
var
  W, H, L, T: Integer;
begin
  W := (ClientWidth - 24) div Columns;
  H := (ClientHeight - 154) div (Capacity div Columns);
  Index := Index mod Capacity;
  L := 12 + Index mod Columns * W;
  T := 82 + Index div Columns * H;
  Result := Rect(L, T, L + W, T + Min(88, H));
end;

// 2026-12-18：空白处不映射到最后一个项目。
function TLauncher.TileAt(X, Y: Integer): Integer;
var
  I: Integer;
begin
  for I := Page * Capacity to Min(Entries.Items.Count, (Page + 1) * Capacity) - 1 do
    if PtInRect(TileRect(I), Point(X, Y)) then Exit(I);
  Result := -1;
end;

// 2026-12-18：在栏目区为溢出箭头和末尾添加按钮留出空间。
function TLauncher.TabSlots: Integer;
begin
  Result := Max(1, (ClientWidth - 74) div 92);
end;

// 2026-12-18：从系统取得当前绑定目标的图标；同一目标重绘时不再读取磁盘。
function TLauncher.IconFor(Row: TJSONObject): TPortableNetworkGraphic;
var
  Path, Kind, CacheKey: string;
  I: Integer;
  Data: Pointer;
  Bytes: PtrUInt;
  Stream: TMemoryStream;
begin
  Path := TargetOf(Row);
  Kind := Row.Get('kind', 'file');
  CacheKey := Kind + #1 + Path;
  I := Icons.IndexOf(CacheKey);
  if I >= 0 then Exit(TPortableNetworkGraphic(Icons.Objects[I]));
  Result := nil;
  Data := ico_mac_icon(PChar(Path), PChar(Kind), Bytes);
  if Data <> nil then
  try
    Stream := TMemoryStream.Create;
    try
      Stream.WriteBuffer(Data^, Bytes);
      Stream.Position := 0;
      Result := TPortableNetworkGraphic.Create;
      try
        Result.LoadFromStream(Stream);
      except
        FreeAndNil(Result);
      end;
    finally
      Stream.Free;
    end;
  finally
    ico_mac_free(Data);
  end;
  Icons.AddObject(CacheKey, Result);
end;

// 2026-12-18：等宽居中文字，过长的别名以省略号结尾，不附加目标或文件名。
procedure CenterLabel(C: TCanvas; R: TRect; const Value: string);
var
  S: string;
begin
  S := Value;
  if C.TextWidth(S) > R.Right - R.Left - 4 then
  begin
    while (S <> '') and (C.TextWidth(S + '…') > R.Right - R.Left - 4) do
      S := UTF8Copy(S, 1, UTF8Length(S) - 1);
    S := S + '…';
  end;
  C.Brush.Style := bsClear;
  C.TextOut((R.Left + R.Right - C.TextWidth(S)) div 2,
    (R.Top + R.Bottom - C.TextHeight(S)) div 2, S);
end;

// 2026-12-18：同步实际 Windows 皮肤、标题及栏目位置、54px 图标、分页点与底栏。
procedure TLauncher.PaintPanel(Sender: TObject);
const
  TopMarks: array[0..2] of string = ('⚙', '◐', '×');
  BottomMarks: array[0..3] of string = ('+', '', '', '⏻');
var
  C: TCanvas;
  I, X, Y, StartTab, Slots, DotSlots, FirstDot, IconTop, IconLeft: Integer;
  R: TRect;
  Path, Theme: string;
  TileIcon: TPortableNetworkGraphic;
  Row: TJSONObject;
begin
  if not Assigned(Profile) or not Assigned(Categories) then Exit;
  C := Surface.Canvas;
  Theme := Profile.Get('themeId', 'blue-sky');
  I := High(ThemeIds);
  while (I > 0) and (ThemeIds[I] <> Theme) do Dec(I);
  Path := ExpandFileName(ExtractFilePath(ParamStr(0)) + '../Resources/Themes/' + ThemeFiles[I]);
  if (Profile.Get('skinMode', '') = 'picture') and FileExists(Profile.Get('customBackgroundPath', '')) then
    Path := Profile.Get('customBackgroundPath', '');
  if WallpaperKey <> Path then
  begin
    WallpaperKey := Path;
    try Wallpaper.LoadFromFile(Path); except Wallpaper.Clear; end;
  end;
  C.Brush.Style := bsSolid;
  C.Brush.Color := $95603A;
  C.FillRect(ClientRect);
  if Assigned(Wallpaper.Graphic) and not Wallpaper.Graphic.Empty then
  begin
    if (I = 0) and (ExtractFileName(Path) = ThemeFiles[0]) then
    begin
      Y := Round(ClientHeight / 0.68);
      X := Max(ClientWidth, Round(Y * Wallpaper.Width / Max(1, Wallpaper.Height)));
      C.StretchDraw(Rect((ClientWidth-X) div 2, 0, (ClientWidth+X) div 2, Y), Wallpaper.Graphic);
    end
    else C.StretchDraw(ClientRect, Wallpaper.Graphic);
  end;
  C.Font.Assign(Font);
  C.Font.Size := 12;
  C.Font.Style := [fsBold];
  C.Font.Color := clWhite;
  C.Brush.Style := bsClear;
  C.TextOut(13, 7, 'V  ICOStart 6');
  C.Pen.Color := $C6AB91;
  for I in [34, 67] do C.Line(0, I, ClientWidth, I);
  C.Line(0, ClientHeight-35, ClientWidth, ClientHeight-35);
  for I := 0 to 2 do
  begin
    X := ClientWidth - 94 + I * 30;
    CenterLabel(C, Rect(X, 2, X+28, 32), TopMarks[I]);
  end;
  C.Font.Size := 10;
  Slots := TabSlots;
  TabOffset := EnsureRange(TabOffset, 0, Max(0, Categories.Count-Slots));
  StartTab := 4;
  if Categories.Count > Slots then
  begin
    StartTab := 26;
    CenterLabel(C, Rect(0,36,24,64), '‹');
    CenterLabel(C, Rect(ClientWidth-24,36,ClientWidth,64), '›');
  end;
  for I := TabOffset to Min(Categories.Count, TabOffset+Slots)-1 do
  begin
    X := StartTab + (I-TabOffset)*92;
    R := Rect(X, 37, X+89, 64);
    if I = Tabs.TabIndex then
    begin
      C.Brush.Style := bsSolid; C.Brush.Color := $9A714B;
      C.RoundRect(R, 6, 6);
    end;
    CenterLabel(C, R, Categories[I]);
  end;
  X := StartTab + Min(Slots, Categories.Count)*92;
  CenterLabel(C, Rect(X,36,X+24,64), '+');
  if Folder <> '' then CenterLabel(C, Rect(8,66,100,82), '‹ 上一级');
  Page := EnsureRange(Page, 0, PageCount-1);
  for I := Page*Capacity to Min((Page+1)*Capacity, Entries.Items.Count)-1 do
  begin
    Row := TJSONObject(Entries.Items.Objects[I]);
    R := TileRect(I);
    if (I = Entries.ItemIndex) or (I = Hover) then
    begin
      C.Brush.Style := bsClear;
      if I = Entries.ItemIndex then begin C.Brush.Style := bsSolid; C.Brush.Color := $996642; end;
      C.Pen.Color := clWhite;
      C.RoundRect(R.Left+3,R.Top-3,R.Right-3,R.Bottom,8,8);
    end;
    IconLeft := (R.Left+R.Right-54) div 2;
    IconTop := R.Top+1;
    TileIcon := IconFor(Row);
    if TileIcon <> nil then C.StretchDraw(Rect(IconLeft,IconTop,IconLeft+54,IconTop+54), TileIcon)
    else CenterLabel(C, Rect(IconLeft,IconTop,IconLeft+54,IconTop+54), '◆');
    R.Top := IconTop+55;
    C.Font.Size := 10;
    C.Font.Color := $603820;
    OffsetRect(R,1,1); CenterLabel(C,R,DisplayName(Row)); OffsetRect(R,-1,-1);
    C.Font.Color := clWhite;
    CenterLabel(C,R,DisplayName(Row));
  end;
  DotSlots := Min(PageCount, (ClientWidth-24) div 16);
  FirstDot := EnsureRange(Page-DotSlots div 2,0,PageCount-DotSlots);
  Y := ClientHeight-56;
  for I := 0 to DotSlots-1 do
  begin
    X := (ClientWidth-DotSlots*16) div 2 + I*16+8;
    C.Brush.Style := bsSolid; C.Brush.Color := $936C48; C.Pen.Color := clWhite;
    if I+FirstDot = Page then begin C.Brush.Color := clWhite; C.Ellipse(X-5,Y-5,X+6,Y+6); end
    else C.Ellipse(X-3,Y-3,X+4,Y+4);
  end;
  C.Brush.Style := bsClear;
  C.Pen.Color := $E8DBC9;
  C.RoundRect(8,ClientHeight-31,158,ClientHeight-6,10,10);
  C.Ellipse(16,ClientHeight-24,24,ClientHeight-16);
  C.Line(23,ClientHeight-17,28,ClientHeight-12);
  if not Search.Visible then
  begin
    C.Font.Size := 9;
    if Search.Text = '' then C.TextOut(33,ClientHeight-26,'搜索启动项目…')
    else CenterLabel(C, Rect(32, ClientHeight-31,156,ClientHeight-6),Search.Text);
  end;
  C.Font.Size := 15;
  for I := 0 to 3 do
  begin
    X := ClientWidth-136+I*30;
    Y := ClientHeight-18;
    C.Pen.Color := clWhite;
    C.Brush.Style := bsClear;
    case I of
      1: begin
        C.RoundRect(X+5,Y-6,X+24,Y+7,3,3);
        for IconLeft := 0 to 3 do C.Line(X+8+IconLeft*4,Y-2,X+10+IconLeft*4,Y-2);
        C.Line(X+10,Y+3,X+19,Y+3);
      end;
      2: begin
        C.RoundRect(X+6,Y-7,X+22,Y+8,3,3);
        C.Line(X+6,Y-2,X+22,Y-2);
        C.Line(X+10,Y-9,X+10,Y-5);
        C.Line(X+18,Y-9,X+18,Y-5);
      end;
      else CenterLabel(C, Rect(X,ClientHeight-34,X+28,ClientHeight-2), BottomMarks[I]);
    end;
  end;
  C.Pen.Color := clWhite;
  C.Line(ClientWidth-9,ClientHeight-3,ClientWidth-3,ClientHeight-9);
end;

// 2026-12-18：按 ID 只修改别名，保留绑定、参数、原目标及所在目录。
procedure TLauncher.StoreName(const Id, Value: string);
var
  Draft, Row: TJSONObject;
  I, J, SavedPage: Integer;
  SavedFolder, SavedQuery, Category: string;
begin
  if Trim(Value) = '' then Exit;
  SavedFolder := Folder;
  SavedQuery := Search.Text;
  SavedPage := Page;
  Category := TJSONObject(Categories.Objects[Tabs.TabIndex]).Get('id', '');
  Draft := Profile.Clone as TJSONObject;
  try
    for I := 0 to Draft.Arrays['items'].Count-1 do
    begin
      Row := Draft.Arrays['items'].Objects[I];
      if Row.Get('id','') <> Id then Continue;
      Row.Strings['name'] := Trim(Value);
      ChildObject(Row,'legacyMetadata').Booleans['icostartDisplayNameEdited'] := True;
      Draft.Strings['lastCategoryId'] := Category;
      SaveDraft(Draft);
      Folder := SavedFolder;
      Search.Text := SavedQuery;
      RefreshList(nil);
      Page := Min(SavedPage, PageCount-1);
      for J := 0 to Entries.Items.Count-1 do
        if TJSONObject(Entries.Items.Objects[J]).Get('id','') = Id then
        begin
          Entries.ItemIndex := J;
          Page := J div Capacity;
          Break;
        end;
      Exit;
    end;
  finally
    Draft.Free;
  end;
end;

// 2026-12-18：编辑框只显示当前别名；取消或输入空白均不覆盖已有配置。
procedure TLauncher.RenameItem;
var
  Row: TJSONObject;
  Value: string;
begin
  if Entries.ItemIndex < 0 then Exit;
  Row := TJSONObject(Entries.Items.Objects[Entries.ItemIndex]);
  Value := DisplayName(Row);
  if InputQuery('编辑显示名称','显示名称：',Value) then
    if Trim(Value) <> '' then StoreName(Row.Get('id',''),Value)
    else ShowMessage('显示名称不能为空。');
end;

// 2026-12-18：新增项目只把文件名作为别名初值；应用包默认省略 .app。
procedure TLauncher.AddMacTarget(const Path, Category: string);
var
  Value, ParentId: string;
  Id: TGUID;
  Draft, Row: TJSONObject;
begin
  Value := ExtractFileName(ExcludeTrailingPathDelimiter(Path));
  if SameText(ExtractFileExt(Value),'.app') then Value := ChangeFileExt(Value,'');
  ParentId := Folder;
  Draft := Profile.Clone as TJSONObject;
  try
    CreateGUID(Id);
    Row := TJSONObject.Create(['id',GUIDToString(Id),'categoryId',Category,'name',Value,
      'kind','file','target',Path,'sortOrder',Draft.Arrays['items'].Count,'parentFolderId',ParentId]);
    Draft.Arrays['items'].Add(Row);
    Draft.Strings['lastCategoryId'] := Category;
    SaveDraft(Draft);
    Folder := ParentId;
    RefreshList(nil);
  finally
    Draft.Free;
  end;
end;

// 2026-12-18：从访达拖入文件、文件夹或应用，不展开应用包。
procedure TLauncher.PanelDrop(Sender: TObject; const FileNames: array of string);
var
  Category, Path: string;
begin
  if Tabs.TabIndex < 0 then Exit;
  Category := TJSONObject(Categories.Objects[Tabs.TabIndex]).Get('id','');
  for Path in FileNames do
    if FileExists(Path) or DirectoryExists(Path) then AddMacTarget(Path,Category);
end;

// 2026-12-18：派发菜单命令，换肤写入现有跨平台配置并即时重绘。
procedure TLauncher.MenuAction(Sender: TObject);
var
  Code: Integer;
  Draft: TJSONObject;
begin
  Code := TMenuItem(Sender).Tag;
  case Code of
    1: ActivateItem(nil);
    2: RenameItem;
    3: BindFile(nil);
    4: AddFile(nil);
    5: ImportData(nil);
    6: ExportData(nil);
    20: OpenURL('x-apple.systempreferences:com.apple.preference.energysaver');
    21: Close;
    10..13:
      begin
        Draft := Profile.Clone as TJSONObject;
        try
          Draft.Strings['skinMode'] := 'skin';
          Draft.Strings['themeId'] := ThemeIds[Code-10];
          SaveDraft(Draft);
        finally
          Draft.Free;
        end;
      end;
  end;
end;

// 2026-12-18：鼠标命中使用与绘制相同的坐标，右键在弹出菜单前选中目标图标。
procedure TLauncher.PanelDown(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  I, StartTab, Count, Slots, Slot: Integer;
  P: TPoint;
  Title: string;
  Draft: TJSONObject;
  Id: TGUID;
begin
  PanelGesture := 0;
  P := Surface.ClientToScreen(Point(X,Y));
  I := TileAt(X,Y);
  if (Button = mbRight) or ((Button = mbLeft) and (ssCtrl in Shift)) then
  begin
    Entries.ItemIndex := I;
    Surface.Invalidate;
    if I >= 0 then ItemMenu.PopUp(P.X,P.Y) else SettingsMenu.PopUp(P.X,P.Y);
    Exit;
  end;
  if Button <> mbLeft then Exit;
  if (Y >= ClientHeight-31) and (X >= 8) and (X <= 158) then
  begin
    Search.Visible := True;
    Search.SetFocus;
    Exit;
  end;
  ActiveControl := nil;
  if Y < 34 then
  begin
    if X >= ClientWidth-94 then
    begin
      case (X-ClientWidth+94) div 30 of
        0: SettingsMenu.PopUp(P.X,P.Y);
        1: ThemeMenu.PopUp(P.X,P.Y);
        2: Close;
      end;
      Exit;
    end;
    PanelGesture := 1;
  end
  else if Y < 67 then
  begin
    Slots := TabSlots; Count := Min(Categories.Count,Slots); StartTab := 4;
    if Categories.Count > Slots then
    begin
      StartTab := 26;
      if X < 24 then begin TabOffset := Max(0, TabOffset-1); Surface.Invalidate; Exit; end;
      if X >= ClientWidth-24 then begin TabOffset := Min(Categories.Count-Slots,TabOffset+1); Surface.Invalidate; Exit; end;
    end;
    if X < StartTab then Exit;
    Slot := (X-StartTab) div 92;
    if Slot < Count then
    begin
      Tabs.TabIndex := Slot+TabOffset;
      ChangeCategory(nil);
    end
    else if X < StartTab+Count*92+24 then
    begin
      Title := '';
      if not InputQuery('添加栏目','栏目名称：',Title) or (Trim(Title) = '') then Exit;
      CreateGUID(Id);
      Draft := Profile.Clone as TJSONObject;
      try
        Draft.Arrays['categories'].Add(TJSONObject.Create(['id',GUIDToString(Id),'name',Trim(Title),
          'sortOrder',Draft.Arrays['categories'].Count]));
        Draft.Strings['lastCategoryId'] := GUIDToString(Id);
        SaveDraft(Draft);
        TabOffset := Max(0, Categories.Count-Slots);
      finally
        Draft.Free;
      end;
    end;
    Exit;
  end
  else if (Folder <> '') and (Y < 82) and (X < 100) then begin GoUp(nil); Exit; end
  else if (X >= ClientWidth-14) and (Y >= ClientHeight-14) then PanelGesture := 2
  else if Y >= ClientHeight-35 then
  begin
    if (X >= ClientWidth-136) and (X < ClientWidth-16) then
      case (X-ClientWidth+136) div 30 of
        0: AddFile(nil);
        1: OpenURL('x-apple.systempreferences:com.apple.preference.keyboard');
        2: OpenDocument('/System/Applications/Calendar.app');
        3: PowerMenu.PopUp(P.X,P.Y);
      end;
    Exit;
  end
  else if Abs(Y-ClientHeight+56) <= 8 then
  begin
    Count := Min(PageCount,(ClientWidth-24) div 16);
    StartTab := (ClientWidth-Count*16) div 2;
    if (X >= StartTab) and (X < StartTab+Count*16) then
      Page := EnsureRange(Page-Count div 2,0,PageCount-Count)+(X-StartTab) div 16;
    Surface.Invalidate; Exit;
  end
  else
  begin
    Entries.ItemIndex := I;
    Surface.Invalidate;
    if (I >= 0) and (ssDouble in Shift) then begin ActivateItem(nil); Exit; end;
    PanelGesture := 3;
  end;
  DragOrigin := P;
  DragBounds := BoundsRect;
  SetCaptureControl(Surface);
end;

// 2026-12-18：移动标题、缩放窗体及悬停高亮，使用屏幕坐标避免抖动。
procedure TLauncher.PanelMove(Sender: TObject; Shift: TShiftState; X, Y: Integer);
var
  P: TPoint;
  I: Integer;
begin
  P := Surface.ClientToScreen(Point(X,Y));
  case PanelGesture of
    1: SetBounds(DragBounds.Left+P.X-DragOrigin.X, DragBounds.Top+P.Y-DragOrigin.Y, Width, Height);
    2: SetBounds(Left,Top, Max(Constraints.MinWidth,DragBounds.Right-DragBounds.Left+P.X-DragOrigin.X),
         Max(Constraints.MinHeight,DragBounds.Bottom-DragBounds.Top+P.Y-DragOrigin.Y));
  end;
  I := TileAt(X,Y);
  if Hover <> I then begin Hover := I; Surface.Invalidate; end;
  if (X >= ClientWidth-14) and (Y >= ClientHeight-14) then Surface.Cursor := crSizeNWSE
  else Surface.Cursor := crDefault;
end;

// 2026-12-18：水平拖动翻页，释放鼠标捕获。
procedure TLauncher.PanelUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  P: TPoint;
begin
  P := Surface.ClientToScreen(Point(X,Y));
  if (PanelGesture = 3) and (Abs(P.X-DragOrigin.X) > 40) and
     (Abs(P.X-DragOrigin.X) > Abs(P.Y-DragOrigin.Y)) then
    Page := EnsureRange(Page-Sign(P.X-DragOrigin.X),0,PageCount-1);
  PanelGesture := 0;
  if GetCaptureControl = Surface then SetCaptureControl(nil);
  Surface.Invalidate;
end;

// 2026-12-18：指针离开时移除悬停边框。
procedure TLauncher.LeavePanel(Sender: TObject);
begin
  Hover := -1;
  Surface.Invalidate;
end;

// 2026-12-18：离开输入框后恢复透明搜索栏，保留当前输入及筛选结果。
procedure TLauncher.FinishSearch(Sender: TObject);
begin
  Search.Visible := False;
  Surface.Invalidate;
end;

// 2026-12-18：保留原生搜索输入，提供 F2 改名、回车打开和方向键翻页。
procedure TLauncher.PanelKey(Sender: TObject; var Key: Word; Shift: TShiftState);
begin
  if Search.Focused then Exit;
  case Key of
    VK_F2: RenameItem;
    VK_RETURN: ActivateItem(nil);
    VK_LEFT: Page := Max(0,Page-1);
    VK_RIGHT: Page := Min(PageCount-1,Page+1);
    else Exit;
  end;
  Key := 0;
  Surface.Invalidate;
end;

// 2026-12-18：在 CI 的隔离样本中验证别名落盘、真实路径不泄露以及绘制布局。
procedure TLauncher.TestMacPanel;
var
  Row, Saved: TJSONObject;
  AppPath, Id, PreviewPath: string;
  Capture: TBitmap;
  Preview: TPortableNetworkGraphic;
begin
  AppPath := '/System/Applications/Calculator.app';
  AddMacTarget(AppPath,'empty');
  Row := TJSONObject(Entries.Items.Objects[0]);
  Id := Row.Get('id','');
  Row.Strings['name'] := 'Calculator.app';
  if DisplayName(Row) <> 'Calculator' then raise Exception.Create('旧应用包名称未转换');
  StoreName(Id,'我的计算器');
  Saved := ReadProfile(StorePath);
  try
    Row := Saved.Arrays['items'].Objects[Saved.Arrays['items'].Count-1];
    if (DisplayName(Row) <> '我的计算器') or (TargetOf(Row) <> AppPath) then
      raise Exception.Create('显示名称或启动路径保存错误');
    if IconFor(Row) = nil then raise Exception.Create('系统图标未加载');
  finally
    Saved.Free;
  end;
  Search.Text := 'Calculator.app';
  if Entries.Items.Count <> 0 then raise Exception.Create('命中了真实文件名');
  Search.Text := '我的计算器';
  if Entries.Items.Count <> 1 then raise Exception.Create('别名搜索失败');
  Surface.Repaint;
  if (Wallpaper.Width = 0) or Entries.Visible or Tabs.Visible or not Surface.IsVisible then
    raise Exception.Create('皮肤网格未显示');
  PreviewPath := GetEnvironmentVariable('ICOSTART_PREVIEW');
  if PreviewPath <> '' then
  begin
    Search.Clear;
    AddMacTarget('/System/Applications/Calendar.app','empty');
    AddMacTarget('/System/Applications/Preview.app','empty');
    AddMacTarget('/System/Applications/Notes.app','empty');
    Tabs.TabIndex := 1;
    ChangeCategory(nil);
    if (Entries.Items.Count <> 4) or (DisplayName(TJSONObject(Entries.Items.Objects[0])) <> '我的计算器') then
      raise Exception.Create('预览未显示示例应用及其别名');
    Application.ProcessMessages;
    Surface.Repaint;
    Application.ProcessMessages;
    Capture := GetFormImage;
    Preview := TPortableNetworkGraphic.Create;
    try
      Preview.Assign(Capture);
      Preview.SaveToFile(PreviewPath);
    finally
      Preview.Free;
      Capture.Free;
    end;
  end;
  WriteLn('PASS: Mac icon grid, bundled skin, legacy names, persisted alias, private target');
end;
