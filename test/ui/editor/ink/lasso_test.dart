import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/ui/editor/ink/lasso.dart';

Stroke _stroke(String id, List<(double, double)> points) => Stroke(
  id: id,
  pageId: 'page',
  tool: StrokeTool.pen,
  color: 0xFF000000,
  width: 2,
  points: [for (final (x, y) in points) StrokePoint(x: x, y: y)],
  startedAt: DateTime.utc(2026),
);

/// A square lasso from (0, 0) to (100, 100), left open at the end.
const _square = [
  Offset(0, 0),
  Offset(100, 0),
  Offset(100, 100),
  Offset(0, 100),
];

void main() {
  test('picks strokes inside the lasso and skips those outside', () {
    final ids = strokesInLasso([
      _stroke('inside', [(10, 10), (50, 50), (90, 90)]),
      _stroke('outside', [(110, 10), (150, 50)]),
    ], _square);

    expect(ids, {'inside'});
  });

  test('picks a stroke with at least half its points inside', () {
    final ids = strokesInLasso([
      _stroke('half in', [(50, 50), (90, 50), (110, 50), (150, 50)]),
      _stroke('mostly out', [(90, 50), (110, 50), (130, 50), (150, 50)]),
    ], _square);

    expect(ids, {'half in'});
  });

  test('follows the shape of the lasso, not its box', () {
    const triangle = [Offset(0, 0), Offset(100, 0), Offset(0, 100)];

    final ids = strokesInLasso([
      _stroke('in the corner', [(10, 10), (20, 20)]),
      _stroke('past the edge', [(80, 80), (90, 90)]),
    ], triangle);

    expect(ids, {'in the corner'});
  });

  test('a lasso of fewer than three points picks nothing', () {
    final ids = strokesInLasso(
      [
        _stroke('dot', [(5, 5)]),
      ],
      const [Offset(0, 0), Offset(10, 10)],
    );

    expect(ids, isEmpty);
  });

  group('images', () {
    PageImage image(String id, double x, double y, double size) => PageImage(
      id: id,
      pageId: 'page',
      fileId: 'file',
      x: x,
      y: y,
      width: size,
      height: size,
      addedAt: DateTime.utc(2026),
    );

    test('picks images mostly inside the lasso', () {
      final ids = imagesInLasso([
        image('inside', 10, 10, 50),
        image('mostly inside', 40, 40, 80),
        image('mostly outside', 70, 70, 80),
        image('outside', 150, 150, 20),
      ], _square);

      expect(ids, {'inside', 'mostly inside'});
    });

    test('picks an image bigger than a lasso inside it none of the time', () {
      expect(imagesInLasso([image('big', -100, -100, 400)], _square), isEmpty);
    });

    test('follows turned images as they show', () {
      PageImage bar(String id, double rotation) => PageImage(
        id: id,
        pageId: 'page',
        fileId: 'file',
        x: 0,
        y: 45,
        width: 100,
        height: 10,
        rotation: rotation,
        addedAt: DateTime.utc(2026),
      );
      // A tall, thin lasso around the middle.
      const strip = [
        Offset(40, -10),
        Offset(60, -10),
        Offset(60, 110),
        Offset(40, 110),
      ];

      expect(
        imagesInLasso([bar('standing', math.pi / 2), bar('lying', 0)], strip),
        {'standing'},
      );
    });
  });
}
