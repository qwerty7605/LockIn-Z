import 'dart:math' as math;
import 'dart:ui';

import 'package:perfect_freehand/perfect_freehand.dart'
    show PointVector, StrokeEndOptions, StrokeOptions, getStroke;

import '../../../domain/models/stroke.dart';

/// Builds the filled outline of a stroke, so its width can follow pressure.
/// At the default pressure the line is exactly [width] wide. [isComplete] is
/// false while the stroke is still being drawn.
Path strokeOutline(
  List<StrokePoint> points, {
  required StrokeTool tool,
  required double width,
  bool isComplete = true,
}) {
  final path = Path();
  traceClosedCurve(
    strokeOutlinePoints(
      points,
      tool: tool,
      width: width,
      isComplete: isComplete,
    ),
    moveTo: (point) => path.moveTo(point.dx, point.dy),
    quadraticTo: (control, end) =>
        path.quadraticBezierTo(control.dx, control.dy, end.dx, end.dy),
  );
  return path..close();
}

/// The points around a stroke's outline, which [traceClosedCurve] joins.
List<Offset> strokeOutlinePoints(
  List<StrokePoint> points, {
  required StrokeTool tool,
  required double width,
  bool isComplete = true,
}) => getStroke(
  tool == StrokeTool.calligraphy
      ? _byNib(points)
      : [
          for (final point in points)
            PointVector(point.x, point.y, point.pressure),
        ],
  options: _optionsFor(tool, width, isComplete),
);

/// The angle of a calligraphy pen's flat nib: lines along it are thinnest,
/// lines across it thickest.
const _nibAngle = math.pi / 4;

/// [points] with a "pressure" from each one's direction, so a flat nib's
/// width shows: thick across the nib, thin along it. Each is averaged with
/// its neighbors', so the width changes smoothly.
List<PointVector> _byNib(List<StrokePoint> points) {
  final count = points.length;
  if (count < 2) {
    return [for (final point in points) PointVector(point.x, point.y, 0.6)];
  }
  final across = <double>[
    for (var i = 0; i < count; i++)
      () {
        final from = points[math.max(0, i - 1)];
        final to = points[math.min(count - 1, i + 1)];
        final dx = to.x - from.x;
        final dy = to.y - from.y;
        if (dx == 0 && dy == 0) return 0.6;
        return math.sin(math.atan2(dy, dx) - _nibAngle).abs();
      }(),
  ];
  return [
    for (var i = 0; i < count; i++)
      PointVector(
        points[i].x,
        points[i].y,
        0.1 +
            0.9 *
                (across[math.max(0, i - 1)] +
                    across[i] +
                    across[math.min(count - 1, i + 1)]) /
                3,
      ),
  ];
}

/// How much pressure changes each tool's width: at 0.6 a hard press draws
/// 1.6 times the base width and a light one 0.4 times.
double _thinning(StrokeTool tool) => switch (tool) {
  StrokeTool.pen => 0.6,
  StrokeTool.pencil => 0.3,
  StrokeTool.brush => 0.8,
  StrokeTool.fountain => 0.75,
  // The width comes from the nib's angle instead of the pressure.
  StrokeTool.calligraphy => 0.9,
  StrokeTool.fineliner ||
  StrokeTool.marker ||
  StrokeTool.highlighter ||
  StrokeTool.line ||
  StrokeTool.pencilLine ||
  StrokeTool.highlighterLine ||
  StrokeTool.tape ||
  StrokeTool.washi => 0,
};

/// Half the drawn width of a stroke where the pressure is [pressure].
double strokeHalfWidth(StrokeTool tool, double width, double pressure) =>
    width * (0.5 - _thinning(tool) * (0.5 - pressure));

/// How each tool shapes its line.
StrokeOptions _optionsFor(
  StrokeTool tool,
  double width,
  bool isComplete,
) => switch (tool) {
  StrokeTool.pen => StrokeOptions(
    size: width,
    thinning: _thinning(tool),
    smoothing: 0.5,
    streamline: 0.4,
    simulatePressure: false,
    isComplete: isComplete,
  ),
  // Narrower pressure range and less smoothing, for a drier line.
  StrokeTool.pencil => StrokeOptions(
    size: width,
    thinning: _thinning(tool),
    smoothing: 0.3,
    streamline: 0.3,
    simulatePressure: false,
    isComplete: isComplete,
  ),
  // Strong pressure response and pointed ends, like a brush pen.
  StrokeTool.brush => StrokeOptions(
    size: width,
    thinning: _thinning(tool),
    smoothing: 0.6,
    streamline: 0.5,
    simulatePressure: false,
    start: StrokeEndOptions.start(taperEnabled: true, customTaper: width * 4),
    end: StrokeEndOptions.end(taperEnabled: true, customTaper: width * 4),
    isComplete: isComplete,
  ),
  // Even and crisp, like a technical pen.
  StrokeTool.fineliner => StrokeOptions(
    size: width,
    thinning: _thinning(tool),
    smoothing: 0.5,
    streamline: 0.5,
    simulatePressure: false,
    isComplete: isComplete,
  ),
  // Thin to thick with pressure, with gently tapered ends.
  StrokeTool.fountain => StrokeOptions(
    size: width,
    thinning: _thinning(tool),
    smoothing: 0.55,
    streamline: 0.45,
    simulatePressure: false,
    start: StrokeEndOptions.start(taperEnabled: true, customTaper: width * 2),
    end: StrokeEndOptions.end(taperEnabled: true, customTaper: width * 3),
    isComplete: isComplete,
  ),
  StrokeTool.calligraphy => StrokeOptions(
    size: width,
    thinning: _thinning(tool),
    smoothing: 0.5,
    streamline: 0.5,
    simulatePressure: false,
    isComplete: isComplete,
  ),
  // A broad, even felt tip.
  StrokeTool.marker => StrokeOptions(
    size: width,
    thinning: _thinning(tool),
    smoothing: 0.7,
    streamline: 0.6,
    simulatePressure: false,
    isComplete: isComplete,
  ),
  // Lines are drawn as polylines; this outline is only a fallback.
  StrokeTool.line ||
  StrokeTool.pencilLine ||
  StrokeTool.highlighterLine ||
  StrokeTool.tape ||
  StrokeTool.washi => StrokeOptions(
    size: width,
    thinning: _thinning(tool),
    smoothing: 0,
    streamline: 0,
    simulatePressure: false,
    isComplete: isComplete,
  ),
  // Even width whatever the pressure, like a marker.
  StrokeTool.highlighter => StrokeOptions(
    size: width,
    thinning: _thinning(tool),
    smoothing: 0.6,
    streamline: 0.6,
    simulatePressure: false,
    isComplete: isComplete,
  ),
};

/// Joins an outline's [points] with curves through the midpoints between
/// them, which looks smoother than straight segments, ending where it
/// started. Draws nothing for fewer than three points.
void traceClosedCurve(
  List<Offset> points, {
  required void Function(Offset point) moveTo,
  required void Function(Offset control, Offset end) quadraticTo,
}) {
  final count = points.length;
  if (count < 3) return;
  Offset midpoint(int i) => (points[i % count] + points[(i + 1) % count]) / 2;
  moveTo(midpoint(0));
  for (var i = 1; i <= count; i++) {
    quadraticTo(points[i % count], midpoint(i));
  }
}
