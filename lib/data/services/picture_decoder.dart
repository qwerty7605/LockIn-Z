import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'picture_bytes.dart';

/// Reads images with the engine's own decoders, which know every format
/// the device can show and turn photos the right way up. They run only on
/// the main isolate.
class PictureDecoder {
  const PictureDecoder();

  /// The size in pixels of the image in [bytes], the right way up. Throws
  /// if they aren't an image the device can show.
  Future<({int width, int height})> sizeOf(Uint8List bytes) async => _read(
    await ui.ImmutableBuffer.fromUint8List(bytes),
    (descriptor) async => (width: descriptor.width, height: descriptor.height),
  );

  /// The image in [bytes] as a PNG file, made smaller if needed to have at
  /// most [maxPixels] pixels.
  Future<Uint8List> toPng(Uint8List bytes, {required int maxPixels}) async {
    final image = await _read(
      await ui.ImmutableBuffer.fromUint8List(bytes),
      (descriptor) => _decode(descriptor, maxPixels: maxPixels),
    );
    try {
      final data = await image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError("Couldn't write the image as PNG");
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image.dispose();
    }
  }

  /// The biggest file opened, in bytes: more than phones' cameras make.
  static const _maxFileSize = 128 << 20;

  /// The image file at [path], to draw, made smaller if needed to have at
  /// most [maxPixels] pixels. Throws if opening it would fill the phone's
  /// memory: the user may pick a picture that someone sent them.
  Future<ui.Image> decode(String path, {required int maxPixels}) async {
    if (await File(path).length() > _maxFileSize) {
      throw StateError('The file is too big');
    }
    final header = headerOfFile(path);
    if (header != null && !isOpenable(header)) {
      throw StateError('The picture is too big: $header');
    }
    return _read(
      await ui.ImmutableBuffer.fromFilePath(path),
      (descriptor) => _decode(
        descriptor,
        maxPixels: maxPixels,
        // Other formats are opened whole.
        most: header == null ? mostWholePixels : mostPixels,
      ),
    );
  }

  static Future<T> _read<T>(
    ui.ImmutableBuffer buffer,
    Future<T> Function(ui.ImageDescriptor descriptor) use,
  ) async {
    try {
      final descriptor = await ui.ImageDescriptor.encoded(buffer);
      try {
        return await use(descriptor);
      } finally {
        descriptor.dispose();
      }
    } finally {
      buffer.dispose();
    }
  }

  static Future<ui.Image> _decode(
    ui.ImageDescriptor descriptor, {
    required int maxPixels,
    int most = mostPixels,
  }) async {
    final width = descriptor.width;
    final height = descriptor.height;
    if (width * height > most) {
      throw StateError('The picture is too big: $width x $height');
    }
    final scale = math.min(1.0, math.sqrt(maxPixels / (width * height)));
    final smaller = scale < 1;
    final codec = await descriptor.instantiateCodec(
      targetWidth: smaller ? math.max(1, (width * scale).round()) : null,
      targetHeight: smaller ? math.max(1, (height * scale).round()) : null,
    );
    try {
      return (await codec.getNextFrame()).image;
    } finally {
      codec.dispose();
    }
  }
}
