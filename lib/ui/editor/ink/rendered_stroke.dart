import 'dart:ui';

import '../../../domain/models/stroke.dart';
import 'stroke_outline.dart';

/// A stroke with its outline built once, so repainting the page is cheap.
class RenderedStroke {
  RenderedStroke(this.stroke, {bool isComplete = true})
    : path = strokeOutline(
        stroke.points,
        width: stroke.width,
        isComplete: isComplete,
      ),
      paint = Paint()..color = Color(stroke.color);

  final Stroke stroke;

  /// The outline in page coordinates.
  final Path path;
  final Paint paint;
}
