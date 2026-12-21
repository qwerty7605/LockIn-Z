import 'dart:math' as math;
import 'dart:ui';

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

  for (final kind in ShapeKind.values) {
    test('${kind.label} can be drawn any way and any size', () {
      const from = Offset(200, 300);
      for (final drag in const [
        Offset(120, 80),
        Offset(-120, 80),
        Offset(120, -80),
        Offset(-120, -80),
        Offset(100, 0),
        Offset(0, 100),
        Offset(1, 1),
        Offset.zero,
      ]) {
        final points = _shape(kind, from, from + drag);
        expect(points.length, inInclusiveRange(2, 800), reason: '$drag');
        expect(
          points.every((point) => point.isFinite),
          isTrue,
          reason: '$drag',
        );
        // Lines may bulge to the side; nothing strays far.
        final room = Rect.fromPoints(from, from + drag).inflate(60);
        expect(points.every(room.contains), isTrue, reason: '$drag');
      }
    });
  }

  test('shapes that fill a box touch all its sides', () {
    const box = Rect.fromLTRB(10, 20, 130, 100);
    for (final kind in ShapeKind.values) {
      if (kind.group == ShapeGroup.lines ||
          const {
            ShapeKind.numberLine,
            ShapeKind.resistor,
            ShapeKind.spring,
          }.contains(kind)) {
        continue;
      }
      final points = _shape(kind, box.topLeft, box.bottomRight);
      double least(double Function(Offset) value) =>
          points.map(value).reduce(math.min);
      final covers = Rect.fromLTRB(
        least((p) => p.dx),
        least((p) => p.dy),
        -least((p) => -p.dx),
        -least((p) => -p.dy),
      );
      for (final (side, wanted) in [
        (covers.left, box.left),
        (covers.top, box.top),
        (covers.right, box.right),
        (covers.bottom, box.bottom),
      ]) {
        // Arrows' heads are on both sides of the edge they're along.
        final stray = switch (kind) {
          ShapeKind.axes || ShapeKind.spaceAxes => 6,
          _ => 1,
        };
        expect(side, closeTo(wanted, stray), reason: kind.label);
      }
    }
  });

  test('a nearly square box becomes a square', () {
    final points = _shape(
      ShapeKind.ellipse,
      const Offset(100, 100),
      const Offset(196, 0),
    );
    for (final point in points) {
      expect((point - const Offset(150, 50)).distance, closeTo(50, 1e-6));
    }
  });

  test('a right triangle faces the way it is dragged', () {
    expect(
      _shape(
        ShapeKind.rightTriangle,
        const Offset(100, 0),
        const Offset(0, 50),
      ),
      const [Offset(100, 0), Offset(0, 50), Offset(100, 50), Offset(100, 0)],
    );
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
