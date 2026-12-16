import 'dart:ui';

import 'package:flutter/rendering.dart';

import '../../../domain/models/notebook_page.dart';
import 'paper_ruling.dart';

/// Rules a page of [pageSize], in PDF points, with [style].
class PaperPainter extends CustomPainter {
  const PaperPainter(this.style, {required this.pageSize});

  final PaperStyle style;
  final Size pageSize;

  @override
  void paint(Canvas canvas, Size size) {
    final ruling = paperRuling(style, pageSize);
    if (ruling.isEmpty) return;
    canvas
      ..save()
      ..scale(size.width / pageSize.width);
    for (final marks in ruling) {
      canvas.drawPoints(
        marks.areDots ? PointMode.points : PointMode.lines,
        marks.points,
        Paint()
          ..color = marks.color
          ..strokeWidth = marks.width
          ..strokeCap = marks.areDots ? StrokeCap.round : StrokeCap.butt,
      );
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(PaperPainter oldDelegate) =>
      oldDelegate.style != style || oldDelegate.pageSize != pageSize;
}
