import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/ui/editor/ink/erasing.dart';

Stroke _stroke(List<StrokePoint> points) => Stroke(
  id: 'stroke',
  pageId: 'page',
  tool: StrokeTool.pen,
  color: 0xFF000000,
  width: 4,
  points: points,
  startedAt: DateTime.utc(2026),
);

/// A line along y = 50 from x = 0 to x = 100 with only its two end points.
/// It's 4 wide, so its ink reaches 2 above and below.
final _line = _stroke(const [
  StrokePoint(x: 0, y: 50, time: 0),
  StrokePoint(x: 100, y: 50, time: 100),
]);

/// An eraser of radius 5 passing down across x = [x]. With the ink's half
/// width it reaches 7 either side.
EraserSweep _across(double x) => EraserSweep(Offset(x, 0), Offset(x, 100), 5);

void main() {
  group('touchesStroke', () {
    test('finds a crossing between two far-apart points', () {
      expect(touchesStroke(_line, _across(50)), isTrue);
    });

    test('counts touching only the edge of the ink', () {
      const sweep = EraserSweep(Offset(40, 56.5), Offset(60, 56.5), 5);

      expect(touchesStroke(_line, sweep), isTrue);
    });

    test('misses ink just out of reach', () {
      const sweep = EraserSweep(Offset(40, 57.5), Offset(60, 57.5), 5);

      expect(touchesStroke(_line, sweep), isFalse);
    });

    test('finds a dot', () {
      final dot = _stroke(const [StrokePoint(x: 20, y: 20)]);

      expect(
        touchesStroke(
          dot,
          const EraserSweep(Offset(24, 20), Offset(24, 20), 3),
        ),
        isTrue,
      );
      expect(
        touchesStroke(
          dot,
          const EraserSweep(Offset(30, 20), Offset(30, 20), 3),
        ),
        isFalse,
      );
    });
  });

  group('eraseFromStroke', () {
    test('cuts a gap where the eraser reaches the ink', () {
      final pieces = eraseFromStroke(_line, _across(50))!;

      expect(pieces, hasLength(2));
      expect(pieces.first.first.x, 0);
      expect(pieces.first.last.x, inInclusiveRange(42, 43));
      expect(pieces.last.first.x, inInclusiveRange(57, 58));
      expect(pieces.last.last.x, 100);
    });

    test('gives points it adds a time between their neighbors', () {
      final cutEnd = eraseFromStroke(_line, _across(50))!.first.last;

      expect(cutEnd.time, closeTo(cutEnd.x, 1));
    });

    test('keeps points away from the eraser as they were', () {
      final stroke = _stroke([
        for (var x = 0.0; x <= 100; x += 10) StrokePoint(x: x, y: 50),
      ]);

      final pieces = eraseFromStroke(stroke, _across(50))!;

      expect(pieces.first.take(5).map((p) => p.x), [0, 10, 20, 30, 40]);
      expect(pieces.last.reversed.take(4).map((p) => p.x), [100, 90, 80, 70]);
    });

    test('returns null when the eraser misses', () {
      const sweep = EraserSweep(Offset(40, 80), Offset(60, 80), 5);

      expect(eraseFromStroke(_line, sweep), isNull);
    });

    test('returns no pieces when the eraser covers the whole stroke', () {
      final short = _stroke(const [
        StrokePoint(x: 48, y: 50),
        StrokePoint(x: 52, y: 50),
      ]);

      expect(eraseFromStroke(short, _across(50)), isEmpty);
    });

    test('drops a single point left after a cut', () {
      final stroke = _stroke(const [
        StrokePoint(x: 40, y: 50),
        StrokePoint(x: 50, y: 50),
        StrokePoint(x: 57.5, y: 50),
      ]);

      final pieces = eraseFromStroke(stroke, _across(50))!;

      expect(pieces, hasLength(1));
      expect(pieces.single.last.x, lessThan(43));
    });
  });
}
