program EdgeAutoHideSmoke;

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Types,
  Windowing.EdgeAutoHide;

// 2026-11-14：失败立即退出，覆盖真实屏幕几何而非复述实现公式。
procedure Check(const Condition: Boolean; const MessageText: string);
begin
  if not Condition then raise Exception.Create(MessageText);
end;

// 2026-11-14：验证四边、邻屏负坐标、最近边选择、阈值外不收缩及唤回范围。
procedure CheckGeometry;
var
  Area, Bounds, Reveal: TRect;
  Position: TPoint;
begin
  Area := Rect(-1920, -120, 0, 960);
  Bounds := Rect(-1920, 100, -1440, 600);
  Check(DetectDockEdge(Bounds, Area, 16) = EdgeLeft, 'Left docking');
  Position := HiddenEdgePosition(Bounds, Area, EdgeLeft, 4);
  Check((Position.X = -2396) and (Position.Y = 100), 'Left hidden strip');
  Reveal := EdgeRevealArea(Bounds, Area, EdgeLeft, 18);
  Check(PtInRect(Reveal, Point(-1918, 300)), 'Left reveal inside');
  Check(not PtInRect(Reveal, Point(-1900, 300)), 'Left reveal outside');
  Bounds := Rect(-1500, -115, -1020, 385);
  Check(DetectDockEdge(Bounds, Area, 16) = EdgeTop, 'Top tolerance');
  Position := HiddenEdgePosition(Bounds, Area, EdgeTop, 4);
  Check((Position.X = -1500) and (Position.Y = -616), 'Top hidden strip');
  Bounds := Rect(-480, 100, 0, 600);
  Check(DetectDockEdge(Bounds, Area, 16) = EdgeRight, 'Right docking');
  Position := HiddenEdgePosition(Bounds, Area, EdgeRight, 4);
  Check((Position.X = -4) and (Position.Y = 100), 'Right hidden strip');
  Bounds := Rect(-1500, 460, -1020, 960);
  Check(DetectDockEdge(Bounds, Area, 16) = EdgeBottom, 'Bottom docking');
  Position := HiddenEdgePosition(Bounds, Area, EdgeBottom, 4);
  Check((Position.X = -1500) and (Position.Y = 956), 'Bottom hidden strip');
  Bounds := Rect(-1905, -119, -1425, 381);
  Check(DetectDockEdge(Bounds, Area, 16) = EdgeTop, 'Nearest corner edge');
  Bounds := Rect(-1850, 100, -1370, 600);
  Check(DetectDockEdge(Bounds, Area, 16) = EdgeNone, 'Undocked');
  Bounds := Rect(-1800, 100, -1320, 600);
  Check(DetectDockEdge(Bounds, Area, 0) = EdgeNone, 'Zero tolerance');
  Reveal := EdgeRevealArea(Rect(-2200, -120, -1700, 380), Area, EdgeTop, 18);
  Check((Reveal.Left = Area.Left) and (Reveal.Right = -1700), 'Clip reveal to monitor');
end;

// 2026-12-18：覆盖四边短距离脱离、反向吸附、沿边微调、取消和高 DPI 邻屏。
procedure CheckManualMove;
var
  Area, Docked, Detached: TRect;
  P: TPoint;
  Edge: TAutoHideEdge;
