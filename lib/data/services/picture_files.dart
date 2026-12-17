import 'dart:io';
import 'dart:typed_data';

import '../../domain/models/page_image.dart';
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
/// stickers alike. PNG and JPEG files are kept byte for byte, so
/// see-through parts stay see-through; other formats, and PNG pictures over
/// [maxKeptPixels], become PNG within it.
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
    var kept = bytes;
    try {
      var size = await _decoder.sizeOf(bytes);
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

  /// How [bytes] are stored if they're kept as they are: PNG or JPEG, and
  /// null for other formats.
  static ImageFormat? formatOf(Uint8List bytes) {
    bool startsWith(List<int> signature) =>
        bytes.length >= signature.length &&
        Iterable<int>.generate(signature.length)
            .every((i) => bytes[i] == signature[i]);
    if (startsWith(const [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A])) {
      return ImageFormat.png;
    }
    if (startsWith(const [0xFF, 0xD8, 0xFF])) return ImageFormat.jpeg;
    return null;
  }
}
