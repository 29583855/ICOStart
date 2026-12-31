unit Windowing.EdgeAutoHide;

interface

uses
  System.Types, System.Math;

type
  TAutoHideEdge = (EdgeNone, EdgeLeft, EdgeTop, EdgeRight, EdgeBottom);

  TEdgeSlide = record
    StartPosition: TPoint;
    TargetPosition: TPoint;
    StartedAt: UInt64;
    Duration: Cardinal;
    procedure BeginSlide(const FromPoint, ToPoint: TPoint;
      const Tick: UInt64; const DurationMs: Cardinal);
    function PositionAt(const Tick: UInt64): TPoint;
    function Finished(const Tick: UInt64): Boolean;
  end;

function DetectDockEdge(const Bounds, WorkArea: TRect;
  const SnapDistance: Integer): TAutoHideEdge;
function SnapAfterMove(const Initial, FinalBounds, WorkArea: TRect;
  const SnapDistance, DockTolerance: Integer): TPoint;
function HiddenEdgePosition(const Bounds, WorkArea: TRect;
  const Edge: TAutoHideEdge; const VisiblePixels: Integer): TPoint;
function EdgeRevealArea(const Bounds, WorkArea: TRect;
  const Edge: TAutoHideEdge; const Depth: Integer): TRect;

implementation

// 2026-12-18：只在松手时吸附靠近的边；从原边向内拖开时保留用户留下的间距。
function SnapAfterMove(const Initial, FinalBounds, WorkArea: TRect;
  const SnapDistance, DockTolerance: Integer): TPoint;

  // 2026-12-18：正值表示屏内间距，负值表示越界；允许沿边移动时有轻微抖动。
  function ShouldSnap(const StartGap, EndGap: Integer): Boolean;
  begin
    Result := (Abs(EndGap) <= SnapDistance) and
      ((EndGap <= DockTolerance) or (EndGap < StartGap));
  end;

begin
  Result := FinalBounds.TopLeft;
  if (Initial.Left = FinalBounds.Left) and (Initial.Top = FinalBounds.Top) then Exit;
  if ShouldSnap(Initial.Left - WorkArea.Left, FinalBounds.Left - WorkArea.Left) then
    Result.X := WorkArea.Left
  else if ShouldSnap(WorkArea.Right - Initial.Right, WorkArea.Right - FinalBounds.Right) then
    Result.X := WorkArea.Right - FinalBounds.Width;
  if ShouldSnap(Initial.Top - WorkArea.Top, FinalBounds.Top - WorkArea.Top) then
    Result.Y := WorkArea.Top
  else if ShouldSnap(WorkArea.Bottom - Initial.Bottom, WorkArea.Bottom - FinalBounds.Bottom) then
    Result.Y := WorkArea.Bottom - FinalBounds.Height;
end;

// 2026-11-14：选择吸附距离最近的工作区边缘，支持负坐标显示器和四个方向。
function DetectDockEdge(const Bounds, WorkArea: TRect;
  const SnapDistance: Integer): TAutoHideEdge;
var
  BestDistance, Distance: Integer;
  Edge: TAutoHideEdge;
begin
  Result := EdgeNone;
  BestDistance := Max(0, SnapDistance) + 1;
  for Edge := EdgeLeft to EdgeBottom do
  begin
    case Edge of
      EdgeLeft: Distance := Abs(Bounds.Left - WorkArea.Left);
      EdgeTop: Distance := Abs(Bounds.Top - WorkArea.Top);
      EdgeRight: Distance := Abs(Bounds.Right - WorkArea.Right);
    else
      Distance := Abs(Bounds.Bottom - WorkArea.Bottom);
    end;
    if Distance < BestDistance then
    begin
      BestDistance := Distance;
      Result := Edge;
    end;
  end;
end;

// 2026-11-14：只改变收缩轴的位置，保留窄条供鼠标唤回，不改变窗体尺寸。
function HiddenEdgePosition(const Bounds, WorkArea: TRect;
  const Edge: TAutoHideEdge; const VisiblePixels: Integer): TPoint;
begin
  Result := Bounds.TopLeft;
  case Edge of
    EdgeLeft: Result.X := WorkArea.Left - Bounds.Width + VisiblePixels;
    EdgeTop: Result.Y := WorkArea.Top - Bounds.Height + VisiblePixels;
    EdgeRight: Result.X := WorkArea.Right - VisiblePixels;
    EdgeBottom: Result.Y := WorkArea.Bottom - VisiblePixels;
  end;
end;

// 2026-11-14：唤回区域以展开时工作区为准，避免收缩后误切换到相邻显示器。
function EdgeRevealArea(const Bounds, WorkArea: TRect;
  const Edge: TAutoHideEdge; const Depth: Integer): TRect;
begin
  Result := Rect(0, 0, 0, 0);
  case Edge of
    EdgeLeft:
      Result := Rect(WorkArea.Left, Max(Bounds.Top, WorkArea.Top),
        WorkArea.Left + Depth, Min(Bounds.Bottom, WorkArea.Bottom));
    EdgeTop:
      Result := Rect(Max(Bounds.Left, WorkArea.Left), WorkArea.Top,
        Min(Bounds.Right, WorkArea.Right), WorkArea.Top + Depth);
    EdgeRight:
      Result := Rect(WorkArea.Right - Depth, Max(Bounds.Top, WorkArea.Top),
        WorkArea.Right, Min(Bounds.Bottom, WorkArea.Bottom));
    EdgeBottom:
      Result := Rect(Max(Bounds.Left, WorkArea.Left), WorkArea.Bottom - Depth,
        Min(Bounds.Right, WorkArea.Right), WorkArea.Bottom);
  end;
end;

// 2026-11-14：记录实际起点，反向展开从当前帧继续，避免位置跳变。
procedure TEdgeSlide.BeginSlide(const FromPoint, ToPoint: TPoint;
  const Tick: UInt64; const DurationMs: Cardinal);
begin
  StartPosition := FromPoint;
  TargetPosition := ToPoint;
  StartedAt := Tick;
  Duration := Max(Cardinal(1), DurationMs);
end;

// 2026-11-14：使用按时间计算的三次缓入缓出，掉帧时仍按时到达准确终点。
function TEdgeSlide.PositionAt(const Tick: UInt64): TPoint;
var
  Progress, Eased: Double;
begin
  if Finished(Tick) then Exit(TargetPosition);
  if Tick <= StartedAt then Exit(StartPosition);
  Progress := (Tick - StartedAt) / Duration;
  Eased := Progress * Progress * (3 - 2 * Progress);
  Result := Point(StartPosition.X + Round((TargetPosition.X - StartPosition.X) * Eased),
    StartPosition.Y + Round((TargetPosition.Y - StartPosition.Y) * Eased));
end;

// 2026-11-14：使用单调时钟判定完成，不依赖计时器精度或固定帧数。
function TEdgeSlide.Finished(const Tick: UInt64): Boolean;
begin
  Result := (Tick >= StartedAt) and (Tick - StartedAt >= Duration);
end;

end.
