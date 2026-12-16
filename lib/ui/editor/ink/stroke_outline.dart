import 'dart:ui';

import 'package:perfect_freehand/perfect_freehand.dart'
    show PointVector, StrokeOptions, getStroke;

import '../../../domain/models/stroke.dart';

/// Builds the filled outline of a stroke, so its width can follow pressure.
/// At the default pressure the line is exactly [width] wide; harder presses
/// widen it up to 1.6 times, lighter ones narrow it to 0.4 times.
/// [isComplete] is false while the stroke is still being drawn.
Path strokeOutline(
  List<StrokePoint> points, {
  required double width,
  bool isComplete = true,
}) {
  final outline = getStroke(
    [for (final point in points) PointVector(point.x, point.y, point.pressure)],
    options: StrokeOptions(
      size: width,
      thinning: 0.6,
      smoothing: 0.5,
      streamline: 0.4,
      simulatePressure: false,
      isComplete: isComplete,
    ),
  );
  return _closedCurve(outline);
}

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
