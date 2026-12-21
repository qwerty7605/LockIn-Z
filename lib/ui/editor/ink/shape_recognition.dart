import 'dart:math' as math;
import 'dart:ui';

import 'page_image_frame.dart' show turnedAbout;

/// A neat shape made from a rough one the user drew.
class NeatShape {
  const NeatShape.line(Offset from, Offset to)
    : points = const [],
      _from = from,
      _to = to,
      center = null;

  const NeatShape._closed(this.points, Offset this.center)
    : _from = Offset.zero,
      _to = Offset.zero;

  /// The corners, or the points around a circle, ending back at the first.
  /// Empty for a line.
  final List<Offset> points;
  final Offset _from;
  final Offset _to;

  /// The middle of a closed shape; null for a line.
  final Offset? center;

  bool get isLine => center == null;

  /// What to draw.
  List<Offset> get outline => isLine ? [_from, _to] : points;

  /// The shape after the pointer that drew it went on from [from] to [to]
  /// without lifting: a line ends there. A closed shape stretches like
  /// dragging the handles around a selection: moved about level, only its
  /// width changes; about upright, only its height; slanted, both evenly,
  /// from the opposite corner. The side or corner that moves is the one the
  /// pointer is on, or, if it's near the middle, the one it moves toward.
  NeatShape draggedTo(Offset to, {required Offset from}) {
    final center = this.center;
    if (center == null) return NeatShape.line(_from, levelled(_from, to));
    final box = _boundsOf(points);
    if (box.width == 0 || box.height == 0) return this;
    final move = to - from;
    // Which way each side lies: 1 for right or down, -1 for left or up.
    double side(double at, double middle, double size, double moved) {
      if ((at - middle).abs() > size * 0.15) return (at - middle).sign;
      return moved >= 0 ? 1 : -1;
    }

    final across = side(from.dx, box.center.dx, box.width, move.dx);
    final down = side(from.dy, box.center.dy, box.height, move.dy);
    final level = move.dy.abs() <= move.dx.abs() * _oneWay;
    final upright = move.dx.abs() <= move.dy.abs() * _oneWay;
    double widthScale = 1;
    double heightScale = 1;
    late Offset anchor;
    if (level) {
      anchor = Offset(across > 0 ? box.left : box.right, box.center.dy);
      widthScale = (box.width + move.dx * across) / box.width;
    } else if (upright) {
      anchor = Offset(box.center.dx, down > 0 ? box.top : box.bottom);
      heightScale = (box.height + move.dy * down) / box.height;
    } else {
      anchor = Offset(
        across > 0 ? box.left : box.right,
        down > 0 ? box.top : box.bottom,
      );
      final corner = Offset(
        across > 0 ? box.right : box.left,
        down > 0 ? box.bottom : box.top,
      );
      final diagonal = corner - anchor;
      final moved = corner + move - anchor;
      widthScale = heightScale =
          (moved.dx * diagonal.dx + moved.dy * diagonal.dy) /
          diagonal.distanceSquared;
    }
    widthScale = math.max(0.1, widthScale);
    heightScale = math.max(0.1, heightScale);
    Offset stretched(Offset point) => Offset(
      anchor.dx + (point.dx - anchor.dx) * widthScale,
      anchor.dy + (point.dy - anchor.dy) * heightScale,
    );
    return NeatShape._closed([
      for (final point in points) stretched(point),
    ], stretched(center));
  }
}

/// How far off level or upright, as a slope, a drag still stretches the
/// shape only one way: about 22 degrees.
const _oneWay = 0.4;

Rect _boundsOf(List<Offset> points) {
  var box = Rect.fromPoints(points.first, points.first);
  for (final point in points) {
    box = box.expandToInclude(Rect.fromPoints(point, point));
  }
  return box;
}

/// How near level or upright a line must be to be made exactly so, in
/// radians: about 4 degrees.
const _levelWithin = 0.07;

/// The end of a line from [from] to about [to]: exactly level with it, or
/// above or below it, if it's nearly so.
Offset levelled(Offset from, Offset to) {
  final along = to - from;
  if (along == Offset.zero) return to;
  final direction = along.direction;
  if (_offQuarter(direction).abs() > _levelWithin) return to;
  return along.dx.abs() > along.dy.abs()
      ? Offset(to.dx, from.dy)
      : Offset(from.dx, to.dy);
}

/// How far [angle] is from the nearest quarter turn.
double _offQuarter(double angle) {
  const quarter = math.pi / 2;
  return angle - (angle / quarter).roundToDouble() * quarter;
}

