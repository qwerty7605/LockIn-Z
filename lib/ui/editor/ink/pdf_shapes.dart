import 'dart:ui';

import '../../../domain/models/notebook_page.dart';
import '../../../domain/models/page_export.dart';
import '../../../domain/models/stroke.dart';
import '../widgets/paper_ruling.dart';
import '../widgets/planner_print.dart';
import 'rendered_stroke.dart';
import 'stroke_outline.dart';
import 'tape_patterns.dart';

/// How far a cubic curve's handles reach to draw a quarter circle, as a
/// share of the radius.
const _circleHandle = 0.5522847498;

/// [stroke] as PDF shapes that look as it does on screen: its ink, then
/// the pictures printed on patterned tape.
List<PdfShape> strokeShapes(Stroke stroke, {bool onDark = false}) => [
  ?strokeShape(stroke, onDark: onDark),
  for (final motif in tapeMotifs(stroke)) _motifShape(motif),
];

PdfShape _motifShape(MotifShape motif) {
  final path = PdfPathBuilder();
  for (final step in motif.steps) {
    switch (step) {
      case MoveStep(:final to):
        path.moveTo(to.dx, to.dy);
      case LineStep(:final to):
        path.lineTo(to.dx, to.dy);
      case CurveStep(:final handle1, :final handle2, :final to):
        path.curveTo(
          handle1.dx,
          handle1.dy,
          handle2.dx,
          handle2.dy,
          to.dx,
          to.dy,
        );
      case CloseStep():
        path.closePath();
    }
  }
  return PdfShape.fill(path.build(), color: motif.color);
}

/// [stroke] as a PDF shape that looks as it does on screen; null if it
/// draws nothing. [onDark] is whether it's on dark paper, where ink that
/// multiplies with the paper wouldn't show.
PdfShape? strokeShape(Stroke stroke, {bool onDark = false}) {
  final look = inkLook(stroke.tool);
  final multiply = look.multiply && !onDark;
  final base = Color(stroke.color);
  final color = base.withValues(alpha: base.a * look.opacity).toARGB32();
  final path = PdfPathBuilder();
  if (isRoundTape(stroke)) {
    final outline = roundTapeOutline(stroke);
    if (outline.isEmpty) return null;
    path.moveTo(outline.first.dx, outline.first.dy);
    for (final point in outline.skip(1)) {
      path.lineTo(point.dx, point.dy);
    }
    path.closePath();
    return PdfShape.fill(path.build(), color: color, multiply: multiply);
  }
  if (isPolyline(stroke)) {
    final points = stroke.points;
    path.moveTo(points.first.x, points.first.y);
    for (final point in points.skip(1)) {
      path.lineTo(point.x, point.y);
    }
    return PdfShape.lines(
      path.build(),
      color: color,
      lineWidth: stroke.width,
      roundEnds: hasRoundEnds(stroke.tool),
      multiply: multiply,
    );
  }
  var current = Offset.zero;
  traceClosedCurve(
    strokeOutlinePoints(stroke.points, tool: stroke.tool, width: stroke.width),
    moveTo: (point) {
      path.moveTo(point.dx, point.dy);
      current = point;
    },
    quadraticTo: (control, end) {
      // PDFs have only cubic curves; this one draws the same as the
      // quadratic curve on screen.
      final handle1 = current + (control - current) * (2 / 3);
      final handle2 = end + (control - end) * (2 / 3);
      path.curveTo(
        handle1.dx,
        handle1.dy,
        handle2.dx,
        handle2.dy,
        end.dx,
        end.dy,
      );
      current = end;
    },
  );
  if (path.isEmpty) return null;
  path.closePath();
  return PdfShape.fill(path.build(), color: color, multiply: multiply);
}

/// [paper] on a page of [pageSize], as PDF shapes: its color, if it's
/// [filled] and not white, and its lines or dots.
List<PdfShape> paperShapes(
  PagePaper paper,
  Size pageSize, {
  bool filled = true,
}) => [
  if (filled && paper.color != PagePaper.white)
    PdfShape.fill(
      (PdfPathBuilder()
            ..moveTo(0, 0)
            ..lineTo(pageSize.width, 0)
            ..lineTo(pageSize.width, pageSize.height)
            ..lineTo(0, pageSize.height)
            ..closePath())
          .build(),
      color: paper.color,
    ),
  for (final marks in [
    ...paperRuling(paper, pageSize),
    ...plannerMarks(paper, pageSize),
  ])
    marks.areDots ? _dots(marks) : _lines(marks),
];

PdfShape _lines(RulingMarks marks) {
  final points = marks.points;
  final path = PdfPathBuilder();
  for (var i = 0; i + 1 < points.length; i += 2) {
    path
      ..moveTo(points[i].dx, points[i].dy)
      ..lineTo(points[i + 1].dx, points[i + 1].dy);
  }
  return PdfShape.lines(
    path.build(),
    color: marks.color.toARGB32(),
    lineWidth: marks.width,
  );
}

/// Round dots, each a circle of four curves.
PdfShape _dots(RulingMarks marks) {
  final radius = marks.width / 2;
  final reach = radius * _circleHandle;
  final path = PdfPathBuilder();
  for (final Offset(dx: x, dy: y) in marks.points) {
    path
      ..moveTo(x + radius, y)
      ..curveTo(x + radius, y + reach, x + reach, y + radius, x, y + radius)
      ..curveTo(x - reach, y + radius, x - radius, y + reach, x - radius, y)
      ..curveTo(x - radius, y - reach, x - reach, y - radius, x, y - radius)
      ..curveTo(x + reach, y - radius, x + radius, y - reach, x + radius, y)
      ..closePath();
  }
  return PdfShape.fill(path.build(), color: marks.color.toARGB32());
}
