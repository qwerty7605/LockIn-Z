import 'dart:ui';

import '../../../domain/models/stroke.dart';
import 'stroke_outline.dart';

/// A stroke with its outline built once, so repainting the page is cheap.
class RenderedStroke {
  RenderedStroke(this.stroke, {bool isComplete = true})
    : path = strokeOutline(
        stroke.points,
        tool: stroke.tool,
        width: stroke.width,
        isComplete: isComplete,
      ),
      paint = _paintFor(stroke);

  final Stroke stroke;

  /// The outline in page coordinates.
  final Path path;
  final Paint paint;

  /// The area the stroke covers, in page coordinates.
  late final Rect bounds = path.getBounds();
}

Paint _paintFor(Stroke stroke) {
  final color = Color(stroke.color);
  return switch (stroke.tool) {
    StrokeTool.pen || StrokeTool.brush => Paint()..color = color,
    // Graphite: slightly see-through, so crossing lines look darker.
    StrokeTool.pencil =>
      Paint()..color = color.withValues(alpha: color.a * 0.8),
    // See-through, and multiplied so ink underneath stays dark, as with a
    // real highlighter.
    StrokeTool.highlighter =>
      Paint()
        ..color = color.withValues(alpha: color.a * 0.4)
        ..blendMode = BlendMode.multiply,
  };
}
