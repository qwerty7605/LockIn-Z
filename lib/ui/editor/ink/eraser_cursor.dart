import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';

import '../../../domain/models/notebook_page.dart';

/// Where the eraser is while erasing, in page coordinates.
@immutable
class EraserCursor {
  const EraserCursor(this.center, this.radius);

  final Offset center;
  final double radius;
}

/// Outlines the eraser, so the user sees what it covers.
class EraserCursorPainter extends CustomPainter {
  EraserCursorPainter(this.cursor) : super(repaint: cursor);

  final ValueListenable<EraserCursor?> cursor;

  @override
  void paint(Canvas canvas, Size size) {
    final eraser = cursor.value;
    if (eraser == null) return;
    final scale = size.width / NotebookPage.width;
    final center = eraser.center * scale;
    final radius = eraser.radius * scale;
    canvas
      ..drawCircle(center, radius, Paint()..color = const Color(0x14000000))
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
      oldDelegate.cursor != cursor;
}
