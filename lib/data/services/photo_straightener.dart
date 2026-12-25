import 'dart:isolate';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;

import '../../domain/models/page_finding.dart' as finding;
import '../../domain/models/page_look.dart';
import '../../domain/models/photo_corners.dart';
import '../../domain/models/white_paper.dart';

typedef _Pixels = ({Uint8List pixels, int width, int height});

/// Finds the paper or board in a photo, and makes a picture of it as if it
/// was seen straight on, on clean white paper if that's wanted. It's all done
/// on the device, away from the main isolate, so the app doesn't freeze.
class PhotoStraightener {
  const PhotoStraightener();

  /// The longest side of a straightened picture, in pixels: a sheet of
  /// paper stays sharp zoomed in, at well under a megabyte.
  static const maxSide = 2400;

  static const _quality = 86;

  /// The longest side of a photo that [preview] is made from, in pixels:
  /// about as many as it's shown with, and quick to work on.
  static const _previewSide = 1000;

  /// Where the paper or board in [photo] is; null if none is clear.
  Future<PhotoCorners?> findPage(ui.Image photo) async {
    final scale = math.min(
      1.0,
      finding.pageFindingSide / math.max(photo.width, photo.height),
    );
    final (:pixels, :width, :height) = await _smallPixels(photo, scale);
    return Isolate.run(
      () => finding.findPage(brightness(pixels), width, height),
    );
  }

  /// What's between [corners] in [photo] seen straight on, with [look], as a
  /// JPEG file.
  Future<Uint8List> straighten(
    ui.Image photo,
    PhotoCorners corners, {
    PageLook look = PageLook.photo,
  }) async {
    final (width, height) = (photo.width, photo.height);
    final pixels = await _pixelsOf(photo);
    return Isolate.run(() {
      final page = _pageIn(pixels, width, height, corners, look);
      return img.encodeJpg(
        img.Image.fromBytes(
          width: page.width,
          height: page.height,
          bytes: page.pixels.buffer,
        ),
        quality: _quality,
      );
    });
  }

  /// What [straighten] makes, small, to show while the user picks.
  Future<ui.Image> preview(
    ui.Image photo,
    PhotoCorners corners, {
    PageLook look = PageLook.photo,
  }) async {
    final (:pixels, :width, :height) = await _smallPixels(
      photo,
      math.min(1, _previewSide / math.max(photo.width, photo.height)),
    );
    final page = await Isolate.run(() {
      final page = _pageIn(pixels, width, height, corners, look);
      return (
        pixels: _withAlpha(page.pixels),
        width: page.width,
        height: page.height,
      );
    });
    final buffer = await ui.ImmutableBuffer.fromUint8List(page.pixels);
    final descriptor = ui.ImageDescriptor.raw(
      buffer,
      width: page.width,
      height: page.height,
      pixelFormat: ui.PixelFormat.rgba8888,
    );
    try {
      final codec = await descriptor.instantiateCodec();
      try {
        return (await codec.getNextFrame()).image;
      } finally {
        codec.dispose();
      }
    } finally {
      descriptor.dispose();
      buffer.dispose();
    }
  }

  /// The page between [corners] in the photo with [pixels], in RGBA, [width]
  /// by [height], seen straight on, with [look], in RGB.
  static _Pixels _pageIn(
    Uint8List pixels,
    int width,
    int height,
    PhotoCorners corners,
    PageLook look,
  ) {
    final to = corners.straightenedSize(width, height, maxSide: maxSide);
    final straight = straightened(
      pixels,
      width,
      height,
      corners,
      toWidth: to.width,
      toHeight: to.height,
    );
    switch (look) {
      case PageLook.photo:
        break;
      case PageLook.whitePaper:
        whitenPaper(straight, to.width, to.height);
      case PageLook.blackAndWhite:
        whitenPaper(straight, to.width, to.height, gray: true);
    }
    return (pixels: straight, width: to.width, height: to.height);
  }

