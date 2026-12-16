import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/ui/editor/ink/rendered_stroke.dart';

Stroke _stroke(StrokeTool tool, List<StrokePoint> points) => Stroke(
  id: 'stroke',
  pageId: 'page',
  tool: tool,
  color: 0xFF000000,
  width: 4,
  points: points,
  startedAt: DateTime.utc(2026),
);

void main() {
  test('lines keep sharp corners', () {
    final corner = RenderedStroke(
      _stroke(StrokeTool.line, const [
        StrokePoint(x: 10, y: 10),
        StrokePoint(x: 100, y: 10),
        StrokePoint(x: 100, y: 100),
      ]),
    );

    expect(corner.paint.style, PaintingStyle.stroke);
    expect(corner.paint.strokeWidth, 4);
    expect(corner.bounds, const Rect.fromLTRB(8, 8, 102, 102));
  });

  test('a line of one point still shows a dot', () {
    final dot = RenderedStroke(
      _stroke(StrokeTool.line, const [StrokePoint(x: 10, y: 10)]),
    );

    expect(dot.paint.style, PaintingStyle.fill);
    expect(dot.bounds.isEmpty, isFalse);
  });

  test('pen ink is a filled outline', () {
    final pen = RenderedStroke(
      _stroke(StrokeTool.pen, const [
        StrokePoint(x: 10, y: 10),
        StrokePoint(x: 100, y: 10),
      ]),
    );

    expect(pen.paint.style, PaintingStyle.fill);
    expect(pen.bounds.height, closeTo(4, 0.5));
  });

  test('faded ink keeps its look, much lighter', () {
    final highlight = RenderedStroke(
      _stroke(StrokeTool.highlighter, const [
        StrokePoint(x: 10, y: 10),
        StrokePoint(x: 100, y: 10),
      ]),
    );

    expect(highlight.fadedPaint.blendMode, BlendMode.multiply);
    expect(
      highlight.fadedPaint.color.a,
      closeTo(highlight.paint.color.a * fadedOpacity, 0.01),
    );
  });
}
