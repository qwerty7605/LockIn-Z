import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:lockin_z/data/services/picture_decoder.dart';

const _signatures = {
  'png': [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A],
  'jpeg': [0xFF, 0xD8, 0xFF],
  'gif': [0x47, 0x49, 0x46, 0x38, 0x39, 0x61],
};

/// Bytes that [FakePictureDecoder] reads as an image [width] by [height]
/// pixels, starting like a file in [format]: 'png', 'jpeg' or 'gif'.
Uint8List fakeImage(int width, int height, {String format = 'png'}) =>
    Uint8List.fromList([
      ..._signatures[format] ?? (throw ArgumentError.value(format)),
      ...ascii.encode(' $width x $height'),
    ]);

/// Reads only [fakeImage]s, so tests need no real images. Drawing never
/// reads the file, which widget tests can't.
class FakePictureDecoder implements PictureDecoder {
  /// The paths of the files decoded to draw, in order.
  final decoded = <String>[];

  @override
  Future<({int width, int height})> sizeOf(Uint8List bytes) async =>
      _size(bytes);

  @override
  Future<Uint8List> toPng(Uint8List bytes, {required int maxSide}) async {
    final size = _size(bytes);
    final scale = math.min(1.0, maxSide / math.max(size.width, size.height));
    return fakeImage(
      (size.width * scale).round(),
      (size.height * scale).round(),
    );
  }

  @override
  Future<ui.Image> decode(String path, {required int maxPixels}) async {
    decoded.add(path);
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawColor(const ui.Color(0xFF808080), ui.BlendMode.src);
    final picture = recorder.endRecording();
    try {
      return picture.toImageSync(4, 4);
    } finally {
      picture.dispose();
    }
  }

  static ({int width, int height}) _size(Uint8List bytes) {
    final match = RegExp(r' (\d+) x (\d+)$').firstMatch(latin1.decode(bytes));
    if (match == null) throw Exception('Invalid image data');
    return (width: int.parse(match[1]!), height: int.parse(match[2]!));
  }
}
