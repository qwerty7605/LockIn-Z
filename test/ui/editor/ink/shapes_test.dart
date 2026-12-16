import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/ui/editor/ink/shapes.dart';

List<Offset> _shape(ShapeKind kind, Offset from, Offset to) => [
  for (final point in shapePoints(kind, from, to, width: 2))
    Offset(point.x, point.y),
];

void main() {
  test('a line joins the two points', () {
    expect(_shape(ShapeKind.line, const Offset(10, 20), const Offset(30, 40)), [
      const Offset(10, 20),
      const Offset(30, 40),
    ]);
  });

  test('a rectangle goes round its four corners and closes', () {
    expect(
      _shape(ShapeKind.rectangle, const Offset(10, 20), const Offset(30, 40)),
      const [
        Offset(10, 20),
        Offset(30, 20),
        Offset(30, 40),
        Offset(10, 40),
        Offset(10, 20),
      ],
    );
  });

  test('an ellipse fits the box and closes', () {
    final points = _shape(
      ShapeKind.ellipse,
      const Offset(0, 0),
      const Offset(100, 50),
    );

    for (final p in points) {
      final x = (p.dx - 50) / 50;
      final y = (p.dy - 25) / 25;
      expect(x * x + y * y, closeTo(1, 1e-9));
    }
    expect((points.first - points.last).distance, lessThan(1e-9));
  });

  test('an arrow has a head at the end, even on both sides', () {
    final points = _shape(
      ShapeKind.arrow,
      const Offset(0, 50),
      const Offset(100, 50),
    );

    expect(points, hasLength(5));
    expect(points[1], const Offset(100, 50));
    expect(points[3], const Offset(100, 50));
    final (left, right) = (points[2], points[4]);
    expect(left.dx, closeTo(right.dx, 1e-9));
    expect(left.dy - 50, closeTo(50 - right.dy, 1e-9));
    expect((left - points[1]).distance, closeTo(10, 1e-9));
    expect(left.dx, lessThan(100));
  });

  test('a short arrow gets a smaller head', () {
    final points = _shape(
      ShapeKind.arrow,
      const Offset(0, 0),
      const Offset(10, 0),
    );

    expect((points[2] - points[1]).distance, closeTo(4, 1e-9));
    expect(points[2].dy.abs(), closeTo(4 * math.sin(0.5), 1e-9));
  });

  test('every point has the default pressure', () {
    final points = shapePoints(
      ShapeKind.ellipse,
      Offset.zero,
      const Offset(10, 10),
      width: 2,
    );

    expect(
      points.every((p) => p.pressure == StrokePoint.defaultPressure),
      isTrue,
    );
  });
}
