import 'dart:math' as math;
import 'dart:ui' show Offset, PointerDeviceKind;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/editor/ink/guide.dart';
import 'package:lockin_z/ui/editor/ink/ink_pointer.dart';
import 'package:lockin_z/ui/editor/ink/protractor_on_page.dart';
import 'package:lockin_z/ui/editor/ink/rail.dart';
import 'package:lockin_z/ui/editor/ink/ruler_edge.dart';
import 'package:lockin_z/ui/editor/ink/solid_guide.dart';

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

Offset _way(num degrees, [double far = 1]) =>
    Offset.fromDirection(-degrees * math.pi / 180, far);

const _corner = Offset(300, 400);

/// Level, 100 round, with its strip down to 440.
ProtractorOnPage _protractor({
  int arm = 90,
  double angle = 0,
  double pixel = 1,
  Offset corner = _corner,
}) => ProtractorOnPage(
  place: ToolPlace(middle: corner, pixel: pixel, angle: angle),
  radius: 100,
  strip: 40,
  arm: arm,
);

/// Where a line 2 thick through [hand] is drawn with [tool] on the page: all
/// that it passes.
List<Offset> _drawn(
  ToolOnPage tool,
  List<Offset> hand, {
  LineKind kind = LineKind.free,
  PointerDeviceKind by = PointerDeviceKind.stylus,
  double pixel = 1,
}) {
  InkPointer pointer(Offset at) => _at(at, kind: by, pixel: pixel);
  final guide = tool.guide(pointer(hand.first), width: 2, kind: kind);
  Offset place(InkPointer pointer) => Offset(pointer.x, pointer.y);
  return [
    for (final at in hand)
      if (guide == null)
        at
      else if (guide.follow(pointer(at)) case final to) ...[
        for (final bend in guide.bends) place(bend),
        place(to),
      ],
  ];
}

/// Points this close are the same place.
Matcher _near(Offset at, [double by = 1e-6]) => isA<Offset>().having(
  (place) => (place - at).distance,
  'away from $at',
  lessThanOrEqualTo(by),
);

