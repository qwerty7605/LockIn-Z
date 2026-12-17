import 'dart:ui';

import 'package:flutter/rendering.dart';

import '../../../domain/models/notebook_page.dart';
import 'paper_ruling.dart';

/// Rules a page of [pageSize], in PDF points, with [paper]'s lines or dots.
class PaperPainter extends CustomPainter {
  const PaperPainter(this.paper, {required this.pageSize});

  final PagePaper paper;
  final Size pageSize;

  @override
  void paint(Canvas canvas, Size size) {
    final ruling = paperRuling(paper, pageSize);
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
      oldDelegate.paper != paper || oldDelegate.pageSize != pageSize;
}