begin
  Area := Rect(-1920, -120, 0, 960);
  for Edge := EdgeLeft to EdgeBottom do
  begin
    case Edge of
      EdgeLeft: Docked := Rect(-1920, 100, -1440, 600);
      EdgeTop: Docked := Rect(-1500, -120, -1020, 380);
      EdgeRight: Docked := Rect(-480, 100, 0, 600);
    else
      Docked := Rect(-1500, 460, -1020, 960);
    end;
    Detached := Docked;
    case Edge of
      EdgeLeft: OffsetRect(Detached, 6, 0);
      EdgeTop: OffsetRect(Detached, 0, 6);
      EdgeRight: OffsetRect(Detached, -6, 0);
      EdgeBottom: OffsetRect(Detached, 0, -6);
    end;
    P := SnapAfterMove(Docked, Detached, Area, 16, 2);
    Check((P.X = Detached.Left) and (P.Y = Detached.Top), 'Short pull must detach');
    Check(DetectDockEdge(Detached, Area, 2) = EdgeNone, 'Detached must stay visible');
    P := SnapAfterMove(Rect(-1000, 100, -520, 600), Detached, Area, 16, 2);
    Check((P.X = Docked.Left) and (P.Y = Docked.Top), 'Approach must dock');
  end;
  Docked := Rect(-1920, -120, -1440, 380);
  P := SnapAfterMove(Docked, Rect(-1910, -118, -1430, 382), Area, 16, 2);
  Check((P.X = -1910) and (P.Y = -120), 'Independent corner axes');
  P := SnapAfterMove(Docked, Rect(-1915, -115, -1435, 385), Area, 32, 4);
  Check((P.X = -1915) and (P.Y = -115), '200 percent DPI detach');
  Detached := Rect(-1913, 100, -1433, 600);
  P := SnapAfterMove(Detached, Detached, Area, 16, 2);
  Check(P.X = -1913, 'Cancelled move');
  P := SnapAfterMove(Detached, Rect(-1913, 180, -1433, 680), Area, 16, 2);
  Check(P.X = -1913, 'Parallel move preserves gap');
  P := SnapAfterMove(Detached, Rect(-1926, 180, -1446, 680), Area, 16, 2);
  Check(P.X = -1920, 'Small overshoot');
  P := SnapAfterMove(Detached, Rect(17, 100, 497, 600), Rect(0, 0, 1920, 1080), 16, 2);
  Check(P.X = 17, 'Outside snap zone');
end;

// 2026-11-14：验证动画起止、单调中间帧、掉帧终点、64位时钟及中途反向无跳变。
procedure CheckAnimation;
var
  Slide: TEdgeSlide;
  Position, Previous: TPoint;
  Tick: UInt64;
  I: Integer;
begin
  Tick := UInt64(High(Cardinal)) + 1000;
  Slide.BeginSlide(Point(0, 100), Point(-476, 100), Tick, 220);
  Position := Slide.PositionAt(Tick);
  Check((Position.X = 0) and (Position.Y = 100), 'Exact animation start');
  Previous := Position;
  for I := 1 to 21 do
  begin
    Position := Slide.PositionAt(Tick + UInt64(I * 10));
    Check((Position.X <= Previous.X) and (Position.Y = 100), 'Monotonic frames');
    Previous := Position;
  end;
  Position := Slide.PositionAt(Tick + 110);
  Check((Position.X < 0) and (Position.X > -476), 'Visible intermediate frame');
  Check(not Slide.Finished(Tick + 219), 'Not finished early');
  Check(Slide.Finished(Tick + 220), 'Time-based finish');
  Previous := Slide.PositionAt(Tick + 500);
  Check((Previous.X = -476) and (Previous.Y = 100), 'Exact delayed finish');
  Slide.BeginSlide(Position, Point(0, 100), Tick + 110, 100);
  Previous := Slide.PositionAt(Tick + 110);
  Check(Previous.X = Position.X, 'Reverse without jump');
  Position := Slide.PositionAt(Tick + 210);
  Check(Position.X = 0, 'Reverse finish');
  Slide.BeginSlide(Point(50, 900), Point(50, 300), Tick, 0);
  Check(Slide.Finished(Tick + 1), 'Zero duration is safe');
end;

begin
  try
    CheckGeometry;
    CheckManualMove;
    CheckAnimation;
    Writeln('PASS EdgeAutoHideSmoke: four edges, manual drag, docking, DPI, reveal and animation');
  except
    on E: Exception do
    begin
      Writeln(E.Message);
      Halt(1);
    end;
  end;
end.
