import 'dart:io';
import 'dart:typed_data';

import '../../domain/models/page_image.dart';
import 'picture_bytes.dart';
import 'picture_decoder.dart';

/// Thrown when a file can't be kept as a picture: it isn't one the device
/// can show, or it's too big.
class ImageImportException implements Exception {
  const ImageImportException(this.cause);

  final Object? cause;

  @override
  String toString() => 'ImageImportException: $cause';
}

/// A picture as the app keeps it: its file's bytes, their format, and its
/// size in pixels, the right way up.
typedef KeptPicture = ({
  Uint8List bytes,
  ImageFormat format,
  int width,
  int height,
});

/// Reads picture files the way the app keeps them, for notebooks and
/// stickers alike. The pictures in PNG and JPEG files are kept as they are,
/// so see-through parts stay see-through, but not what the files tell
/// besides, such as where a photo was taken: notebooks are shared. Other
/// formats, and PNG pictures over [maxKeptPixels], become PNG within it.
class PictureFiles {
  const PictureFiles([this._decoder = const PictureDecoder()]);

  /// The biggest file taken, in bytes.
  static const maxFileSize = 64 << 20;

  /// The most pixels a PNG picture is kept with, about 16 million, so
  /// drawing or exporting it can't run out of memory. JPEG photos keep
  /// their size: the device decodes them smaller, and PDFs take them whole.
  static const maxKeptPixels = 16 << 20;

  final PictureDecoder _decoder;

  /// The picture in the file at [path], as it's kept. Throws
  /// [ImageImportException] if the file isn't a picture the device can
  /// show, or is too big.
  Future<KeptPicture> read(String path) async {
    final Uint8List bytes;
    try {
      final file = File(path);
      if (await file.length() > maxFileSize) {
        throw const ImageImportException('The file is too big');
      }
      bytes = await file.readAsBytes();
    } on FileSystemException catch (error) {
      throw ImageImportException(error);
    }
    return keep(bytes);
  }

  /// The picture a file's [bytes] hold, as it's kept. Throws
  /// [ImageImportException] if they aren't a picture the device can show.
  Future<KeptPicture> keep(Uint8List bytes) async {
    var format = formatOf(bytes);
    try {
      var size = await _decoder.sizeOf(bytes);
      if (!_opens(bytes, size)) {
        throw const ImageImportException('The picture is too big');
      }
      var kept = withoutDetails(bytes);
      if (format == null ||
          format == ImageFormat.png &&
              size.width * size.height > maxKeptPixels) {
        kept = await _decoder.toPng(bytes, maxPixels: maxKeptPixels);
        format = ImageFormat.png;
        size = await _decoder.sizeOf(kept);
      }
      return (
        bytes: kept,
        format: format,
        width: size.width,
        height: size.height,
      );
    } on ImageImportException {
      rethrow;
    } catch (error) {
      throw ImageImportException(error);
    }
  }

  /// Whether the picture in the file at [path] would fill the phone's
  /// memory, to know before showing it. One the device can't show won't.
  Future<bool> isTooBig(String path) async {
    final bytes = await File(path).readAsBytes();
    try {
      return !_opens(bytes, await _decoder.sizeOf(bytes));
    } catch (_) {
      return false;
    }
  }

  static bool _opens(Uint8List bytes, ({int width, int height}) size) =>
      switch (headerOf(bytes)) {
        final header? => isOpenable(header),
        null => size.width * size.height <= mostWholePixels,
      };

  /// Whether the file at [path], from a notebook file or a backup, is a
  /// picture in [format] as the app keeps them. One that isn't is better
  /// missing than opened.
  static bool isKept(String path, ImageFormat format) {
    final header = headerOfFile(path);
    return header != null && header.format == format && isOpenable(header);
  }
}
