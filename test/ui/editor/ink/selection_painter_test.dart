import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/ui/editor/ink/selection_painter.dart';
import 'package:lockin_z/ui/editor/ink/selection_transform.dart';

import '../../../helpers/geometry.dart';

PageImage _image(double y, {double height = 20, double rotation = 0}) =>
    PageImage(
      id: 'image $y $rotation',
      pageId: 'page',
      fileId: 'file',
      x: 10,
      y: y,
      width: 40,
      height: height,
      rotation: rotation,
      addedAt: DateTime.utc(2026),
    );

void main() {
  // At 2 pixels a point, the handle is 18 points out.
  const pixel = 0.5;

  test('the turning handle hangs above the frame', () {
    final selection = InkSelection(const [], images: [_image(100)]);

    final turn = selection.turnHandle(pixel: pixel, pageHeight: 300);
    expect(turn.anchor, const Offset(30, 96));
    expect(turn.handle, const Offset(30, 78));
  });

  test('the turning handle goes below the frame at the top of the page, '
      'and inside it when the page has no room', () {
    final top = InkSelection(const [], images: [_image(5)]);
    expect(
      top.turnHandle(pixel: pixel, pageHeight: 300).handle,
      const Offset(30, 47),
    );

    final tall = InkSelection(const [], images: [_image(0, height: 300)]);
    expect(
      tall.turnHandle(pixel: pixel, pageHeight: 300).handle,
      const Offset(30, 14),
    );
  });

  test('the frame and its turning handle turn while the selection does', () {
    final selection = InkSelection(const [], images: [_image(100)]);
    final turning = selection.withTransform(
      SelectionTransform(origin: selection.bounds.center, rotation: math.pi),
    );

    // Upside down, the handle hangs below.
    final turn = turning.turnHandle(pixel: pixel, pageHeight: 300);
    expect(turn.anchor, offsetNear(const Offset(30, 124)));
    expect(turn.handle, offsetNear(const Offset(30, 142)));
    expect(turning.frame, rectNear(selection.frame));

    final quarter = selection.withTransform(
      SelectionTransform(
        origin: selection.bounds.center,
        rotation: math.pi / 2,
      ),
    );
    expect(quarter.frame, rectNear(const Rect.fromLTRB(16, 86, 44, 134)));
  });

  test('covers turned images as they show, and knows their turn', () {
    final selection = InkSelection(
      const [],
      images: [_image(100, rotation: math.pi / 2)],
    );

    expect(selection.bounds, rectNear(const Rect.fromLTRB(20, 90, 40, 130)));
    expect(selection.turned, math.pi / 2);
    expect(
      InkSelection(
        const [],
        images: [_image(100, rotation: 1), _image(200)],
      ).turned,
      0,
    );
  });
}
