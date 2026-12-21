import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/ui/editor/ink/steady_ink.dart';

/// A line drawn left to right at [y], a point every 4 ms, shaking up and
/// down by [shake] with each point.
List<StrokePoint> _shakyLine({
  double y = 50,
  double shake = 1,
  int count = 80,
}) => [
  for (var i = 0; i < count; i++)
    StrokePoint(
      x: 10 + 2.0 * i,
      y: y + (i == 0 || i == count - 1 ? 0 : (i.isEven ? shake : -shake)),
      pressure: 0.2 + i / count / 2,
      time: 4 * i,
    ),
];

/// A circle of radius 20 around (100, 100), drawn in 250 ms, a point
/// every 4 ms: about as quick as a loop in handwriting.
List<StrokePoint> _circle() => [
  for (var i = 0; i <= 125; i++)
    StrokePoint(
      x: 100 + 20 * math.cos(i / 125 * 4 * math.pi),
      y: 100 + 20 * math.sin(i / 125 * 4 * math.pi),
      time: 4 * i,
    ),
];

double _mostShake(List<StrokePoint> points, double y) => points
    .sublist(points.length ~/ 4, points.length * 3 ~/ 4)
    .map((point) => (point.y - y).abs())
    .reduce(math.max);

void main() {
  test('smooths the shakes out of a line', () {
    final steadied = SteadyInk(0.5).steady(_shakyLine());

    expect(_mostShake(_shakyLine(), 50), 1);
    expect(_mostShake(steadied, 50), lessThan(0.2));
  });

  test('stronger steadies more', () {
    final light = _mostShake(SteadyInk(0.1).steady(_shakyLine()), 50);
    final strong = _mostShake(SteadyInk(1).steady(_shakyLine()), 50);

    expect(strong, lessThan(light));
    expect(SteadyInk.spreadFor(1), greaterThan(SteadyInk.spreadFor(0.1)));
  });

  test('starts and ends where the pen did, keeping what else was drawn', () {
    final drawn = _shakyLine();
    final steadied = SteadyInk(1).steady(drawn);

    expect(steadied, hasLength(drawn.length));
    expect(
      (steadied.first.x, steadied.first.y),
      (drawn.first.x, drawn.first.y),
    );
    expect((steadied.last.x, steadied.last.y), (drawn.last.x, drawn.last.y));
    for (var i = 0; i < drawn.length; i++) {
      expect(steadied[i].pressure, drawn[i].pressure);
      expect(steadied[i].time, drawn[i].time);
    }
  });

  test('keeps loops round, without trailing behind the pen', () {
    final drawn = _circle();
    final steadied = SteadyInk(1).steady(drawn);

    double angle(StrokePoint point) => math.atan2(point.y - 100, point.x - 100);
    for (var i = 0; i < drawn.length; i++) {
      final point = steadied[i];
      final radius = math.sqrt(
        math.pow(point.x - 100, 2) + math.pow(point.y - 100, 2),
      );
      expect(radius, greaterThan(14));
      // Each point is where the pen was at that moment, around the loop,
      // not somewhere it had been a moment before.
      var behind = angle(drawn[i]) - angle(point);
      behind = math.atan2(math.sin(behind), math.cos(behind));
      expect(behind.abs(), lessThan(math.pi / 90));
    }
  });

  test('works out the same as points come one by one as all at once', () {
    final drawn = _shakyLine();
    final steady = SteadyInk(0.7);
    final growing = <StrokePoint>[];
    late List<StrokePoint> steadied;
    for (final point in drawn) {
      growing.add(point);
      steadied = [...steady.steady(growing)];
    }

    final atOnce = SteadyInk(0.7).steady(drawn);
    for (var i = 0; i < drawn.length; i++) {
      expect(steadied[i].x, closeTo(atOnce[i].x, 1e-9));
      expect(steadied[i].y, closeTo(atOnce[i].y, 1e-9));
    }
  });

  test('copes with points taken off the end', () {
    final drawn = _shakyLine();
    final steady = SteadyInk(0.7)..steady(drawn);
    final shorter = drawn.sublist(0, 50);

    final steadied = [...steady.steady(shorter)];
    final atOnce = SteadyInk(0.7).steady(shorter);
    expect(steadied, hasLength(50));
    for (var i = 0; i < 50; i++) {
      expect(steadied[i].y, closeTo(atOnce[i].y, 1e-9));
    }
    expect(steadied.last.y, shorter.last.y);
  });
}
