import 'dart:math' as math;
import 'dart:math' show Point;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/page_finding.dart';
import 'package:lockin_z/domain/models/photo_corners.dart';

const _width = 480;
const _height = 640;

/// A photo of what's between [page]'s corners on a desk: [inside] and
/// [outside] say how bright each is, brighter to the right as light from a
/// window makes it, with some grain and lines of writing [ink] dark. With
/// [inkAround], there's writing that dark all around it too.
Uint8List _photo(
  PhotoCorners? page, {
  int inside = 215,
  int outside = 90,
  int ink = 50,
  int? inkAround,
}) {
  final random = math.Random(3);
  final gray = Uint8List(_width * _height);
  final corners = page?.all;
  for (var y = 0; y < _height; y++) {
    for (var x = 0; x < _width; x++) {
      final at = Point((x + 0.5) / _width, (y + 0.5) / _height);
      var isIn = corners != null;
      for (var i = 0; i < 4 && isIn; i++) {
        final (a, b) = (corners![i], corners[(i + 1) % 4]);
        isIn = (b.x - a.x) * (at.y - a.y) - (b.y - a.y) * (at.x - a.x) >= 0;
      }
      var light = isIn ? inside : outside;
      final isLine = y % 24 < 7 && (x ~/ 5).isEven && x % 130 > 20;
      if (isIn && isLine && at.x > 0.3 && at.x < 0.65) light = ink;
      if (!isIn && isLine && inkAround != null) light = inkAround;
      final shade = 0.75 + 0.25 * x / _width;
      gray[y * _width + x] = (light * shade + random.nextInt(13) - 6)
          .round()
          .clamp(0, 255);
    }
  }
  return gray;
}

void _expectNear(PhotoCorners? found, PhotoCorners page) {
  expect(found, isNotNull);
  for (var i = 0; i < 4; i++) {
    expect(
      found!.all[i].distanceTo(page.all[i]),
      lessThan(0.012),
      reason: 'corner $i of $found',
    );
  }
}

void main() {
  const page = PhotoCorners(
    topLeft: Point(0.16, 0.12),
    topRight: Point(0.8, 0.17),
    bottomRight: Point(0.9, 0.88),
    bottomLeft: Point(0.1, 0.81),
  );

  test('finds a light page on a darker desk', () {
    _expectNear(findPage(_photo(page), _width, _height), page);
  });

  test('finds a dark board on a light wall', () {
    final photo = _photo(page, inside: 60, outside: 190, ink: 200);

    _expectNear(findPage(photo, _width, _height), page);
  });

  test('finds a page that goes past a side of the photo', () {
    const past = PhotoCorners(
      topLeft: Point(0, 0.12),
      topRight: Point(0.8, 0.17),
      bottomRight: Point(0.86, 0.88),
      bottomLeft: Point(0, 0.8),
    );

    final found = findPage(_photo(past), _width, _height);

    expect(found, isNotNull);
    expect(found!.topRight.distanceTo(past.topRight), lessThan(0.02));
    expect(found.bottomRight.distanceTo(past.bottomRight), lessThan(0.02));
    expect(found.topLeft.x, lessThan(0.03));
    expect(found.bottomLeft.x, lessThan(0.03));
  });

  test("doesn't take a dark picture on a page for a board", () {
    const picture = PhotoCorners(
      topLeft: Point(0.2, 0.35),
      topRight: Point(0.8, 0.35),
      bottomRight: Point(0.8, 0.8),
      bottomLeft: Point(0.2, 0.8),
    );
    PhotoCorners? find({int? inkAround}) => findPage(
      _photo(picture, inside: 60, outside: 215, ink: 60, inkAround: inkAround),
      _width,
      _height,
    );

    _expectNear(find(), picture);
    expect(find(inkAround: 50), isNull);
  });

  test('finds a page that lies on others', () {
    final photo = _photo(page, inside: 230, outside: 150, inkAround: 100);

    _expectNear(findPage(photo, _width, _height), page);
  });

  test('finds nothing where no page has an edge', () {
    // An empty desk, a page that fills the photo, and a tiny photo.
    expect(findPage(_photo(null), _width, _height), isNull);
    expect(findPage(_photo(PhotoCorners.whole), _width, _height), isNull);
    expect(findPage(Uint8List(20 * 20), 20, 20), isNull);
    expect(findPage(Uint8List(_width * _height), _width, _height), isNull);
  });
}