void main() {
  test('its outline is half a disc on a strip', () {
    final tool = _protractor();
    final outline = [
      for (var i = 0; i <= 1800; i++) _way(i / 10, 100),
      for (var y = 0.0; y <= 40; y += 0.1) ...[Offset(-100, y), Offset(100, y)],
      for (var x = -100.0; x <= 100; x += 0.1) Offset(x, 40),
    ];
    final random = math.Random(1);
    for (var i = 0; i < 400; i++) {
      final at = Offset(
        random.nextDouble() * 400 - 200,
        random.nextDouble() * 400 - 200,
      );
      final (edge, out) = tool.edgeNear(at);
      final nearest = outline
          .map((place) => (place - at).distance)
          .reduce(math.min);
      expect(out.distance, closeTo(1, 1e-9));
      expect(tool.depthAt(at).abs(), closeTo(nearest, 0.2), reason: '$at');
      expect((edge - at).distance, closeTo(nearest, 0.2), reason: '$at');
      final isOn = at.dy <= 0
          ? at.distance < 100
          : at.dx.abs() < 100 && at.dy < 40;
      expect(tool.depthAt(at) > 0, isOn, reason: '$at');
    }
  });

  group('a line that starts at its corner', () {
    test('runs along the arm from right there, however the hand shakes', () {
      for (final arm in [17, 37, 90, 121, 160]) {
        final line = _drawn(_protractor(arm: arm), [
          _corner + const Offset(5, -7),
          for (var i = 1; i <= 30; i++)
            _corner +
                _way(arm, i * 6) +
                _way(arm + 90, i.isEven ? 5 : -5) * (i / 30),
        ]);
        expect(line.first, _near(_corner));
        // Longer than the protractor, too.
        expect((line.last - _corner).distance, closeTo(180, 1));
        for (final place in line) {
          final way = place - _corner;
          expect(place, _near(_corner + _way(arm, way.distance)));
        }
      }
    });

    test('takes the line that runs the way the hand goes', () {
      for (final (arm, hand, line) in const [
        (30, 28, 30),
        (30, 2, 0),
        (30, 175, 180),
        (90, 80, 90),
        (90, 20, 0),
        (150, 155, 150),
        (150, 178, 180),
      ]) {
        final drawn = _drawn(_protractor(arm: arm), [
          _corner + const Offset(3, 3),
          _corner + const Offset(3, 3) + _way(hand, 6),
          _corner + const Offset(3, 3) + _way(hand, 80),
        ]);
        // Nothing until that's clear.
        expect(drawn[1], _near(_corner));
        final far = (drawn.last - _corner).distance;
        expect(far, closeTo(80, 5));
        expect(
          drawn.last,
          _near(_corner + _way(line, far)),
          reason: 'arm $arm, hand $hand',
        );
      }
    });

    test('waits a little longer where the lines are close together', () {
      List<Offset> drawn(int arm, int hand) => _drawn(_protractor(arm: arm), [
        for (var i = 0; i <= 20; i++) _corner + _way(hand, i * 5),
      ]);
      double waits(List<Offset> line) =>
          5.0 * line.where((at) => at == _corner).length;
      final wide = drawn(90, 88);
      final narrow = drawn(8, 8);
      expect(waits(wide), lessThanOrEqualTo(15));
      expect(waits(narrow), inInclusiveRange(40, 50));
      expect(narrow.last, _near(_corner + _way(8, 100)));
      expect(drawn(8, 0).last, _near(_corner + _way(0, 100)));
      // Right on the base line, it's the same line.
      expect(waits(drawn(0, 1)), lessThanOrEqualTo(15));
      // Between two lines it takes one of them in the end.
      expect(waits(drawn(90, 45)), lessThanOrEqualTo(80));
    });

    test('is as long as it says', () {
      final guide = _protractor(
        arm: 60,
        pixel: 0.5,
      ).guide(_at(_corner, pixel: 0.5), width: 2, kind: LineKind.free);
      String said() => switch (guide.drawn) {
        final MeasuredLength length => length.points.toStringAsFixed(2),
        _ => '',
      };
      guide.follow(_at(_corner, pixel: 0.5));
      expect(said(), '');
      guide.follow(_at(_corner + _way(60, 40), pixel: 0.5));
      expect(said(), '40.00');
      // Back a little: the ink is still there.
      guide.follow(_at(_corner + _way(60, 25), pixel: 0.5));
      expect(said(), '40.00');
      expect(guide.touched, isTrue);
    });
  });

  test('a line on its base line goes through the corner, and ends right at it '
      'when it ends near it', () {
    final through = _drawn(_protractor(), [
      for (var x = -90.0; x <= 90; x += 10) _corner + Offset(x, 6),
    ]);
    expect(through.first, _near(_corner - const Offset(90, 0)));
    expect(through.last, _near(_corner + const Offset(90, 0)));
    final ends = _drawn(_protractor(), [
      for (var x = -90.0; x <= -5; x += 5) _corner + Offset(x, 6),
    ]);
    expect(ends.last, _near(_corner));
  });

  test('a finger only has to start near a line', () {
    final line = _drawn(_protractor(), [
      _corner + const Offset(9, -60),
      _corner + const Offset(9, -90),
    ], by: PointerDeviceKind.touch);
    expect(line, [
      _near(_corner - const Offset(0, 60)),
      _near(_corner - const Offset(0, 90)),
    ]);
  });

  test('a line from beside it stops at its edge and goes on round it', () {
    // Down to its top, and on to the right over it.
    final line = _drawn(_protractor(), [
      _corner - const Offset(0, 160),
      _corner - const Offset(0, 90),
      for (var degrees = 85; degrees >= 20; degrees -= 5)
        _corner + _way(degrees, degrees.isEven ? 94 : 106),
    ]);
    expect(line[1], _near(_corner - const Offset(0, 101), 0.01));
    for (final place in line.skip(1)) {
      expect((place - _corner).distance, closeTo(101, 0.01));
    }
    expect((line.last - _corner).direction, closeTo(_way(20).direction, 0.001));
  });

  test('a line round the corner of its strip follows that', () {
    final line = _drawn(_protractor(), [
      _corner + const Offset(108, 10),
      _corner + const Offset(104, 30),
      _corner + const Offset(94, 44),
      _corner + const Offset(70, 46),
    ]);
    expect(line.first, _near(_corner + const Offset(101, 10)));
    expect(line.last, _near(_corner + const Offset(70, 41)));
    for (final place in line) {
      expect(_protractor().depthAt(place - _corner), closeTo(-1, 0.06));
    }
  });

  test('a line waits at its edge while the hand goes through it', () {
    final guide = _protractor().guide(
      _at(_corner - const Offset(0, 200)),
      width: 2,
      kind: LineKind.free,
    );
    Offset draw(Offset to) {
      final at = guide.follow(_at(_corner + to));
      return Offset(at.x, at.y);
    }

    draw(const Offset(0, -200));
    final edge = _near(_corner - const Offset(0, 101), 0.01);
    expect(draw(const Offset(0, -40)), edge);
    for (final through in const [
      Offset(0, 30),
      Offset(0, 80),
      Offset(40, 120),
      Offset(300, 200),
    ]) {
      expect(draw(through), edge);
    }
    // Back on the side where it is, it goes on from there.
    expect(
      draw(const Offset(10, -95)),
      _near(
        _corner + const Offset(10, -95) / const Offset(10, -95).distance * 101,
        0.01,
      ),
    );
    expect(
      draw(const Offset(10, -200)),
      _near(_corner + const Offset(10, -200)),
    );
  });

  test('whatever the hand does, ink never gets on it', () {
    final random = math.Random(7);
    for (var walk = 0; walk < 300; walk++) {
      final angle = random.nextDouble() * 2 * math.pi;
      final tool = _protractor(angle: angle);
      // From somewhere beside it, in steps of all sizes.
      var at = _corner + Offset.fromDirection(random.nextDouble() * 7, 150);
      final hand = [at];
      final steps = [3.0, 15.0, 60.0, 250.0][walk % 4];
      for (var i = 0; i < 40; i++) {
        at += Offset(
          (random.nextDouble() - 0.5) * 2 * steps,
          (random.nextDouble() - 0.5) * 2 * steps,
        );
        // It stays around.
        at = Offset.lerp(at, _corner, 0.05)!;
        hand.add(at);
      }
      final line = _drawn(tool, hand);
      for (var i = 1; i < line.length; i++) {
        for (var share = 0.0; share <= 1; share += 0.05) {
          final ink = Offset.lerp(line[i - 1], line[i], share)!;
          expect(
            tool.depthAt(tool.place.fromTool(ink)),
            lessThan(-0.85),
            reason: 'walk $walk, from ${line[i - 1]} to ${line[i]}',
          );
        }
      }
    }
  });

  test('is the same however it lies, and however far the page is zoomed', () {
    final hand = [
      const Offset(0, -150),
      const Offset(5, -90),
      const Offset(30, -80),
      const Offset(60, -70),
      const Offset(120, -110),
    ];
    final level = _drawn(_protractor(), [for (final at in hand) _corner + at]);
    for (final degrees in [30, 90, 200, 333]) {
      final place = ToolPlace(
        middle: _corner,
        pixel: 1,
        angle: degrees * math.pi / 180,
      );
      final turned = _drawn(_protractor(angle: place.angle), [
        for (final at in hand) place.onPage(at),
      ]);
      expect(turned, hasLength(level.length));
      for (var i = 0; i < turned.length; i++) {
        expect(place.fromTool(turned[i]), _near(level[i] - _corner, 1e-6));
      }
    }
    // On a page shown at half the size, all of it is twice as big.
    final small = _drawn(_protractor(pixel: 2), [
      _corner + const Offset(0, -300),
      _corner + const Offset(0, -150),
    ], pixel: 2);
    expect(small.last, _near(_corner - const Offset(0, 201), 0.01));
  });

  group('shapes', () {
    test('of the kind that fills a box are kept beside it', () {
      final tool = _protractor();
      final guide = tool.guide(
        _at(_corner - const Offset(0, 95)),
        width: 2,
        kind: LineKind.box,
      );
      final start = guide.follow(_at(_corner - const Offset(0, 95)));
      expect(Offset(start.x, start.y), _near(_corner - const Offset(0, 101)));
      final from = _corner - const Offset(0, 150);
      expect(guide.blocks(from, _corner - const Offset(0, 90)), isTrue);
      expect(guide.blocks(from, _corner + const Offset(0, 100)), isTrue);
      expect(guide.blocks(from, _corner - const Offset(80, 120)), isFalse);
      // Just past it.
      expect(
        guide.blocks(
          _corner - const Offset(150, 102),
          _corner + const Offset(150, -102),
        ),
        isFalse,
      );
    });

    test('that are lines run along its lines too', () {
      final guide = _protractor(arm: 45)
          .guide(_at(_corner), width: 2, kind: LineKind.straight);
      guide.follow(_at(_corner));
      final to = guide.follow(_at(_corner + _way(47, 70)));
      expect(guide, isA<RailGuide>());
      final end = Offset(to.x, to.y);
      expect((end - _corner).direction, closeTo(_way(45).direction, 1e-9));
      expect(
        guide.between(_corner, end),
        isA<MeasuredLength>().having(
          (length) => length.points,
          'points',
          closeTo(70, 0.1),
        ),
      );
    });
  });

  test('a line goes on along it on the next page', () {
    // The next page is shown at half the size, and starts 300 further down.
    final arm = _protractor(arm: 90);
    final next = _protractor(
      arm: 90,
      corner: _corner + const Offset(200, 100),
      pixel: 2,
    );
    final guide = arm.guide(_at(_corner), width: 2, kind: LineKind.free)
      ..follow(_at(_corner))
      ..follow(_at(_corner - const Offset(3, 60)));
    final after = guide.on(next)!;
    final to = after.follow(
      _at(_corner + const Offset(200, 100) - const Offset(8, 160), pixel: 2),
    );
    expect(
      Offset(to.x, to.y),
      _near(_corner + const Offset(200, 100) - const Offset(0, 160)),
    );
    // In points of the page it's on now.
    expect((after.drawn! as MeasuredLength).points, closeTo(160, 1e-6));

    final round = arm.guide(
      _at(_corner - const Offset(0, 105)),
      width: 2,
      kind: LineKind.free,
    )..follow(_at(_corner - const Offset(0, 105)));
    expect(round, isA<SolidGuide>());
    final on = round.on(next)!;
    expect(on.touched, isTrue);
    final at = on.follow(
      _at(_corner + const Offset(200, 100) + _way(80, 190), pixel: 2),
    );
    expect(
      (Offset(at.x, at.y) - _corner - const Offset(200, 100)).distance,
      closeTo(201, 0.01),
    );

    // It's another tool now.
    const ruler = RulerOnPage(center: _corner, angle: 0, halfThickness: 20);
    expect(guide.on(ruler), isNull);
    expect(round.on(ruler), isNull);
  });
}