/// The line, circle, ellipse, rectangle, triangle or other four-sided shape
/// that the user meant by [drawn], the points of one stroke; null if it's
/// none of them, such as handwriting. With [onlyLines], only lines.
NeatShape? recognizeShape(List<Offset> drawn, {bool onlyLines = false}) {
  if (drawn.length < 2) return null;
  final length = _lengthOf(drawn);
  if (length < _smallest) return null;
  final first = drawn.first;
  final last = drawn.last;
  final gap = (last - first).distance;

  if (gap >= length * 0.9) {
    final furthest = drawn
        .map((point) => _distanceToSegment(point, first, last))
        .reduce(math.max);
    if (furthest <= math.max(1.5, gap * 0.08)) {
      return NeatShape.line(first, levelled(first, last));
    }
  }
  if (onlyLines || drawn.length < 4 || gap > length * 0.2) return null;

  final loop = _evenly(drawn, 72);
  final ellipse = _Ellipse.around(loop);
  if (ellipse == null || ellipse.minor * 2 < _smallest / 2) return null;
  final size = math.sqrt(ellipse.major * ellipse.minor);
  final ellipseError = ellipse.errorOf(loop);

  final corners = _cornersOf(loop, size);
  if (corners.length == 3 || corners.length == 4) {
    final cornersError =
        loop
            .map((point) => _distanceToLoop(point, corners))
            .reduce((a, b) => a + b) /
        loop.length /
        size;
    if (cornersError < ellipseError && cornersError < 0.1) {
      final neat = corners.length == 4
          ? _rectangle(corners) ?? _levelledSides(corners)
          : _levelledSides(corners);
      return NeatShape._closed([...neat, neat.first], _middle(neat));
    }
  }
  if (ellipseError > 0.12) return null;
  return NeatShape._closed(ellipse.outline, ellipse.center);
}

/// Strokes shorter than this, in page points, are dots and letters.
const _smallest = 16.0;

/// The ellipse with the same middle, area and spread as a loop.
class _Ellipse {
  const _Ellipse(this.center, this.major, this.minor, this.angle);

  static _Ellipse? around(List<Offset> loop) {
    // Moments of the area inside, about the first point so that far from
    // the page's corner they stay exact.
    final from = loop.first;
    var area = 0.0, x = 0.0, y = 0.0, xx = 0.0, yy = 0.0, xy = 0.0;
    for (var i = 0; i < loop.length; i++) {
      final a = loop[i] - from;
      final b = loop[(i + 1) % loop.length] - from;
      final cross = a.dx * b.dy - b.dx * a.dy;
      area += cross / 2;
      x += (a.dx + b.dx) * cross / 6;
      y += (a.dy + b.dy) * cross / 6;
      xx += (a.dx * a.dx + a.dx * b.dx + b.dx * b.dx) * cross / 12;
      yy += (a.dy * a.dy + a.dy * b.dy + b.dy * b.dy) * cross / 12;
      xy +=
          (a.dx * b.dy + 2 * a.dx * a.dy + 2 * b.dx * b.dy + b.dx * a.dy) *
          cross /
          24;
    }
    if (area.abs() < 1) return null;
    x /= area;
    y /= area;
    xx = xx / area - x * x;
    yy = yy / area - y * y;
    xy = xy / area - x * y;
    final middle = (xx + yy) / 2;
    final spread = math.sqrt(math.pow((xx - yy) / 2, 2) + xy * xy);
    if (middle - spread <= 0) return null;
    return _Ellipse(
      from + Offset(x, y),
      2 * math.sqrt(middle + spread),
      2 * math.sqrt(middle - spread),
      math.atan2(2 * xy, xx - yy) / 2,
    );
  }

  final Offset center;

  /// Half its length and width.
  final double major;
  final double minor;

  /// Which way its length goes.
  final double angle;

  /// How far [loop] strays from it on average, as a share of its size.
  double errorOf(List<Offset> loop) {
    var sum = 0.0;
    for (final point in loop) {
      final at = turnedAbout(Offset.zero, point - center, -angle);
      sum += (Offset(at.dx / major, at.dy / minor).distance - 1).abs();
    }
    return sum / loop.length;
  }

  /// Points around it: a true circle if it's nearly one, and level or
  /// upright if it's nearly so.
  List<Offset> get outline {
    final round = minor > major * 0.8;
    final radius = math.sqrt(major * minor);
    final across = round ? radius : major;
    final down = round ? radius : minor;
    final off = _offQuarter(angle);
    final turn = round
        ? 0.0
        : off.abs() < 0.2
        ? angle - off
        : angle;
    const segments = 72;
    return [
      for (var i = 0; i <= segments; i++)
        center +
            turnedAbout(
              Offset.zero,
              Offset(
                across * math.cos(i * 2 * math.pi / segments),
                down * math.sin(i * 2 * math.pi / segments),
              ),
              turn,
            ),
    ];
  }
}

/// The corners of [loop], clockwise or not as it was drawn.
List<Offset> _cornersOf(List<Offset> loop, double size) {
  // Starts at the point furthest from the middle, which is a corner if
  // there are any.
  final middle = _middle(loop);
  var start = 0;
  for (var i = 1; i < loop.length; i++) {
    if ((loop[i] - middle).distance > (loop[start] - middle).distance) {
      start = i;
    }
  }
  final around = [...loop.skip(start), ...loop.take(start), loop[start]];
  final corners = _simplified(around, size * 0.22)..removeLast();
  // A corner that hardly turns is only a bend in a side.
  for (var i = 0; corners.length > 3 && i < corners.length;) {
    final before = corners[(i - 1) % corners.length];
    final after = corners[(i + 1) % corners.length];
    final turn = _between(corners[i] - before, after - corners[i]);
    if (turn < 0.5) {
      corners.removeAt(i);
      i = 0;
    } else {
      i++;
    }
  }
  return corners;
}

