import 'dart:collection';
import 'dart:math' as math;

import '../../../domain/models/stroke.dart';

/// Smooths small shakes out of a line as it's drawn, the way the tools'
/// "Stability" setting asks, without the line trailing behind the pen.
///
/// Each point moves to an average of the points drawn just before and just
/// after it, weighted by how close in time they are (a Gaussian). Shakes
/// are faster than the strokes of letters, so they even out while letters
/// keep their shape. The time looked at shrinks towards both ends, so the
/// line starts and ends exactly where the pen did; the last few points
/// steady as more are drawn after them.
///
/// One per stroke: the points given to [steady] only grow, apart from
/// points taken off the end.
class SteadyInk {
  SteadyInk(double strength) : spread = spreadFor(strength);

  /// The time, in milliseconds, one standard deviation of the averaging
  /// spans at [strength], from just above 0 to 1.
  static double spreadFor(double strength) =>
      _leastSpread + (_mostSpread - _leastSpread) * strength.clamp(0.0, 1.0);
  // Handwriting's loops come about 4 to 6 times a second and a hand's
  // shakes 8 to 12 times, so even the most keeps loops mostly round.
  static const _leastSpread = 4.0;
  static const _mostSpread = 28.0;

  /// How long, in milliseconds, one standard deviation spans.
  final double spread;

  final _steadied = <StrokePoint>[];

  /// How many of the first points can't change as more are added.
  int _settled = 0;

  /// [points], with each one's place steadied; the rest of what they hold,
  /// such as pressure, stays as drawn. The list changes with the next call.
  List<StrokePoint> steady(List<StrokePoint> points) {
    final count = points.length;
    if (count == 0) {
      _steadied.clear();
      _settled = 0;
      return const [];
    }
    final reach = 3 * spread;
    final last = points.last.time;
    // Points close enough to the end to look past it, and any not worked
    // out yet, are worked out again.
    var from = math.min(math.min(_settled, count), _steadied.length);
    while (from > 0 && last - points[from - 1].time < reach) {
      from--;
    }
    _steadied.removeRange(from, _steadied.length);
    for (var i = from; i < count; i++) {
      _steadied.add(_steadyAt(points, i, reach));
    }
    _settled = from;
    while (_settled < count && last - points[_settled].time >= reach) {
      _settled++;
    }
    return UnmodifiableListView(_steadied);
  }

  static StrokePoint _steadyAt(
    List<StrokePoint> points,
    int index,
    double reach,
  ) {
    final point = points[index];
    final time = point.time;
    // As far before as after, so the average doesn't lean either way.
    final look = math
        .min(reach, math.min(time - points.first.time, points.last.time - time))
        .toDouble();
    if (look <= 0) return point;
    final twiceVariance = 2 * math.pow(look / 3, 2);
    var total = 0.0;
    var x = 0.0;
    var y = 0.0;
    void add(StrokePoint other) {
      final apart = (other.time - time).toDouble();
      final weight = math.exp(-apart * apart / twiceVariance);
      total += weight;
      x += weight * other.x;
      y += weight * other.y;
    }

    for (var i = index; i >= 0 && time - points[i].time <= look; i--) {
      add(points[i]);
    }
    for (
      var i = index + 1;
      i < points.length && points[i].time - time <= look;
      i++
    ) {
      add(points[i]);
    }
    return StrokePoint(
      x: x / total,
      y: y / total,
      pressure: point.pressure,
      tilt: point.tilt,
      orientation: point.orientation,
      time: time,
    );
  }
}
