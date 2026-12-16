import 'dart:ui';

import 'package:flutter/rendering.dart';

import '../../../domain/models/notebook_page.dart';

/// Rules a page of [pageSize], in PDF points, with [style]. Spacing is in
/// points too, so it scales with the page like real paper.
class PaperPainter extends CustomPainter {
  const PaperPainter(this.style, {required this.pageSize});

  final PaperStyle style;
  final Size pageSize;

  /// Distance between ruled lines: about 7.8 mm, between college and wide
  /// rule.
  static const lineSpacing = 22.0;

  /// Space above the first ruled line, for a heading, and the margin line's
  /// distance from the left edge: one inch each.
  static const topSpace = 72.0;
  static const marginLine = 72.0;

  /// Size of grid squares and distance between dots: 5 mm.
  static const gridSpacing = 72 / 25.4 * 5;

  static const _lineColor = Color(0xFFC5D5E8);
  static const _marginColor = Color(0xFFF2B8B5);
  static const _dotColor = Color(0xFFA9B7C1);

  @override
  void paint(Canvas canvas, Size size) {
    if (style == PaperStyle.blank) return;
    canvas
      ..save()
      ..scale(size.width / pageSize.width);
    switch (style) {
      case PaperStyle.blank:
        break;
      case PaperStyle.lined:
        _paintLines(canvas);
      case PaperStyle.grid:
        _paintGrid(canvas);
      case PaperStyle.dotted:
        _paintDots(canvas);
    }
    canvas.restore();
  }

  void _paintLines(Canvas canvas) {
    final width = pageSize.width;
    final height = pageSize.height;
    final line = Paint()
      ..color = _lineColor
      ..strokeWidth = 0.6;
    for (var y = topSpace; y < height - lineSpacing; y += lineSpacing) {
      canvas.drawLine(Offset(0, y), Offset(width, y), line);
    }
    canvas.drawLine(
      const Offset(marginLine, 0),
      Offset(marginLine, height),
      Paint()
        ..color = _marginColor
        ..strokeWidth = 0.8,
    );
  }

  void _paintGrid(Canvas canvas) {
    final width = pageSize.width;
    final height = pageSize.height;
    final line = Paint()
      ..color = _lineColor
      ..strokeWidth = 0.4;
    for (var x = gridSpacing; x < width; x += gridSpacing) {
      canvas.drawLine(Offset(x, 0), Offset(x, height), line);
    }
    for (var y = gridSpacing; y < height; y += gridSpacing) {
      canvas.drawLine(Offset(0, y), Offset(width, y), line);
    }
  }

  void _paintDots(Canvas canvas) {
    final width = pageSize.width;
    final height = pageSize.height;
    canvas.drawPoints(
      PointMode.points,
      [
        for (var x = gridSpacing; x < width; x += gridSpacing)
          for (var y = gridSpacing; y < height; y += gridSpacing) Offset(x, y),
      ],
      Paint()
        ..color = _dotColor
        ..strokeWidth = 1.4
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(PaperPainter oldDelegate) =>
      oldDelegate.style != style || oldDelegate.pageSize != pageSize;
}
