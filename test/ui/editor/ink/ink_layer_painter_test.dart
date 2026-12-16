import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/ui/editor/ink/ink_layer_painter.dart';
import 'package:lockin_z/ui/editor/ink/rendered_stroke.dart';

/// Keeps the paint of each path drawn.
class _Canvas extends Fake implements Canvas {
  final paints = <Paint>[];

  @override
  void save() {}

  @override
  void restore() {}

  @override
  void scale(double sx, [double? sy]) {}

  @override
  void drawPath(Path path, Paint paint) => paints.add(paint);
}

final _recordedAt = DateTime.utc(2026, 12, 16, 9);

RenderedStroke _strokeAt(int seconds) => RenderedStroke(
  Stroke(
    id: '$seconds',
    pageId: 'page',
    tool: StrokeTool.pen,
    color: 0xFF000000,
    width: 2,
    points: const [StrokePoint(x: 1, y: 2), StrokePoint(x: 3, y: 4)],
    startedAt: _recordedAt.add(Duration(seconds: seconds)),
  ),
);

void main() {
  test('draws ink a recording hasn’t reached faded', () {
    final strokes = [_strokeAt(0), _strokeAt(10), _strokeAt(20)];
    final fade = ValueNotifier<InkFade?>((
      from: _recordedAt.add(const Duration(seconds: 10)),
      to: _recordedAt.add(const Duration(seconds: 20)),
    ));
    addTearDown(fade.dispose);
    final painter = InkLayerPainter(
      ValueNotifier(strokes),
      pageWidth: 100,
      fade: fade,
    );
    var repaints = 0;
    painter.addListener(() => repaints++);

    final canvas = _Canvas();
    painter.paint(canvas, const Size(100, 100));
    fade.value = null;

    expect(canvas.paints, [
      strokes[0].paint,
      strokes[1].fadedPaint,
      strokes[2].paint,
    ]);
    expect(repaints, 1);
  });
}