  /// [pixels], in RGB, in RGBA.
  static Uint8List _withAlpha(Uint8List pixels) {
    final all = Uint8List(pixels.length ~/ 3 * 4);
    for (var from = 0, to = 0; from < pixels.length; from += 3, to += 4) {
      all[to] = pixels[from];
      all[to + 1] = pixels[from + 1];
      all[to + 2] = pixels[from + 2];
      all[to + 3] = 255;
    }
    return all;
  }

  /// The pixels of [photo], in RGBA, made [scale] times as big.
  static Future<_Pixels> _smallPixels(ui.Image photo, double scale) async {
    final width = math.max(1, (photo.width * scale).round());
    final height = math.max(1, (photo.height * scale).round());
    final small = await _resized(photo, width, height);
    try {
      return (pixels: await _pixelsOf(small), width: width, height: height);
    } finally {
      small.dispose();
    }
  }

  static Future<ui.Image> _resized(ui.Image image, int width, int height) {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawImageRect(
      image,
      ui.Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      ui.Rect.fromLTWH(0, 0, width.toDouble(), height.toDouble()),
      // Averages the pixels each one replaces.
      ui.Paint()..filterQuality = ui.FilterQuality.medium,
    );
    final picture = recorder.endRecording();
    try {
      return picture.toImage(width, height);
    } finally {
      picture.dispose();
    }
  }

  static Future<Uint8List> _pixelsOf(ui.Image image) async {
    final data = await image.toByteData();
    if (data == null) throw StateError("Couldn't read the photo's pixels");
    return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
  }

  /// How bright each of [pixels], in RGBA, looks.
  static Uint8List brightness(Uint8List pixels) {
    final gray = Uint8List(pixels.length ~/ 4);
    for (var i = 0, at = 0; i < gray.length; i++, at += 4) {
      gray[i] =
          (pixels[at] * 77 + pixels[at + 1] * 150 + pixels[at + 2] * 29) >> 8;
    }
    return gray;
  }

  /// What's between [corners] in the photo with [pixels], in RGBA, [width]
  /// by [height], seen straight on: [toWidth] by [toHeight] pixels, in RGB.
  static Uint8List straightened(
    Uint8List pixels,
    int width,
    int height,
    PhotoCorners corners, {
    required int toWidth,
    required int toHeight,
  }) {
    final m = corners.fromStraight;
    final straight = Uint8List(toWidth * toHeight * 3);
    final (maxX, maxY) = (width - 1.0, height - 1.0);
    var to = 0;
    for (var row = 0; row < toHeight; row++) {
      final v = (row + 0.5) / toHeight;
      for (var column = 0; column < toWidth; column++) {
        final u = (column + 0.5) / toWidth;
        final by = m[6] * u + m[7] * v + m[8];
        // The middle of a pixel is half way across it.
        final x = ((m[0] * u + m[1] * v + m[2]) / by * width - 0.5).clamp(
          0.0,
          maxX,
        );
        final y = ((m[3] * u + m[4] * v + m[5]) / by * height - 0.5).clamp(
          0.0,
          maxY,
        );
        final left = x.toInt();
        final top = y.toInt();
        final dx = x - left;
        final dy = y - top;
        final at = (top * width + left) * 4;
        final right = left < width - 1 ? 4 : 0;
        final below = top < height - 1 ? width * 4 : 0;
        final a = (1 - dx) * (1 - dy);
        final b = dx * (1 - dy);
        final c = (1 - dx) * dy;
        final d = dx * dy;
        for (var i = 0; i < 3; i++) {
          straight[to++] =
              (pixels[at + i] * a +
                      pixels[at + right + i] * b +
                      pixels[at + below + i] * c +
                      pixels[at + below + right + i] * d +
                      0.5)
                  .toInt();
        }
      }
    }
    return straight;
  }
}
