import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/ui/editor/ink/stroke_outline.dart';

/// A straight, horizontal stroke from x = 10 to x = 110 at y = 50.
List<StrokePoint> _line({double pressure = StrokePoint.defaultPressure}) => [
  for (var x = 10.0; x <= 110; x += 2)
    StrokePoint(x: x, y: 50, pressure: pressure),
];

void main() {
  test('at the default pressure the line is as wide as asked', () {
    final bounds = strokeOutline(_line(), width: 4).getBounds();

    expect(bounds.height, closeTo(4, 0.5));
    expect(bounds.center.dy, closeTo(50, 0.5));
    expect(bounds.width, greaterThan(95));
  });

  test('pressing harder draws a wider line', () {
    final light = strokeOutline(_line(pressure: 0.1), width: 4).getBounds();
    final hard = strokeOutline(_line(pressure: 0.9), width: 4).getBounds();

    expect(hard.height, greaterThan(light.height * 2));
  });

  test('a single tap leaves a dot', () {
    final dot = strokeOutline(const [
      StrokePoint(x: 20, y: 30),
    ], width: 4).getBounds();

    expect(dot.isEmpty, isFalse);
    expect(dot.center.dx, closeTo(20, 0.5));
    expect(dot.center.dy, closeTo(30, 0.5));
  });

  test('no points means no outline', () {
    expect(strokeOutline(const [], width: 4).getBounds().isEmpty, isTrue);
  });
}
