import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/editor/ink/shape_recognition.dart';

import '../../../helpers/geometry.dart';

/// Points along the lines through [corners], each a little off, as a hand
/// draws.
List<Offset> _drawn(List<Offset> corners, {double shake = 1.5, int seed = 1}) {
  final random = math.Random(seed);
  return [
    for (var i = 1; i < corners.length; i++)
      for (var k = 0; k < 20; k++)
        Offset.lerp(corners[i - 1], corners[i], k / 20)! +
            Offset(
              (random.nextDouble() - 0.5) * 2 * shake,
              (random.nextDouble() - 0.5) * 2 * shake,
            ),
    corners.last,
  ];
}

/// A loop around (200, 200), [width] by [height], wobbling by [wobble] of
/// its size, that ends [short] of a full turn.
List<Offset> _loop(
  double width,
  double height, {
  double wobble = 0.06,
  double short = 0.03,
  double turn = 0,
}) => [
  for (var i = 0; i <= 60; i++)
    if (i / 60 * (1 - short) * 2 * math.pi case final angle)
      const Offset(200, 200) +
          Offset.fromDirection(
            turn,
            math.cos(angle) * width / 2 * (1 + wobble * math.sin(3 * angle)),
          ) +
          Offset.fromDirection(
            turn + math.pi / 2,
            math.sin(angle) * height / 2 * (1 + wobble * math.cos(2 * angle)),
          ),
];

Rect _boundsOf(List<Offset> points) =>
    points.map((p) => p & Size.zero).reduce((a, b) => a.expandToInclude(b));

