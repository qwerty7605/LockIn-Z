import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/domain/models/tape_pattern.dart';
import 'package:lockin_z/ui/editor/ink/tape_patterns.dart';

void main() {
  Stroke tape({
    StrokeTool tool = StrokeTool.washi,
    String? pattern = 'paws',
    List<StrokePoint> points = const [
      StrokePoint(x: 10, y: 50),
      StrokePoint(x: 310, y: 50),
    ],
  }) => Stroke(
    id: 't',
    pageId: 'p',
    tool: tool,
    color: 0xFFFFCC80,
    width: 20,
    points: points,
    startedAt: DateTime.utc(2026),
    pattern: pattern,
  );

  Iterable<Offset> pointsOf(List<MotifShape> shapes) => [
    for (final shape in shapes)
      for (final step in shape.steps)
        ...switch (step) {
          MoveStep(:final to) || LineStep(:final to) => [to],
          CurveStep(:final handle1, :final handle2, :final to) => [
            handle1,
            handle2,
            to,
          ],
          CloseStep() => const <Offset>[],
        },
  ];

  test('plain tape and ink have no pictures', () {
    expect(tapeMotifs(tape(pattern: null)), isEmpty);
    expect(tapeMotifs(tape(tool: StrokeTool.pen)), isEmpty);
    expect(tapeMotifs(tape(pattern: 'from a newer app')), isEmpty);
  });

  test('every pattern stays inside its strip', () {
    for (final pattern in TapePattern.values) {
      final shapes = tapeMotifs(tape(pattern: pattern.name));
      expect(shapes, isNotEmpty, reason: pattern.name);
      for (final point in pointsOf(shapes)) {
        expect(point.dy, inInclusiveRange(39, 61), reason: pattern.name);
        expect(point.dx, inInclusiveRange(9, 311), reason: pattern.name);
      }
    }
  });

  test('a strip without end has only so many pictures', () {
    final time = Stopwatch()..start();
    final shapes = tapeMotifs(
      tape(
        points: [
          for (var i = 0; i < 2000; i++)
            StrokePoint(x: i.isEven ? -20000 : 20000, y: i.toDouble()),
        ],
      ),
    );

    expect(shapes.length, inInclusiveRange(3000, 30000));
    expect(time.elapsed, lessThan(const Duration(seconds: 5)));
  });

  test('pictures follow the strip around corners', () {
    final shapes = tapeMotifs(
      tape(
        points: const [
          StrokePoint(x: 0, y: 0),
          StrokePoint(x: 200, y: 0),
          StrokePoint(x: 200, y: 200),
        ],
      ),
    );
    final points = pointsOf(shapes);
    expect(points.any((point) => point.dy > 100), isTrue);
    expect(points.any((point) => point.dx < 100), isTrue);
  });
}
