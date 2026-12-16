import 'dart:ui';

import '../../../domain/models/stroke.dart';
import 'stroke_outline.dart';

/// A stroke with its path built once, so repainting the page is cheap.
class RenderedStroke {
  RenderedStroke(this.stroke, {bool isComplete = true})
    : path = _pathFor(stroke, isComplete),
      paint = _paintFor(stroke);

  final Stroke stroke;

  /// The shape to draw with [paint], in page coordinates.
  final Path path;
  final Paint paint;

  /// [paint], much lighter: for ink a recording playing hasn't reached.
  late final Paint fadedPaint = Paint.from(paint)
    ..color = paint.color.withValues(alpha: paint.color.a * fadedOpacity);

  /// The area the stroke covers, in page coordinates.
  late final Rect bounds = isPolyline(stroke)
      ? path.getBounds().inflate(stroke.width / 2)
      : path.getBounds();
}

/// How much of its color faded ink keeps.
const fadedOpacity = 0.2;

/// How see-through each tool's ink is, and whether it multiplies with what's
/// under it.
({double opacity, bool multiply}) inkLook(StrokeTool tool) => switch (tool) {
  StrokeTool.pen ||
  StrokeTool.brush ||
  StrokeTool.line => (opacity: 1, multiply: false),
  // Graphite: slightly see-through, so crossing lines look darker.
  StrokeTool.pencil => (opacity: 0.8, multiply: false),
  // See-through, and multiplied so ink underneath stays dark, as with a
  // real highlighter.
  StrokeTool.highlighter => (opacity: 0.4, multiply: true),
};

/// Whether [stroke] is drawn as an even polyline, so shapes keep sharp
/// corners. Everything else is a filled outline whose width follows the
/// pressure.
bool isPolyline(Stroke stroke) =>
    stroke.tool == StrokeTool.line && stroke.points.length > 1;

Path _pathFor(Stroke stroke, bool isComplete) {
  final points = stroke.points;
  if (isPolyline(stroke)) {
    final path = Path()..moveTo(points.first.x, points.first.y);
    for (final point in points.skip(1)) {
      path.lineTo(point.x, point.y);
    }
    return path;
  }
  return strokeOutline(
    points,
    tool: stroke.tool,
    width: stroke.width,
    isComplete: isComplete,
  );
}

Paint _paintFor(Stroke stroke) {
  final color = Color(stroke.color);
  if (isPolyline(stroke)) {
    return Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke.width
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
  }
  final look = inkLook(stroke.tool);
  final paint = Paint()
    ..color = color.withValues(alpha: color.a * look.opacity);
  if (look.multiply) paint.blendMode = BlendMode.multiply;
  return paint;
}
