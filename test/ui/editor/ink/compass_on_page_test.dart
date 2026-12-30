import 'dart:math' as math;
import 'dart:ui' show Offset, PointerDeviceKind;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/editor/ink/compass_on_page.dart';
import 'package:lockin_z/ui/editor/ink/guide.dart';
import 'package:lockin_z/ui/editor/ink/ink_pointer.dart';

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

const _needle = Offset(300, 300);

/// 80 round.
final _compass = CompassOnPage(
  place: const ToolPlace(middle: _needle, pixel: 1),
  radius: 80,
);

Offset _way(num degrees, [double far = 80]) =>
    Offset.fromDirection(degrees * math.pi / 180, far);

/// How far round the line through [hand] goes, in degrees, and all that it
/// passes.
(double, List<Offset>) _drawn(CompassOnPage compass, List<Offset> hand) {
  final guide = compass.guide(_at(hand.first), width: 2, kind: LineKind.free)!;
  final line = <Offset>[];
  for (final at in hand) {
    final to = guide.follow(_at(at));
    line.addAll([
      for (final bend in guide.bends) Offset(bend.x, bend.y),
      Offset(to.x, to.y),
    ]);
  }
  return ((guide.drawn! as MeasuredTurn).degrees, line);
}

void main() {
  test('a line that starts near its circle stays right on it, wherever the '
      'hand goes', () {
    final (degrees, line) = _drawn(_compass, [
      for (var i = 0; i <= 200; i += 5)
        _needle + _way(i, 80 + 25 * math.sin(i / 9)),
    ]);
    expect(degrees, closeTo(200, 1e-6));
    for (final place in line) {
      expect((place - _needle).distance, closeTo(80, 1e-9));
    }
    expect((line.last - _needle).direction, closeTo(_way(200).direction, 1e-9));
  });

  test('a fast line is as round as a slow one', () {
    final (degrees, line) = _drawn(_compass, [
      for (var i = 0; i <= 300; i += 75) _needle + _way(i),
    ]);
    expect(degrees, closeTo(300, 1e-6));
    for (var i = 1; i < line.length; i++) {
      final middle = (line[i - 1] + line[i]) / 2;
      expect((middle - _needle).distance, greaterThan(80 - 0.051));
    }
  });

  test('a line all round it closes right where it started', () {
    for (final way in [1, -1]) {
      List<Offset> round(int degrees) => [
        for (var i = 0; i <= degrees; i += 2) _needle + _way(way * i, 84),
      ];
      final (almost, _) = _drawn(_compass, round(350));
      expect(almost, closeTo(350, 1e-6));
      // Near enough to where it started, and past that.
      for (final degrees in [358, 360, 420]) {
        final (all, line) = _drawn(_compass, round(degrees));
        expect(all, 360);
        expect((line.last - line.first).distance, closeTo(0, 1e-6));
      }
    }
  });

  test('going back takes nothing away, and going on the other way adds', () {
    final (back, _) = _drawn(_compass, [
      for (var i = 0; i <= 90; i += 10) _needle + _way(i),
      for (var i = 90; i >= 40; i -= 10) _needle + _way(i),
    ]);
    expect(back, closeTo(90, 1e-6));
    final (both, _) = _drawn(_compass, [
      for (var i = 0; i <= 90; i += 10) _needle + _way(i),
      for (var i = 90; i >= -30; i -= 10) _needle + _way(i),
    ]);
    expect(both, closeTo(120, 1e-6));
  });

  test('only free lines near its circle are held', () {
    Guide? guide(
      double far, {
      LineKind kind = LineKind.free,
      PointerDeviceKind by = PointerDeviceKind.stylus,
      double pixel = 1,
    }) => _compass.guide(
      _at(_needle + _way(200, far), kind: by, pixel: pixel),
      width: 2,
      kind: kind,
    );
    expect(guide(80), isNotNull);
    expect(guide(62), isNotNull);
    expect(guide(98), isNotNull);
    expect(guide(0), isNull);
    expect(guide(58), isNull);
    expect(guide(102), isNull);
    // A finger is less exact.
    expect(guide(58, by: PointerDeviceKind.touch), isNotNull);
    expect(guide(110, by: PointerDeviceKind.touch), isNotNull);
    expect(guide(116, by: PointerDeviceKind.touch), isNull);
    // The shapes are drawn as they are.
    expect(guide(80, kind: LineKind.straight), isNull);
    expect(guide(80, kind: LineKind.box), isNull);
    expect(guide(80)!.blocks(_needle, _needle + _way(3, 200)), isFalse);
    // A line on it isn't steadied, which would make it smaller.
    expect(guide(80)!.isStraight, isFalse);
    expect(guide(80)!.touched, isTrue);
  });

  test('the hand can be right on the needle', () {
    final (degrees, line) = _drawn(_compass, [
      _needle + _way(0),
      _needle,
      _needle + _way(10),
    ]);
    expect(degrees, closeTo(10, 1e-6));
    expect(line.every((place) => place.dx.isFinite), isTrue);
  });

  test('the same circle goes on on the next page, shown at another size', () {
    final guide = _compass.guide(
      _at(_needle + _way(0)),
      width: 2,
      kind: LineKind.free,
    )!;
    for (var i = 0; i <= 90; i += 10) {
      guide.follow(_at(_needle + _way(i)));
    }
    const needle = Offset(500, -40);
    final next = guide.on(
      CompassOnPage(
        place: const ToolPlace(middle: needle, pixel: 2),
        radius: 80,
      ),
    )!;
    late InkPointer to;
    for (var i = 100; i <= 180; i += 10) {
      to = next.follow(_at(needle + _way(i, 150), pixel: 2));
    }
    expect((Offset(to.x, to.y) - needle).distance, closeTo(160, 1e-9));
    expect((next.drawn! as MeasuredTurn).degrees, closeTo(180, 1e-6));
  });
}
