import 'dart:math' as math;
import 'dart:math' show Point;

/// The corners of a page or board in a photo, as shares of the photo's
/// width and height from its top left, so they fit it at any size.
class PhotoCorners {
  const PhotoCorners({
    required this.topLeft,
    required this.topRight,
    required this.bottomRight,
    required this.bottomLeft,
  });

  /// From the top left clockwise.
  PhotoCorners.of(List<Point<double>> corners)
    : this(
        topLeft: corners[0],
        topRight: corners[1],
        bottomRight: corners[2],
        bottomLeft: corners[3],
      );

  /// The photo's own corners: all of it.
  static const whole = PhotoCorners(
    topLeft: Point(0, 0),
    topRight: Point(1, 0),
    bottomRight: Point(1, 1),
    bottomLeft: Point(0, 1),
  );

  /// The least room between them, as a share of the photo.
  static const minArea = 0.01;

  final Point<double> topLeft;
  final Point<double> topRight;
  final Point<double> bottomRight;
  final Point<double> bottomLeft;

  /// From the top left clockwise.
  List<Point<double>> get all => [topLeft, topRight, bottomRight, bottomLeft];

  bool get isWhole => this == whole;

  /// How much of the photo is between them.
  double get area {
    var twice = 0.0;
    final corners = all;
    for (var i = 0; i < 4; i++) {
      final a = corners[i];
      final b = corners[(i + 1) % 4];
      twice += a.x * b.y - b.x * a.y;
    }
    return twice / 2;
  }

  /// Whether a picture can be made of what's between them: they go around
  /// clockwise with none bent inward, and have some room between them.
  bool get isUsable {
    final corners = all;
    for (var i = 0; i < 4; i++) {
      final a = corners[i];
      final b = corners[(i + 1) % 4];
      final c = corners[(i + 2) % 4];
      final turn = (b.x - a.x) * (c.y - b.y) - (b.y - a.y) * (c.x - b.x);
      if (turn <= 1e-4) return false;
    }
    return area >= minArea;
  }

  /// These, with corner [index], from the top left clockwise, at [to].
  PhotoCorners withCorner(int index, Point<double> to) =>
      PhotoCorners.of([...all]..[index] = to);

  /// Where they are once the photo is turned a quarter turn clockwise.
  PhotoCorners get turned {
    Point<double> turn(Point<double> corner) => Point(1 - corner.y, corner.x);
    return PhotoCorners(
      topLeft: turn(bottomLeft),
      topRight: turn(topLeft),
      bottomRight: turn(topRight),
      bottomLeft: turn(bottomRight),
    );
  }

  /// Where they are in the photo before it was turned [turns] quarter turns
  /// clockwise. The top left is still the one that was at the top left once
  /// it was turned, so a picture made from them is turned too.
  PhotoCorners beforeTurning(int turns) {
    var corners = all;
    for (var i = 0; i < turns % 4; i++) {
      corners = [for (final corner in corners) Point(corner.y, 1 - corner.x)];
    }
    return PhotoCorners.of(corners);
  }

  /// The size in pixels of what's between them seen straight on, from a
  /// photo [width] by [height] pixels: about as sharp as in the photo, but
  /// no longer than [maxSide].
  ({int width, int height}) straightenedSize(
    int width,
    int height, {
    required int maxSide,
  }) {
    final [a, b, c, d] = [
      for (final corner in all) Point(corner.x * width, corner.y * height),
    ];
    var across = math.max(a.distanceTo(b), d.distanceTo(c));
    var down = math.max(a.distanceTo(d), b.distanceTo(c));
    final shape = _shape(a, b, c, d, Point(width / 2, height / 2));
    if (shape != null) {
      // The side that's seen at too low an angle is made longer.
      if (across / down < shape) {
        across = down * shape;
      } else {
        down = across / shape;
      }
    }
    final scale = math.min(1.0, maxSide / math.max(across, down));
    return (
      width: math.max(1, (across * scale).round()),
      height: math.max(1, (down * scale).round()),
    );
  }

  /// How far a phone's main camera sees its picture from, as a share of the
  /// photo's longer side. It's close to this on all of them. Working it out
  /// from the photo instead is far off whenever two sides look level.
  static const _cameraDistance = 0.75;

  /// How many times wider than high the page with corners [a] to [d] really
  /// is, worked out from how it narrows with distance: a page looks shorter
  /// than it is when it's seen at a low angle. [middle] is the middle of the
  /// photo. Null if that can't be right.
  ///
  /// From Zhang and He, "Whiteboard scanning and image enhancement" (2003).
  static double? _shape(
    Point<double> a,
    Point<double> b,
    Point<double> c,
    Point<double> d,
    Point<double> middle,
  ) {
    List<double> at(Point<double> p) => [p.x - middle.x, p.y - middle.y, 1];
    final (m1, m2, m3, m4) = (at(a), at(b), at(d), at(c));
    List<double> cross(List<double> u, List<double> v) => [
      u[1] * v[2] - u[2] * v[1],
      u[2] * v[0] - u[0] * v[2],
      u[0] * v[1] - u[1] * v[0],
    ];
    double dot(List<double> u, List<double> v) =>
        u[0] * v[0] + u[1] * v[1] + u[2] * v[2];
    final diagonal = cross(m1, m4);
    final k2 = dot(diagonal, m3) / dot(cross(m2, m4), m3);
    final k3 = dot(diagonal, m2) / dot(cross(m3, m4), m2);
    final distance = math.max(middle.x, middle.y) * 2 * _cameraDistance;
    double length(double k, List<double> corner) {
      final [x, y, z] = [for (var i = 0; i < 3; i++) k * corner[i] - m1[i]];
      return math.sqrt((x * x + y * y) / (distance * distance) + z * z);
    }

    final shape = length(k2, m2) / length(k3, m3);
    final looks =
        (a.distanceTo(b) + d.distanceTo(c)) /
        (a.distanceTo(d) + b.distanceTo(c));
    if (!shape.isFinite || shape > looks * 2.5 || shape < looks / 2.5) {
      return null;
    }
    return shape;
  }

  /// Takes a point in the straightened picture to where it is in the photo,
  /// both as shares of their width and height: a 3 by 3 matrix, row by row,
  /// that also divides by the third value it gives (Heckbert, 1989).
  List<double> get fromStraight {
    final [a, b, c, d] = all;
    final sx = a.x - b.x + c.x - d.x;
    final sy = a.y - b.y + c.y - d.y;
    final dx1 = b.x - c.x;
    final dx2 = d.x - c.x;
    final dy1 = b.y - c.y;
    final dy2 = d.y - c.y;
    final by = dx1 * dy2 - dx2 * dy1;
    final g = (sx * dy2 - dx2 * sy) / by;
    final h = (dx1 * sy - sx * dy1) / by;
    return [
      b.x - a.x + g * b.x, d.x - a.x + h * d.x, a.x, //
      b.y - a.y + g * b.y, d.y - a.y + h * d.y, a.y,
      g, h, 1,
    ];
  }

  @override
  bool operator ==(Object other) =>
      other is PhotoCorners &&
      other.topLeft == topLeft &&
      other.topRight == topRight &&
      other.bottomRight == bottomRight &&
      other.bottomLeft == bottomLeft;

  @override
  int get hashCode => Object.hash(topLeft, topRight, bottomRight, bottomLeft);

  @override
  String toString() =>
      'PhotoCorners($topLeft, $topRight, $bottomRight, $bottomLeft)';
}
