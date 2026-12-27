import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../view_models/find_view_model.dart';
import '../view_models/word_places.dart';

/// Marks the words that were looked for on their page, like a highlighter:
/// all in yellow, and the ones being shown in orange with a line around them.
class FoundWordsPainter extends CustomPainter {
  FoundWordsPainter(this.found, {required this.pageWidth, this.onDark = false})
    : super(repaint: found);

  final ValueListenable<FoundOnPage> found;

  /// The page's width in page coordinates.
  final double pageWidth;

  /// Whether the paper is dark.
  final bool onDark;

  // Not from the theme: the paper has the same color in the light and the
  // dark look.
  static const _yellow = Color(0xFFFFE14D);
  static const _yellowLine = Color(0xFFC79A00);
  static const _orange = Color(0xFFFFA63D);
  static const _orangeLine = Color(0xFFD84315);

  @override
  void paint(Canvas canvas, Size size) {
    final (:places, :shown) = found.value;
    if (places.isEmpty) return;
    final scale = size.width / pageWidth;
    canvas
      ..save()
      ..scale(scale);
    for (final place in places) {
      if (place != shown) {
        _mark(canvas, place, _yellow, _yellowLine, 1.5 / scale);
      }
    }
    if (shown != null) _mark(canvas, shown, _orange, _orangeLine, 2.5 / scale);
    canvas.restore();
  }

  /// Colors in [place] with [color], and draws a line [width] points wide
  /// around it, which shows on a dark photo too.
  void _mark(
    Canvas canvas,
    WordPlace place,
    Color color,
    Color line,
    double width,
  ) {
    final fill = Paint()
      ..color = onDark ? color.withValues(alpha: 0.4) : color
      ..blendMode = onDark ? BlendMode.srcOver : BlendMode.multiply;
    final outline = Paint()
      ..color = line
      ..style = PaintingStyle.stroke
      ..strokeWidth = width;
    for (final box in place.boxes) {
      final area = RRect.fromRectAndRadius(
        Rect.fromCenter(
          center: Offset.zero,
          width: box.width,
          height: box.height,
        ).inflate(_around),
        const Radius.circular(_around),
      );
      canvas
        ..save()
        ..translate(box.center.dx, box.center.dy)
        ..rotate(place.angle)
        ..drawRRect(area, fill)
        ..drawRRect(area, outline)
        ..restore();
    }
  }

  /// How far a mark reaches around the letters, in page points.
  static const _around = 1.5;

  @override
  bool shouldRepaint(FoundWordsPainter oldDelegate) =>
      oldDelegate.found != found ||
      oldDelegate.pageWidth != pageWidth ||
      oldDelegate.onDark != onDark;
}
