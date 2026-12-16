import 'dart:math' as math;
import 'dart:ui';

import '../../../domain/models/stroke.dart';
import 'stroke_outline.dart';

/// The area the eraser covers in one pointer move: every point within
/// [radius] of the line from [from] to [to], in page coordinates.
class EraserSweep {
  const EraserSweep(this.from, this.to, this.radius);

  final Offset from;
  final Offset to;
  final double radius;

  Rect get bounds => Rect.fromPoints(from, to).inflate(radius);

  double _distanceTo(Offset point) =>
      math.sqrt(_pointToSegmentSquared(point, from, to));
}

/// Whether [sweep] touches any of [stroke]'s ink.
bool touchesStroke(Stroke stroke, EraserSweep sweep) {
  final points = stroke.points;
  if (points.isEmpty) return false;
  if (points.length == 1) {
    return sweep._distanceTo(_offset(points.first)) <=
        sweep.radius + _halfWidth(stroke, points.first);
  }
  for (var i = 1; i < points.length; i++) {
    final a = points[i - 1];
    final b = points[i];
    final reach =
        sweep.radius + math.max(_halfWidth(stroke, a), _halfWidth(stroke, b));
    if (_segmentDistance(_offset(a), _offset(b), sweep.from, sweep.to) <=
        reach) {
      return true;
    }
  }
  return false;
}

/// Cuts away the parts of [stroke] that [sweep] touches.
///
/// Returns null if the sweep misses the stroke. Otherwise returns the point
/// runs left on either side of each cut, which may be none. Each cut ends
/// where the eraser's edge meets the ink, so after round caps are drawn the
/// gap is as wide as the eraser. Runs of a single point would show as specks,
/// so they're dropped.
List<List<StrokePoint>>? eraseFromStroke(Stroke stroke, EraserSweep sweep) {
  final points = stroke.points;
  if (points.isEmpty) return null;
  // Cuts land within this distance of the eraser's edge.
  final step = (sweep.radius / 4).clamp(0.25, 1.0);
  final runs = <List<StrokePoint>>[];
  var run = <StrokePoint>[];
  var cut = false;

  void visit(StrokePoint point) {
    final erased =
        sweep._distanceTo(_offset(point)) <=
        sweep.radius + _halfWidth(stroke, point);
    if (!erased) {
      run.add(point);
      return;
    }
    cut = true;
    if (run.length > 1) runs.add(run);
    run = [];
  }

  visit(points.first);
  for (var i = 1; i < points.length; i++) {
    final a = points[i - 1];
    final b = points[i];
    final reach =
        sweep.radius + math.max(_halfWidth(stroke, a), _halfWidth(stroke, b));
    // Only segments near the eraser get extra points, so the rest of the
    // stroke keeps its original points.
    if (_segmentDistance(_offset(a), _offset(b), sweep.from, sweep.to) <=
        reach) {
      final steps = ((_offset(b) - _offset(a)).distance / step).ceil();
      for (var k = 1; k < steps; k++) {
        visit(_lerp(a, b, k / steps));
      }
    }
    visit(b);
  }
  if (!cut) return null;
  if (run.length > 1) runs.add(run);
  return runs;
}

double _halfWidth(Stroke stroke, StrokePoint point) =>
    strokeHalfWidth(stroke.tool, stroke.width, point.pressure);

Offset _offset(StrokePoint point) => Offset(point.x, point.y);

StrokePoint _lerp(StrokePoint a, StrokePoint b, double t) => StrokePoint(
  x: a.x + (b.x - a.x) * t,
  y: a.y + (b.y - a.y) * t,
  pressure: a.pressure + (b.pressure - a.pressure) * t,
  tilt: a.tilt + (b.tilt - a.tilt) * t,
  orientation: a.orientation + (b.orientation - a.orientation) * t,
  time: (a.time + (b.time - a.time) * t).round(),
);

/// Squared distance from [p] to the segment from [a] to [b].
double _pointToSegmentSquared(Offset p, Offset a, Offset b) {
  final ab = b - a;
  final lengthSquared = ab.distanceSquared;
  if (lengthSquared == 0) return (p - a).distanceSquared;
  final t = (((p.dx - a.dx) * ab.dx + (p.dy - a.dy) * ab.dy) / lengthSquared)
      .clamp(0.0, 1.0);
  return (p - (a + ab * t)).distanceSquared;
}

/// Shortest distance between the segments [a1]–[a2] and [b1]–[b2].
double _segmentDistance(Offset a1, Offset a2, Offset b1, Offset b2) {
  if (_segmentsCross(a1, a2, b1, b2)) return 0;
  return math.sqrt(
    math.min(
      math.min(
        _pointToSegmentSquared(a1, b1, b2),
        _pointToSegmentSquared(a2, b1, b2),
      ),
      math.min(
        _pointToSegmentSquared(b1, a1, a2),
        _pointToSegmentSquared(b2, a1, a2),
      ),
    ),
  );
}

/// Whether the segments properly cross. Segments that only touch end to
/// end are caught by the distance checks instead.
bool _segmentsCross(Offset a1, Offset a2, Offset b1, Offset b2) {
  final d1 = _cross(b1, b2, a1);
  final d2 = _cross(b1, b2, a2);
  final d3 = _cross(a1, a2, b1);
  final d4 = _cross(a1, a2, b2);
  return ((d1 > 0 && d2 < 0) || (d1 < 0 && d2 > 0)) &&
      ((d3 > 0 && d4 < 0) || (d3 < 0 && d4 > 0));
}

/// Which side of the line from [o] to [a] the point [b] is on.
double _cross(Offset o, Offset a, Offset b) =>
    (a.dx - o.dx) * (b.dy - o.dy) - (a.dy - o.dy) * (b.dx - o.dx);
