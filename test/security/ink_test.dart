// Trying this much takes a while, and longer beside other tests.
@Timeout(Duration(minutes: 5))
library;

import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/stroke_points_converter.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/domain/models/tape_pattern.dart';
import 'package:lockin_z/ui/editor/ink/pdf_shapes.dart';
import 'package:lockin_z/ui/editor/ink/rendered_stroke.dart';

/// Ink in a notebook file can have any points. Drawing it must end, and
/// soon: one stroke that takes minutes would hang the app each time its
/// notebook opens.
void main() {
  StrokePoint at(double x, double y, [double pressure = 0.5]) =>
      StrokePoint(x: x, y: y, pressure: pressure);

  final lines = <String, List<StrokePoint>>{
    'no points': [],
    'one point': [at(50, 50)],
    'one point many times': [for (var i = 0; i < 50; i++) at(50, 50)],
    'points nowhere': [
      at(double.nan, 5),
      at(50, double.negativeInfinity),
      at(70, 70),
    ],
    'points far away': [at(-3e38, -1e7), at(20000, 3e38), at(60, 60)],
    'impossible pressure': [
      at(10, 10, 1e30),
      at(60, 90, -1e30),
      at(90, 90, double.nan),
    ],
    'jumps across the page': [
      for (var i = 0; i < 2000; i++) at(i.isEven ? 0 : 595, i % 840),
    ],
    'countless points': [
      for (var i = 0; i < 60000; i++)
        at(300 + 200 * math.cos(i / 50), 400 + 200 * math.sin(i / 50)),
    ],
  };

  for (final tool in StrokeTool.values) {
    test('${tool.name} with any points can be drawn', () {
      final random = math.Random(tool.index);
      for (final MapEntry(key: name, value: points) in lines.entries) {
        // As it's read from a notebook file.
        const converter = StrokePointsConverter();
        final read = converter.fromSql(converter.toSql(points));
        for (final width in [0.01, 20.0, 2000.0]) {
          final pattern = tool == StrokeTool.tape
              ? TapePattern.values[random.nextInt(TapePattern.values.length)]
              : null;
          final stroke = Stroke(
            id: 's',
            pageId: 'p',
            tool: tool,
            color: 0xFF000000,
            width: width,
            points: read,
            pattern: pattern?.name,
            roundEnds: 0.5,
            startedAt: DateTime.utc(2026, 12, 20),
          );
          final time = Stopwatch()..start();

          final drawn = RenderedStroke(stroke)..buildShapes();
          final recorder = PictureRecorder();
          drawn.paintOn(Canvas(recorder), drawn.paint);
          recorder.endRecording().dispose();
          expect(drawn.bounds.isFinite, isTrue, reason: '$name, $width');
          // And as it's exported.
          strokeShapes(stroke);

          // A second or two, or more on a busy computer.
          expect(
            time.elapsed,
            lessThan(const Duration(seconds: 30)),
            reason: '$name, $width, ${pattern?.name}',
          );
        }
      }
    });
  }
}
