import 'dart:ui';

import '../../../domain/models/notebook_page.dart';
import '../../../domain/models/page_export.dart';
import '../../../domain/models/stroke.dart';
import '../widgets/paper_ruling.dart';
import 'rendered_stroke.dart';
import 'stroke_outline.dart';

/// How far a cubic curve's handles reach to draw a quarter circle, as a
/// share of the radius.
const _circleHandle = 0.5522847498;

/// [stroke] as a PDF shape that looks as it does on screen; null if it
/// draws nothing.
PdfShape? strokeShape(Stroke stroke) {
  final look = inkLook(stroke.tool);
  final base = Color(stroke.color);
  final color = base.withValues(alpha: base.a * look.opacity).toARGB32();
  final path = PdfPathBuilder();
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
      multiply: look.multiply,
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
  return PdfShape.fill(path.build(), color: color, multiply: look.multiply);
}

/// The ruling of [style] on a page of [pageSize], as PDF shapes.
List<PdfShape> paperShapes(PaperStyle style, Size pageSize) => [
  for (final marks in paperRuling(style, pageSize))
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
