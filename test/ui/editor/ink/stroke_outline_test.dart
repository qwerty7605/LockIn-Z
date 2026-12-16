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
    final bounds = strokeOutline(
      _line(),
      tool: StrokeTool.pen,
      width: 4,
    ).getBounds();

    expect(bounds.height, closeTo(4, 0.5));
    expect(bounds.center.dy, closeTo(50, 0.5));
    expect(bounds.width, greaterThan(95));
  });

  test('pressing harder draws a wider line', () {
    final light = strokeOutline(
      _line(pressure: 0.1),
      tool: StrokeTool.pen,
      width: 4,
    ).getBounds();
    final hard = strokeOutline(
      _line(pressure: 0.9),
      tool: StrokeTool.pen,
      width: 4,
    ).getBounds();

    expect(hard.height, greaterThan(light.height * 2));
  });

  test('a single tap leaves a dot', () {
    final dot = strokeOutline(
      const [StrokePoint(x: 20, y: 30)],
      tool: StrokeTool.pen,
      width: 4,
    ).getBounds();

    expect(dot.isEmpty, isFalse);
    expect(dot.center.dx, closeTo(20, 0.5));
    expect(dot.center.dy, closeTo(30, 0.5));
  });

  test('no points means no outline', () {
    expect(
      strokeOutline(
        const [],
        tool: StrokeTool.pen,
        width: 4,
      ).getBounds().isEmpty,
      isTrue,
    );
  });

  test('the highlighter keeps one width whatever the pressure', () {
    double height(double pressure) => strokeOutline(
      _line(pressure: pressure),
      tool: StrokeTool.highlighter,
      width: 10,
    ).getBounds().height;

    expect(height(0.1), closeTo(height(0.9), 0.01));
    expect(height(0.5), closeTo(10, 0.5));
  });

  test('the brush comes to a point at both ends', () {
    final brush = strokeOutline(_line(), tool: StrokeTool.brush, width: 6);

    expect(brush.contains(const Offset(60, 52)), isTrue);
    expect(brush.contains(const Offset(12, 52)), isFalse);
    expect(brush.contains(const Offset(108, 52)), isFalse);
  });

  test('strokeHalfWidth matches the drawn width of every tool', () {
    for (final tool in StrokeTool.values) {
      final drawn = strokeOutline(
        _line(pressure: 0.8),
        tool: tool,
        width: 4,
      ).getBounds();

      expect(
        drawn.height / 2,
        closeTo(strokeHalfWidth(tool, 4, 0.8), 0.3),
        reason: tool.name,
      );
    }
  });
}