void main() {
  test('a shaky line becomes straight', () {
    final line = recognizeShape(
      _drawn(const [Offset(20, 30), Offset(180, 120)]),
    )!;

    expect(line.isLine, isTrue);
    expect(line.outline, hasLength(2));
    expect(line.outline.last, const Offset(180, 120));
  });

  test('a nearly level line becomes level, and an upright one upright', () {
    final level = recognizeShape(
      _drawn(const [Offset(20, 30), Offset(220, 37)], shake: 0),
    )!;
    expect(level.outline, const [Offset(20, 30), Offset(220, 30)]);
    final upright = recognizeShape(
      _drawn(const [Offset(20, 230), Offset(25, 30)], shake: 0),
    )!;
    expect(upright.outline, const [Offset(20, 230), Offset(20, 30)]);
  });

  test('a rough circle becomes a perfect one, about as big', () {
    final shape = recognizeShape(_loop(100, 90))!;

    final radii = [
      for (final point in shape.outline) (point - shape.center!).distance,
    ];
    expect(radii.reduce(math.max), closeTo(radii.reduce(math.min), 1e-6));
    expect(radii.first, closeTo(47, 4));
    expect(shape.center, offsetNear(const Offset(200, 200), tolerance: 4));
    expect(shape.outline.first, offsetNear(shape.outline.last));
  });

  test('a small circle works too', () {
    final shape = recognizeShape(_loop(14, 13))!;
    expect(shape.isLine, isFalse);
    expect(shape.outline.length, greaterThan(20));
  });

  test('a rough oval becomes a level ellipse', () {
    final bounds = _boundsOf(
      recognizeShape(_loop(160, 80, turn: 0.1))!.outline,
    );

    expect(bounds.width, closeTo(160, 12));
    expect(bounds.height, closeTo(80, 12));
  });

  test('a rough box becomes a level rectangle, wherever it was begun', () {
    const corners = [
      Offset(102, 98),
      Offset(298, 105),
      Offset(301, 203),
      Offset(99, 197),
    ];
    for (final start in const [0, 2]) {
      final shape = recognizeShape(
        _drawn([
          for (var i = 0; i < 4; i++) corners[(start + i) % 4],
          corners[start],
        ]),
      )!;
      expect(shape.outline, hasLength(5));
      expect(
        _boundsOf(shape.outline),
        rectNear(const Rect.fromLTRB(100, 101, 300, 200), tolerance: 4),
      );
      for (var i = 1; i < 5; i++) {
        final side = shape.outline[i] - shape.outline[i - 1];
        expect(math.min(side.dx.abs(), side.dy.abs()), closeTo(0, 1e-9));
      }
    }
    // Begun in the middle of a side.
    expect(
      recognizeShape(
        _drawn(const [
          Offset(200, 100),
          Offset(300, 100),
          Offset(300, 200),
          Offset(100, 200),
          Offset(100, 100),
          Offset(195, 101),
        ]),
      )!.outline,
      hasLength(5),
    );
  });

  test('a nearly square box becomes a square', () {
    final bounds = _boundsOf(
      recognizeShape(
        _drawn(const [
          Offset(100, 100),
          Offset(200, 102),
          Offset(199, 195),
          Offset(101, 194),
          Offset(100, 100),
        ]),
      )!.outline,
    );
    expect(bounds.width, closeTo(bounds.height, 1e-9));
  });

  test('a rough triangle gets straight sides and a level base', () {
    final shape = recognizeShape(
      _drawn(const [
        Offset(200, 80),
        Offset(290, 220),
        Offset(110, 226),
        Offset(201, 82),
      ]),
    )!;

    expect(shape.outline, hasLength(4));
    final ys = [for (final p in shape.outline.take(3)) p.dy]..sort();
    expect(ys[1], closeTo(ys[2], 1e-9));
  });

  test('leaves handwriting, dots and open curves alone', () {
    // An "S", a wave, a spiral, a half circle and a dot.
    expect(
      recognizeShape([
        for (var i = 0; i <= 40; i++)
          Offset(100 + 20 * math.sin(i / 40 * 2 * math.pi), 100 + i * 2),
      ]),
      isNull,
    );
    expect(
      recognizeShape([
        for (var i = 0; i <= 100; i++)
          Offset(100 + i * 2, 100 + 15 * math.sin(i / 5)),
      ]),
      isNull,
    );
    expect(
      recognizeShape([
        for (var i = 0; i <= 100; i++)
          const Offset(100, 100) + Offset.fromDirection(i / 8, i / 2),
      ]),
      isNull,
    );
    expect(recognizeShape(_loop(100, 100, short: 0.5)), isNull);
    expect(recognizeShape(_loop(3, 3)), isNull);
    // A figure of eight.
    expect(
      recognizeShape([
        for (var i = 0; i <= 80; i++)
          Offset(
            100 + 40 * math.sin(i / 80 * 4 * math.pi),
            100 + 60 * math.sin(i / 80 * 2 * math.pi),
          ),
      ]),
      isNull,
    );
  });

  test('can look for lines only', () {
    expect(recognizeShape(_loop(100, 100), onlyLines: true), isNull);
  });

  test('dragging on moves the end of a line', () {
    final line = recognizeShape(
      _drawn(const [Offset(20, 30), Offset(180, 120)]),
    )!.draggedTo(const Offset(100, 200), from: const Offset(180, 120));
    expect(line.outline.last, const Offset(100, 200));
  });

  group('dragging on stretches a circle like its handles', () {
    // A circle 100 across around (200, 200), from 150 to 250 each way.
    final circle = recognizeShape(_loop(100, 100, wobble: 0))!;
    final box = _boundsOf(circle.outline);

    test('sideways: only wider, from the side the pen is on', () {
      final wider = _boundsOf(
        circle
            .draggedTo(
              box.centerRight + const Offset(50, 4),
              from: box.centerRight,
            )
            .outline,
      );
      expect(wider.left, closeTo(box.left, 1e-6));
      expect(wider.width, closeTo(box.width + 50, 1e-6));
      expect(wider.height, closeTo(box.height, 1e-6));

      // Back toward the middle, it gets narrower.
      final narrower = _boundsOf(
        circle
            .draggedTo(
              box.centerRight - const Offset(30, 0),
              from: box.centerRight,
            )
            .outline,
      );
      expect(narrower.width, closeTo(box.width - 30, 1e-6));
    });

    test('up or down: only taller, from the top when held at the top', () {
      final taller = _boundsOf(
        circle
            .draggedTo(
              box.topCenter + const Offset(5, -40),
              from: box.topCenter,
            )
            .outline,
      );
      expect(taller.bottom, closeTo(box.bottom, 1e-6));
      expect(taller.height, closeTo(box.height + 40, 1e-6));
      expect(taller.width, closeTo(box.width, 1e-6));
    });

    test('slanted: evenly, from the opposite corner', () {
      // Held at the top, moving up and to the right: the top right corner
      // follows, the bottom left stays.
      final bigger = _boundsOf(
        circle
            .draggedTo(
              box.topCenter + const Offset(40, -40),
              from: box.topCenter,
            )
            .outline,
      );
      expect(bigger.bottomLeft.dx, closeTo(box.left, 1e-6));
      expect(bigger.bottomLeft.dy, closeTo(box.bottom, 1e-6));
      expect(bigger.width, closeTo(bigger.height, 1e-6));
      expect(bigger.width, closeTo(box.width + 40, 1e-6));
    });
  });
}
