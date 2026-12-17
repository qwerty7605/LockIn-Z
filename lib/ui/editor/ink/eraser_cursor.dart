import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

/// Where the eraser is while erasing, in page coordinates.
@immutable
class EraserCursor {
  const EraserCursor(this.center, this.radius);

  final Offset center;
  final double radius;
}

/// Outlines the eraser, so the user sees what it covers.
class EraserCursorPainter extends CustomPainter {
  EraserCursorPainter(this.cursor, {required this.pageWidth})
    : super(repaint: cursor);

  final ValueListenable<EraserCursor?> cursor;

  /// The page's width in page coordinates.
  final double pageWidth;

  @override
  void paint(Canvas canvas, Size size) {
    final eraser = cursor.value;
    if (eraser == null) return;
    final scale = size.width / pageWidth;
    final center = eraser.center * scale;
    final radius = eraser.radius * scale;
    canvas
      ..drawCircle(center, radius, Paint()..color = const Color(0x14000000))
      // Light around dark, to show on any paper.
      ..drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5
          ..color = const Color(0x80FFFFFF),
      )
      ..drawCircle(
        center,
        radius,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..color = const Color(0x99000000),
      );
  }

  @override
  bool shouldRepaint(EraserCursorPainter oldDelegate) =>
      oldDelegate.cursor != cursor || oldDelegate.pageWidth != pageWidth;
}
