import 'dart:math' as math;
import 'dart:ui' show Offset, PointerDeviceKind;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/editor/ink/ink_pointer.dart';
import 'package:lockin_z/ui/editor/ink/ruler_edge.dart';

InkPointer _at(
  Offset at, {
  PointerDeviceKind kind = PointerDeviceKind.stylus,
  double pixel = 1,
}) => InkPointer(
  pointer: 1,
  kind: kind,
  x: at.dx,
  y: at.dy,
  timeStamp: Duration.zero,
  pixel: pixel,
);

/// Level at 300, from 280 to 320.
const _level = RulerOnPage(
  center: Offset(200, 300),
  angle: 0,
  halfThickness: 20,
);

/// Where a line 2 thick through [points] is drawn beside [ruler].
List<Offset> _drawn(
  List<Offset> points, {
  RulerOnPage ruler = _level,
  bool holds = true,
}) {
  final edge = RulerEdge(_at(points.first), ruler, width: 2, holds: holds);
  return [
    for (final point in points)
      if (edge.follow(_at(point)) case final to) Offset(to.x, to.y),
  ];
}

void main() {
  test('a line stops at the edge and goes on along it, however far the hand '
      'goes, from both sides', () {
    final above = _drawn([
      const Offset(100, 200),
      const Offset(110, 270),
      const Offset(120, 290),
      const Offset(140, 330),
      const Offset(180, 500),
    ]);
    expect(above, const [
      Offset(100, 200),
      Offset(110, 270),
      Offset(120, 279),
      Offset(140, 279),
      Offset(180, 279),
    ]);
    final below = _drawn([
      const Offset(100, 400),
      const Offset(120, 310),
      const Offset(140, 100),
    ]);
    expect(below, const [Offset(100, 400), Offset(120, 321), Offset(140, 321)]);
  });

  test('a line that starts near it, or on it, runs along the nearest edge', () {
    for (final (start, edge) in const [
      (Offset(100, 262), 279.0),
      (Offset(100, 290), 279.0),
      (Offset(100, 310), 321.0),
      (Offset(100, 335), 321.0),
    ]) {
      final line = _drawn([
        start,
        for (var i = 1; i <= 40; i++) start + Offset(i * 5, i.isOdd ? 6 : -6),
      ]);
      expect(line.map((at) => at.dy), everyElement(edge), reason: '$start');
      expect(line.last.dx, 300);
    }
    // Further away it's drawn as it is.
    const far = [Offset(100, 240), Offset(150, 246), Offset(200, 238)];
    expect(_drawn(far), far);
  });

  test('a finger starts along it from further away than a pen', () {
    const start = Offset(100, 250);
    for (final (kind, y) in const [
      (PointerDeviceKind.stylus, 250.0),
      (PointerDeviceKind.touch, 279.0),
    ]) {
      final pointer = _at(start, kind: kind);
      final edge = RulerEdge(pointer, _level, width: 2, holds: true);
      expect(edge.follow(pointer).y, y);
      expect(edge.touched, y == 279);
    }
    // As far on the screen, however big the page is shown.
    final zoomed = _at(
      const Offset(100, 274),
      kind: PointerDeviceKind.touch,
      pixel: 0.1,
    );
    final edge = RulerEdge(zoomed, _level, width: 2, holds: true);
    expect(edge.follow(zoomed).y, 274);
  });

  test('the further a line follows it, the further the hand can stray, and it '
      'leaves without a jump', () {
    // One that only touches it leaves soon.
    final touched = _drawn([
      const Offset(100, 200),
      const Offset(100, 285),
      const Offset(101, 270),
      const Offset(102, 262),
      const Offset(103, 250),
      const Offset(104, 230),
    ]);
    expect(touched.map((at) => at.dy).take(3), [200, 279, 279]);
    // It leaves at 12 from the edge, twice as fast, until it's with the hand.
    expect(touched[3].dy, inExclusiveRange(262, 279));
    expect(touched[4].dy, 250);
    expect(touched[5].dy, 230);

    // One that followed it for long stays on it.
    final line = [
      const Offset(100, 275),
      for (var x = 100; x <= 300; x += 5) Offset(x.toDouble(), 279),
      const Offset(300, 240),
    ];
    expect(_drawn(line).last, const Offset(300, 279));
    // Going away further takes it along, step by step.
    var before = 279.0;
    final away = _drawn([
      ...line,
      for (var y = 239; y >= 150; y--) Offset(300, y.toDouble()),
    ]).skip(line.length);
    for (final at in away) {
      expect(at.dy, lessThanOrEqualTo(before));
      expect(before - at.dy, lessThanOrEqualTo(2.001));
      before = at.dy;
    }
    expect(away.last, const Offset(300, 150));
  });

  test('it works the same at every angle', () {
    for (var degrees = 0; degrees < 180; degrees++) {
      final angle = degrees * math.pi / 180;
      final along = Offset.fromDirection(angle);
      final out = Offset.fromDirection(angle + math.pi / 2);
      final ruler = RulerOnPage(
        center: const Offset(300, 400),
        angle: angle,
        halfThickness: 20,
      );
      Offset spot(double x, double y) =>
          const Offset(300, 400) + along * x + out * y;
      final line = _drawn([
        spot(-90, -80),
        spot(-60, -30),
        spot(0, 5),
        spot(60, 90),
      ], ruler: ruler);
      for (final (at, wanted) in [
        (line[1], spot(-60, -30)),
        (line[2], spot(0, -21)),
        (line[3], spot(60, -21)),
      ]) {
        expect((at - wanted).distance, lessThan(1e-9), reason: '$degrees°');
      }
      final edge = RulerEdge(_at(spot(0, -50)), ruler, width: 2, holds: false);
      expect(edge.isPast(line[3]), isFalse);
      expect(edge.isPast(spot(0, -20)), isTrue);
      expect(edge.isPast(spot(0, 200)), isTrue);
    }
  });

  test("what doesn't hold on to it is only kept from going past", () {
    expect(
      _drawn(const [
        Offset(100, 270),
        Offset(120, 300),
        Offset(140, 276),
        Offset(160, 300),
      ], holds: false),
      const [
        Offset(100, 270),
        Offset(120, 279),
        Offset(140, 276),
        Offset(160, 279),
      ],
    );
  });

  test('it goes on on the same side on the next page', () {
    final start = _at(const Offset(100, 200));
    final edge = RulerEdge(start, _level, width: 2, holds: true)
      ..follow(start)
      ..follow(_at(const Offset(100, 500)));
    // There the same ruler lies higher up.
    final next = edge.on(
      const RulerOnPage(center: Offset(200, 40), angle: 0, halfThickness: 20),
    )!;
    expect(next.touched, isTrue);
    expect(next.follow(_at(const Offset(100, 240))).y, 19);
  });

  group('how long a line along it is', () {
    /// How long it is after each of [points].
    List<double?> lengths(List<Offset> points, {RulerOnPage ruler = _level}) {
      final edge = RulerEdge(_at(points.first), ruler, width: 2, holds: true);
      return [
        for (final point in points)
          if (edge.follow(_at(point)).x.isFinite) edge.length,
      ];
    }

    test('grows as it goes on, either way, and never shrinks', () {
      expect(
        lengths(const [
          Offset(100, 279),
          Offset(130, 285),
          Offset(150, 270),
          Offset(120, 280),
          Offset(80, 280),
        ]),
        [0, 30, 50, 50, 70],
      );
    });

    test(
      'counts only from where it came to the edge, and not once it left',
      () {
        expect(
          lengths(const [
            Offset(100, 200),
            Offset(110, 290),
            Offset(150, 290),
            Offset(160, 100),
            Offset(170, 290),
            Offset(175, 290),
          ]),
          [null, 0, 40, null, 0, 5],
        );
      },
    );

    test('is the same at every angle', () {
      for (final degrees in [30, 90, 137]) {
        final angle = degrees * math.pi / 180;
        final ruler = RulerOnPage(
          center: const Offset(200, 300),
          angle: angle,
          halfThickness: 20,
        );
        final along = Offset.fromDirection(angle);
        final start = ruler.center + ruler.across * 25;
        expect(
          lengths([start, start + along * 64], ruler: ruler).last,
          closeTo(64, 1e-9),
        );
      }
    });

    test('goes on on the next page, shown at another size', () {
      final edge = RulerEdge(
        _at(const Offset(200, 321)),
        _level,
        width: 2,
        holds: true,
      );
      expect(edge.follow(_at(const Offset(200, 321))).y, 321);
      edge.follow(_at(const Offset(240, 321)));
      expect(edge.length, 40);
      // Twice as many points to a pixel.
      final next = edge.on(
        const RulerOnPage(center: Offset(400, 50), angle: 0, halfThickness: 40),
      )!;
      expect(next.length, 80);
      next.follow(_at(const Offset(500, 91)));
      expect(next.length, 100);
    });

    test('is that of a straight line only if all of it is on the edge', () {
      final edge = RulerEdge(
        _at(const Offset(100, 279)),
        _level,
        width: 2,
        holds: true,
      );
      const on = Offset(100, 279);
      expect(edge.lengthBetween(on, const Offset(160, 279)), 60);
      expect(edge.lengthBetween(on, const Offset(160, 270)), isNull);
      expect(edge.lengthBetween(const Offset(100, 270), on), isNull);
    });
  });
}
