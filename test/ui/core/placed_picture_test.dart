import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/picture_place.dart';
import 'package:lockin_z/ui/core/placed_picture.dart';
import 'package:material_ui/material_ui.dart';

/// A picture that's open already.
class _Open extends ImageProvider<_Open> {
  const _Open(this.image);

  final ui.Image image;

  @override
  Future<_Open> obtainKey(ImageConfiguration configuration) =>
      SynchronousFuture(this);

  @override
  ImageStreamCompleter loadImage(_Open key, ImageDecoderCallback decode) =>
      OneFrameImageStreamCompleter(
        SynchronousFuture(ImageInfo(image: image.clone())),
      );
}

/// One that says where each of its spots is: the more to the right the
/// redder, the lower the greener.
Future<ui.Image> _map(int width, int height) {
  final pixels = Uint8List(width * height * 4);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      pixels.setAll((y * width + x) * 4, [
        (255 * x / (width - 1)).round(),
        (255 * y / (height - 1)).round(),
        200,
        255,
      ]);
    }
  }
  final buffer = ui.ImmutableBuffer.fromUint8List(pixels);
  return buffer.then((buffer) async {
    final descriptor = ui.ImageDescriptor.raw(
      buffer,
      width: width,
      height: height,
      pixelFormat: ui.PixelFormat.rgba8888,
    );
    return (await (await descriptor.instantiateCodec()).getNextFrame()).image;
  });
}

void main() {
  const frame = Size(90, 120);
  const size = Size(200, 160);

  testWidgets('shows the part its place says', (tester) async {
    final picture = (await tester.runAsync(
      () => _map(size.width.toInt(), size.height.toInt()),
    ))!;
    addTearDown(picture.dispose);
    for (final place in const [
      PicturePlace.middle,
      PicturePlace(x: -1),
      PicturePlace(x: 0.6, y: 0.3, zoom: 2),
      PicturePlace(x: 1, y: -1, zoom: 3),
      PicturePlace(x: 1, y: 1, zoom: 3, whole: true),
    ]) {
      await tester.pumpWidget(
        Center(
          child: RepaintBoundary(
            child: SizedBox.fromSize(
              size: frame,
              child: Directionality(
                textDirection: TextDirection.ltr,
                child: PlacedPicture(image: _Open(picture), place: place),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final shown = (await tester.runAsync(() async {
        final boundary = tester.renderObject<RenderRepaintBoundary>(
          find.byType(RepaintBoundary).last,
        );
        final image = await boundary.toImage();
        final data = await image.toByteData();
        image.dispose();
        return data!;
      }))!;
      final at = place.rectIn(frame, size);
      for (final spot in const [
        Offset(10, 10),
        Offset(80, 20),
        Offset(45, 60),
        Offset(20, 110),
        Offset(82, 105),
      ]) {
        final byte = ((spot.dy.toInt() * frame.width + spot.dx) * 4).toInt();
        final inside = at.contains(spot);
        // Nothing covers the sides of one that shows whole.
        expect(shown.getUint8(byte + 3), inside ? 255 : 0, reason: '$place');
        if (!inside) continue;
        expect(
          shown.getUint8(byte),
          closeTo(255 * (spot.dx + 0.5 - at.left) / at.width, 4),
          reason: 'across at $spot, $place',
        );
        expect(
          shown.getUint8(byte + 1),
          closeTo(255 * (spot.dy + 0.5 - at.top) / at.height, 4),
          reason: 'down at $spot, $place',
        );
      }
    }
  });
}
