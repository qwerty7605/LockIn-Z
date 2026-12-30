import 'dart:math' as math;
import 'dart:math' show Point;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/photo_corners.dart';

/// Where a page [width] by [height] shows in a photo 4000 by 3000 pixels,
/// taken with a camera like a phone's from [far] away, leaned back by
/// [lean] and turned aside by [aside], in degrees.
PhotoCorners _seen(
  double width,
  double height, {
  double lean = 0,
  double aside = 0,
  double far = 40,
}) {
  final (a, b) = (lean * math.pi / 180, aside * math.pi / 180);
  Point<double> at(double x, double y) {
    // Turned about its upright middle line, then about its level one.
    final (x1, z1) = (x * math.cos(b), x * math.sin(b));
    final y2 = y * math.cos(a) - z1 * math.sin(a);
    final z2 = y * math.sin(a) + z1 * math.cos(a) + far;
    return Point(0.5 + 3000 * x1 / z2 / 4000, 0.5 + 3000 * y2 / z2 / 3000);
  }

  return PhotoCorners(
    topLeft: at(-width / 2, -height / 2),
    topRight: at(width / 2, -height / 2),
    bottomRight: at(width / 2, height / 2),
    bottomLeft: at(-width / 2, height / 2),
  );
}

double _shapeOf(PhotoCorners corners) {
  final (:width, :height) = corners.straightenedSize(4000, 3000, maxSide: 2400);
  return width / height;
}

/// Where [corners] take [point] of the straightened picture in the photo.
Point<double> _through(PhotoCorners corners, Point<double> point) {
  final m = corners.fromStraight;
  final by = m[6] * point.x + m[7] * point.y + m[8];
  return Point(
    (m[0] * point.x + m[1] * point.y + m[2]) / by,
    (m[3] * point.x + m[4] * point.y + m[5]) / by,
  );
}

void main() {
  const some = PhotoCorners(
    topLeft: Point(0.2, 0.1),
    topRight: Point(0.8, 0.2),
    bottomRight: Point(0.9, 0.9),
    bottomLeft: Point(0.1, 0.7),
  );

  test('knows a shape a picture can be made of', () {
    expect(PhotoCorners.whole.isWhole, isTrue);
    expect(PhotoCorners.whole.isUsable, isTrue);
    expect(PhotoCorners.whole.area, 1);
    expect(some.isUsable, isTrue);
    expect(some.isWhole, isFalse);

    // Folded over, bent inward, and with nothing between them.
    expect(some.withCorner(0, const Point(0.95, 0.5)).isUsable, isFalse);
    expect(some.withCorner(2, const Point(0.4, 0.4)).isUsable, isFalse);
    expect(
      const PhotoCorners(
        topLeft: Point(0.5, 0.5),
        topRight: Point(0.52, 0.5),
        bottomRight: Point(0.52, 0.52),
        bottomLeft: Point(0.5, 0.52),
      ).isUsable,
      isFalse,
    );
  });

  test('moves one corner and leaves the rest', () {
    final moved = some.withCorner(2, const Point(1, 1));

    expect(moved.bottomRight, const Point(1.0, 1.0));
    expect(moved.withCorner(2, some.bottomRight), some);
  });

  test('turns with the photo, and back', () {
    final turned = some.turned;

    // What was at the bottom left is at the top left now.
    expect(turned.topLeft.x, closeTo(0.3, 1e-9));
    expect(turned.topLeft.y, closeTo(0.1, 1e-9));
    expect(turned.isUsable, isTrue);
    expect(turned.turned.turned.turned.topLeft.x, closeTo(0.2, 1e-9));

    // On the photo before it was turned, the picture's top left is what the
    // user sees at the top left.
    final before = turned.beforeTurning(1);
    expect(before.topLeft.distanceTo(some.bottomLeft), lessThan(1e-9));
    expect(before.topRight.distanceTo(some.topLeft), lessThan(1e-9));
    expect(before.isUsable, isTrue);
    expect(some.beforeTurning(0), some);
    expect(some.beforeTurning(4), some);
  });

  test('takes the straightened corners to the ones in the photo', () {
    for (final (straight, real) in [
      (const Point(0.0, 0.0), some.topLeft),
      (const Point(1.0, 0.0), some.topRight),
      (const Point(1.0, 1.0), some.bottomRight),
      (const Point(0.0, 1.0), some.bottomLeft),
    ]) {
      expect(_through(some, straight).distanceTo(real), lessThan(1e-9));
    }
    final middle = _through(PhotoCorners.whole, const Point(0.5, 0.25));
    expect(middle.distanceTo(const Point(0.5, 0.25)), lessThan(1e-9));
  });

  test('makes a page as wide for its height as it really is', () {
    // A sheet of letter paper, 8.5 by 11.
    for (final (lean, aside) in [
      (0.0, 0.0),
      (25.0, 0.0),
      (40.0, 0.0),
      (0.0, 35.0),
      (30.0, 20.0),
      (-35.0, 15.0),
    ]) {
      final corners = _seen(8.5, 11, lean: lean, aside: aside);
      expect(
        _shapeOf(corners),
        closeTo(8.5 / 11, 0.01),
        reason: 'leaned $lean, aside $aside',
      );
    }
    // Leaned back a lot, it looks almost as wide as it's high.
    final low = _seen(8.5, 11, lean: 45, aside: 10);
    expect(_shapeOf(low), closeTo(8.5 / 11, 0.01));
    // A wide board, seen from the side.
    expect(_shapeOf(_seen(24, 12, aside: 40)), closeTo(2, 0.02));
  });

  test('is as sharp as the photo, up to the longest side allowed', () {
    expect(PhotoCorners.whole.straightenedSize(1000, 500, maxSide: 2400), (
      width: 1000,
      height: 500,
    ));
    expect(PhotoCorners.whole.straightenedSize(4000, 3000, maxSide: 2400), (
      width: 2400,
      height: 1800,
    ));
    const half = PhotoCorners(
      topLeft: Point(0, 0),
      topRight: Point(0.5, 0),
      bottomRight: Point(0.5, 1),
      bottomLeft: Point(0, 1),
    );
    expect(half.straightenedSize(1000, 1000, maxSide: 2400), (
      width: 500,
      height: 1000,
    ));
  });
}
