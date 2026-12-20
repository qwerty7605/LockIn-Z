import 'dart:math' as math;
import 'dart:ui';

/// The outline of a strip of tape [width] wide along [points], with its
/// ends rounded by [round]: 0 cut square, 1 a half circle, like a stadium.
/// The rounding stays within the strip's length, so the tape is as long as
/// it was drawn. Empty if the points don't go anywhere.
List<Offset> tapeOutline(List<Offset> points, double width, double round) {
  final line = <Offset>[];
  for (final point in points) {
    if (line.isEmpty || (point - line.last).distance > 1e-6) line.add(point);
  }
  if (line.length < 2) return const [];
  var length = 0.0;
  for (var i = 1; i < line.length; i++) {
    length += (line[i] - line[i - 1]).distance;
  }
  final half = width / 2;
  final radius = math.min(round.clamp(0.0, 1.0) * half, length / 2);

  // The line between where the rounding starts and ends.
  final middle = _between(line, radius, length - radius);
  final first = line.first;
  final last = line.last;
  Offset unit(Offset offset) => offset / offset.distance;
  final startWay = radius > 0 && (middle.first - first).distance > 1e-6
      ? unit(middle.first - first)
      : unit(line[1] - line[0]);
  final endWay = radius > 0 && (last - middle.last).distance > 1e-6
      ? unit(last - middle.last)
      : unit(line.last - line[line.length - 2]);
  Offset normalOf(Offset way) => Offset(-way.dy, way.dx);

  // Each point's sideways direction, scaled so the strip keeps its width
  // around bends, but not more than twice.
  final normals = <Offset>[];
  for (var i = 0; i < middle.length; i++) {
    final before = i == 0
        ? startWay
        : unit(
            middle[i] - middle[i - 1] == Offset.zero
                ? startWay
                : middle[i] - middle[i - 1],
          );
    final after = i == middle.length - 1
        ? endWay
        : unit(
            middle[i + 1] - middle[i] == Offset.zero
                ? endWay
                : middle[i + 1] - middle[i],
          );
    final sum = normalOf(before) + normalOf(after);
    if (sum.distance < 1e-6) {
      normals.add(normalOf(before));
      continue;
    }
    final normal = unit(sum);
    final cosine =
        normal.dx * normalOf(before).dx + normal.dy * normalOf(before).dy;
    normals.add(normal / math.max(0.5, cosine));
  }

  // Each corner turns a quarter of the way round, the same way, since the
  // outline goes along one side, round the end, back along the other side
  // and round the start.
  const steps = 8;
  List<Offset> corner(Offset center, double from) => [
    for (var i = 0; i <= steps; i++)
      center + Offset.fromDirection(from - math.pi / 2 * i / steps, radius),
  ];
  final startNormal = normalOf(startWay);
  final endNormal = normalOf(endWay);
  final inner = half - radius;
  return [
    for (var i = 0; i < middle.length; i++) middle[i] + normals[i] * half,
    ...corner(last - endWay * radius + endNormal * inner, endNormal.direction),
    ...corner(last - endWay * radius - endNormal * inner, endWay.direction),
    for (var i = middle.length - 1; i >= 0; i--) middle[i] - normals[i] * half,
    ...corner(
      first + startWay * radius - startNormal * inner,
      (-startNormal).direction,
    ),
    ...corner(
      first + startWay * radius + startNormal * inner,
      (-startWay).direction,
    ),
  ];
}

/// The part of [line] from [start] to [end] along it, with points where it
/// starts and ends.
List<Offset> _between(List<Offset> line, double start, double end) {
  if (end <= start) {
    final at = _at(line, start);
    return [at, at];
  }
  final part = <Offset>[_at(line, start)];
  var walked = 0.0;
  for (var i = 1; i < line.length; i++) {
    walked += (line[i] - line[i - 1]).distance;
    if (walked > start && walked < end) part.add(line[i]);
  }
  part.add(_at(line, end));
  return part;
}

/// The point [distance] along [line].
Offset _at(List<Offset> line, double distance) {
  var walked = 0.0;
  for (var i = 1; i < line.length; i++) {
    final step = (line[i] - line[i - 1]).distance;
    if (walked + step >= distance) {
      final t = step == 0 ? 0.0 : (distance - walked) / step;
      return Offset.lerp(line[i - 1], line[i], t)!;
    }
    walked += step;
  }
  return line.last;
}
