import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/ui/editor/ink/page_image_frame.dart';

import '../../../helpers/geometry.dart';

/// A picture 40 by 20 points at the page's top-left corner, turned a
/// quarter turn clockwise: it stands 20 wide and 40 high about its middle.
final _turned = PageImage(
  id: 'image',
  pageId: 'page',
  fileId: 'file',
  x: 0,
  y: 0,
  width: 40,
  height: 20,
  rotation: math.pi / 2,
  addedAt: DateTime.utc(2026),
);

void main() {
  test('a turned image covers the area it turned to', () {
    expect(_turned.bounds, rectNear(const Rect.fromLTRB(10, -10, 30, 30)));
    expect(_turned.covers(const Offset(20, -5)), isTrue);
    expect(_turned.covers(const Offset(25, 25)), isTrue);
    // Where it was before it turned.
    expect(_turned.covers(const Offset(3, 10)), isFalse);
    expect(_turned.covers(const Offset(37, 10)), isFalse);
  });

  test('its corners turn with it', () {
    // The picture's top-left corner is now top right.
    expect(_turned.pointAt(0, 0), offsetNear(const Offset(30, -10)));
    expect(_turned.corners, [
      offsetNear(const Offset(30, -10)),
      offsetNear(const Offset(30, 30)),
      offsetNear(const Offset(10, 30)),
      offsetNear(const Offset(10, -10)),
    ]);
  });

  test('crops a turned image keeping what it still shows in place', () {
    final cropped = _turned.croppedTo(const ImageCrop(0.5, 0, 1, 1));

    expect(cropped.rotation, _turned.rotation);
    expect(cropped.frame, rectNear(const Rect.fromLTWH(10, 10, 20, 20)));
    // The picture's top-right corner stayed where it was.
    expect(cropped.pointAt(1, 0), offsetNear(_turned.pointAt(1, 0)));

    final widened = cropped.croppedTo(ImageCrop.whole);
    expect(widened.frame, rectNear(_turned.frame));
  });

  test('keeps turns from 0 up to a full turn, quarter turns exact', () {
    expect(normalizedTurn(2 * math.pi + math.pi / 2), math.pi / 2);
    expect(normalizedTurn(-math.pi / 2), 3 * math.pi / 2);
    expect(normalizedTurn(4 * (math.pi / 2)), 0);
    expect(normalizedTurn(-0.5), closeTo(2 * math.pi - 0.5, 1e-12));
  });
}
