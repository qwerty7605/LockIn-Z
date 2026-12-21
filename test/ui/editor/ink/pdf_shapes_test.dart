import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/page_export.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/ui/editor/ink/pdf_shapes.dart';
import 'package:lockin_z/ui/editor/ink/rendered_stroke.dart';
import 'package:lockin_z/ui/editor/widgets/paper_ruling.dart';

const _blue = 0xFF1565C0;

Stroke _stroke(StrokeTool tool, {List<StrokePoint>? points}) => Stroke(
  id: 's',
  pageId: 'p',
  tool: tool,
  color: _blue,
  width: 4,
  points:
      points ??
      const [
        StrokePoint(x: 10, y: 10),
        StrokePoint(x: 40, y: 30, time: 8),
        StrokePoint(x: 80, y: 20, time: 16),
      ],
  startedAt: DateTime.utc(2026),
);

/// The steps of a built path: each code with its numbers.
List<List<double>> _steps(PdfShape shape) {
  final path = shape.path;
  final steps = <List<double>>[];
  for (var i = 0; i < path.length;) {
    final size = switch (path[i]) {
      PdfPathBuilder.move || PdfPathBuilder.line => 3,
      PdfPathBuilder.curve => 7,
      _ => 1,
    };
    steps.add(path.sublist(i, i + size));
    i += size;
  }
  return steps;
}

void main() {
  test('pen strokes are filled outlines of their color', () {
    final shape = strokeShape(_stroke(StrokeTool.pen))!;

    expect(shape.color, _blue);
    expect(shape.lineWidth, isNull);
    expect(shape.multiply, isFalse);
  });

  test('pencil and highlighter keep their see-through look', () {
    final pencil = strokeShape(_stroke(StrokeTool.pencil))!;
    final highlighter = strokeShape(_stroke(StrokeTool.highlighter))!;

    expect(pencil.color >>> 24, closeTo(255 * 0.8, 1));
    expect(pencil.multiply, isFalse);
    expect(highlighter.color >>> 24, closeTo(255 * 0.4, 1));
    expect(highlighter.color & 0xFFFFFF, _blue & 0xFFFFFF);
    expect(highlighter.multiply, isTrue);
  });

  test('outlines follow the curve drawn on screen', () {
    final stroke = _stroke(StrokeTool.pen);
    final steps = _steps(strokeShape(stroke)!);
    final onScreen = RenderedStroke(stroke).bounds.inflate(0.01);

    expect(steps.first.first, PdfPathBuilder.move);
    expect(steps.last, [PdfPathBuilder.close]);
    final curves = steps.where((step) => step.first == PdfPathBuilder.curve);
    expect(curves, isNotEmpty);
    for (final curve in curves) {
      expect(onScreen.contains(Offset(curve[5], curve[6])), isTrue);
    }
  });

  test('lines stay even lines with round ends', () {
    final shape = strokeShape(_stroke(StrokeTool.line))!;

    expect(shape.lineWidth, 4);
    expect(shape.roundEnds, isTrue);
    expect(_steps(shape), [
      [PdfPathBuilder.move, 10, 10],
      [PdfPathBuilder.line, 40, 30],
      [PdfPathBuilder.line, 80, 20],
    ]);
  });

  test('strokes too short to draw become nothing', () {
    expect(strokeShape(_stroke(StrokeTool.pen, points: const [])), isNull);
  });

  test('colored paper is filled, unless a PDF page is under it', () {
    const page = Size(100, 200);
    const cream = PagePaper(color: 0xFFFFF8E7);

    final fill = paperShapes(cream, page).single;

    expect(fill.color, 0xFFFFF8E7);
    expect(fill.lineWidth, isNull);
    expect(paperShapes(cream, page, filled: false), isEmpty);
  });

  test('highlights show on dark paper', () {
    final stroke = _stroke(StrokeTool.highlighter);
    expect(strokeShape(stroke)!.multiply, isTrue);
    expect(strokeShape(stroke, onDark: true)!.multiply, isFalse);
  });

  test('paper is ruled with the lines and dots shown on screen', () {
    const a4 = Size(NotebookPage.a4Width, NotebookPage.a4Height);
    final ruling = paperRuling(const PagePaper(style: PaperStyle.lined), a4);

    final lined = paperShapes(const PagePaper(style: PaperStyle.lined), a4);
    final dotted = paperShapes(const PagePaper(style: PaperStyle.dotted), a4);

    expect(paperShapes(const PagePaper(style: PaperStyle.blank), a4), isEmpty);
    expect(lined, hasLength(ruling.length));
    expect(_steps(lined.first), hasLength(ruling.first.points.length));
    expect(lined.first.lineWidth, ruling.first.width);
    final dots = paperRuling(
      const PagePaper(style: PaperStyle.dotted),
      a4,
    ).single.points.length;
    // Each dot: a move, four curves and a close.
    expect(_steps(dotted.single), hasLength(dots * 6));
    expect(dotted.single.lineWidth, isNull);
  });
}
