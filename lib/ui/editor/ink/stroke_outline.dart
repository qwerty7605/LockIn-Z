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
  final outline = getStroke([
    for (final point in points) PointVector(point.x, point.y, point.pressure),
  ], options: _optionsFor(tool, width, isComplete));
  return _closedCurve(outline);
}

/// How much pressure changes each tool's width: at 0.6 a hard press draws
/// 1.6 times the base width and a light one 0.4 times.
double _thinning(StrokeTool tool) => switch (tool) {
  StrokeTool.pen => 0.6,
  StrokeTool.pencil => 0.3,
  StrokeTool.brush => 0.8,
  StrokeTool.highlighter || StrokeTool.line => 0,
};

/// Half the drawn width of a stroke where the pressure is [pressure].
double strokeHalfWidth(StrokeTool tool, double width, double pressure) =>
    width * (0.5 - _thinning(tool) * (0.5 - pressure));

/// How each tool shapes its line.
StrokeOptions _optionsFor(StrokeTool tool, double width, bool isComplete) =>
    switch (tool) {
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
        start: StrokeEndOptions.start(
          taperEnabled: true,
          customTaper: width * 4,
        ),
        end: StrokeEndOptions.end(taperEnabled: true, customTaper: width * 4),
        isComplete: isComplete,
      ),
      // Lines are drawn as polylines; this outline is only a fallback.
      StrokeTool.line => StrokeOptions(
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

/// Joins the outline with curves through the midpoints between its points,
/// which looks smoother than straight segments.
Path _closedCurve(List<Offset> points) {
  final path = Path();
  final count = points.length;
  if (count < 3) return path;
  Offset midpoint(int i) => (points[i % count] + points[(i + 1) % count]) / 2;
  final start = midpoint(0);
  path.moveTo(start.dx, start.dy);
  for (var i = 1; i <= count; i++) {
    final control = points[i % count];
    final end = midpoint(i);
    path.quadraticBezierTo(control.dx, control.dy, end.dx, end.dy);
  }
  return path..close();
}
