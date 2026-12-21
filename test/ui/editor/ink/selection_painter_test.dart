import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/ui/editor/ink/page_image_frame.dart';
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

  test('has handles on every corner and side, or fewer when small', () {
    final big = InkSelection(const [], images: [_image(100, height: 60)]);
    expect(big.resizeHandles(pixel: 0.5), hasLength(8));
    expect(
      big.resizeHandles(pixel: 0.5)[SelectionHandle.right],
      const Offset(54, 130),
    );
    // Zoomed out, only the corners are far enough apart.
    expect(big.resizeHandles(pixel: 1).keys, everyElement(_isCorner));

    // As thin as a line.
    final flat = InkSelection(const [], images: [_image(100, height: 2)]);
    expect(flat.resizeHandles(pixel: 0.5).keys, {
      SelectionHandle.right,
      SelectionHandle.left,
    });
  });

  test('the middle of a small selection still moves it', () {
    final small = InkSelection(const [], images: [_image(100)]);
    expect(small.handleAt(const Offset(30, 110), reach: 24, pixel: 1), isNull);
    expect(
      small.handleAt(const Offset(60, 130), reach: 24, pixel: 1),
      SelectionHandle.bottomRight,
    );
  });

  test('the frame of a tilted image is tilted with it', () {
    final image = _image(100, rotation: 0.3);
    final selection = InkSelection(const [], images: [image]);

    expect(selection.tilt, closeTo(0.3, 1e-9));
    expect(selection.covers(image.bounds.topLeft), isFalse);
    expect(selection.covers(image.corners.first), isTrue);
  });
}

final _isCorner = isA<SelectionHandle>().having(
  (handle) => handle.isCorner,
  'isCorner',
  isTrue,
);