/// [points] without those less than [tolerance] from the line between the
/// ones kept (Ramer–Douglas–Peucker).
List<Offset> _simplified(List<Offset> points, double tolerance) {
  if (points.length < 3) return [...points];
  var furthest = 0;
  var distance = 0.0;
  for (var i = 1; i < points.length - 1; i++) {
    final away = _distanceToSegment(points[i], points.first, points.last);
    if (away > distance) {
      distance = away;
      furthest = i;
    }
  }
  if (distance <= tolerance) return [points.first, points.last];
  return [
    ..._simplified(points.sublist(0, furthest + 1), tolerance)..removeLast(),
    ..._simplified(points.sublist(furthest), tolerance),
  ];
}

/// The rectangle nearest four [corners], level if it's nearly so and a
/// square if it's nearly one; null if their angles aren't nearly square.
List<Offset>? _rectangle(List<Offset> corners) {
  var sin = 0.0, cos = 0.0;
  for (var i = 0; i < 4; i++) {
    final side = corners[(i + 1) % 4] - corners[i];
    final next = corners[(i + 2) % 4] - corners[(i + 1) % 4];
    if ((_between(side, next) - math.pi / 2).abs() > 0.4) return null;
    // Four times the angle is the same for all four sides; longer sides
    // say more about it.
    sin += side.distance * math.sin(4 * side.direction);
    cos += side.distance * math.cos(4 * side.direction);
  }
  var turn = math.atan2(sin, cos) / 4;
  if (turn.abs() < 0.15) turn = 0;
  final middle = _middle(corners);
  final level = [
    for (final corner in corners) turnedAbout(middle, corner, -turn),
  ];
  final xs = [for (final corner in level) corner.dx]..sort();
  final ys = [for (final corner in level) corner.dy]..sort();
  var box = Rect.fromLTRB(
    (xs[0] + xs[1]) / 2,
    (ys[0] + ys[1]) / 2,
    (xs[2] + xs[3]) / 2,
    (ys[2] + ys[3]) / 2,
  );
  if (box.shortestSide > box.longestSide * 0.88) {
    box = Rect.fromCenter(
      center: box.center,
      width: (box.width + box.height) / 2,
      height: (box.width + box.height) / 2,
    );
  }
  return [
    for (final corner in [
      box.topLeft,
      box.topRight,
      box.bottomRight,
      box.bottomLeft,
    ])
      turnedAbout(middle, corner, turn),
  ];
}

/// [corners] with the sides that are nearly level made exactly so.
List<Offset> _levelledSides(List<Offset> corners) {
  final neat = [...corners];
  for (var i = 0; i < neat.length; i++) {
    final next = (i + 1) % neat.length;
    final side = neat[next] - neat[i];
    if (side.dx.abs() < side.dy.abs() ||
        _offQuarter(side.direction).abs() > 0.15) {
      continue;
    }
    final y = (neat[i].dy + neat[next].dy) / 2;
    neat[i] = Offset(neat[i].dx, y);
    neat[next] = Offset(neat[next].dx, y);
  }
  return neat;
}

/// The angle between two directions, from 0 to half a turn.
double _between(Offset a, Offset b) {
  final angle = (b.direction - a.direction).abs();
  return angle > math.pi ? 2 * math.pi - angle : angle;
}

Offset _middle(List<Offset> points) =>
    points.reduce((a, b) => a + b) / points.length.toDouble();

double _lengthOf(List<Offset> points) {
  var length = 0.0;
  for (var i = 1; i < points.length; i++) {
    length += (points[i] - points[i - 1]).distance;
  }
  return length;
}

/// [count] points an even distance apart around the loop through [points],
/// which closes from the last back to the first.
List<Offset> _evenly(List<Offset> points, int count) {
  final closed = [...points, points.first];
  final step = _lengthOf(closed) / count;
  final spread = [closed.first];
  var travelled = 0.0;
  for (var i = 1; i < closed.length; i++) {
    final from = closed[i - 1];
    final side = closed[i] - from;
    final length = side.distance;
    while (spread.length < count &&
        spread.length * step <= travelled + length &&
        length > 0) {
      spread.add(from + side * ((spread.length * step - travelled) / length));
    }
    travelled += length;
  }
  return spread;
}

double _distanceToLoop(Offset point, List<Offset> corners) => [
  for (var i = 0; i < corners.length; i++)
    _distanceToSegment(point, corners[i], corners[(i + 1) % corners.length]),
].reduce(math.min);

double _distanceToSegment(Offset point, Offset a, Offset b) {
  final side = b - a;
  final squared = side.distanceSquared;
  if (squared == 0) return (point - a).distance;
  final from = point - a;
  final along = ((from.dx * side.dx + from.dy * side.dy) / squared).clamp(
    0.0,
    1.0,
  );
  return (from - side * along).distance;
}
