import 'dart:async';
import 'dart:convert';
import 'dart:io' show FileSystemException;
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;
import 'package:lockin_z/data/services/phone_clipboard.dart';
import 'package:lockin_z/data/services/dropped_images.dart';
import 'package:lockin_z/data/services/image_store.dart';
import 'package:lockin_z/data/services/picture_decoder.dart';
import 'package:lockin_z/domain/models/image_drop.dart';
import 'package:lockin_z/domain/models/page_image.dart';

/// Bytes that [FakePictureDecoder] reads as an image [width] by [height]
/// pixels, starting like a file in [format]: 'png', 'jpeg' or 'gif'. PNG
/// and JPEG ones say that size as real files do.
Uint8List fakeImage(int width, int height, {String format = 'png'}) {
  final size = ByteData(12)
    ..setUint32(0, width)
    ..setUint32(4, height)
    ..setUint16(8, height)
    ..setUint16(10, width);
  final sizes = size.buffer.asUint8List();
  return Uint8List.fromList([
    ...switch (format) {
      'png' => [
        ...[0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A],
        ...[0, 0, 0, 13, ...ascii.encode('IHDR'), ...sizes.take(8)],
        ...[8, 6, 0, 0, 0, 0, 0, 0, 0],
      ],
      'jpeg' => [
        ...[0xFF, 0xD8, 0xFF, 0xC0, 0, 11, 8, ...sizes.skip(8)],
        ...[1, 1, 0x11, 0],
      ],
      'gif' => ascii.encode('GIF89a'),
      _ => throw ArgumentError.value(format),
    },
    ...ascii.encode(' $width x $height'),
  ]);
}

/// A real JPEG photo as phones take them: where, when and with what it was
/// taken, and which way up it goes.
Uint8List photoWithDetails({int orientation = 6}) {
  final photo = img.Image(width: 40, height: 30);
  for (final pixel in photo) {
    pixel
      ..r = pixel.x * 6
      ..g = pixel.y * 8
      ..b = 120;
  }
  photo.exif.imageIfd
    ..orientation = orientation
    ..make = 'Secret Phone';
  photo.exif.gpsIfd
    ..gpsLatitude = 10.7202
    ..gpsLongitude = 122.5621;
  return img.encodeJpg(photo);
}

/// Reads only [fakeImage]s, so tests need no real images. Drawing never
/// reads the file, which widget tests can't.
class FakePictureDecoder implements PictureDecoder {
  /// The paths of the files decoded to draw, in order.
  final decoded = <String>[];

  @override
  Future<({int width, int height})> sizeOf(Uint8List bytes) async =>
      _size(bytes);

  @override
  Future<Uint8List> toPng(Uint8List bytes, {required int maxPixels}) async {
    final size = _size(bytes);
    final scale = math.min(
      1.0,
      math.sqrt(maxPixels / (size.width * size.height)),
    );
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

/// Keeps image files in memory, so widget tests touch no files.
class MemoryImageStore implements ImageStore {
  /// The kept files' bytes, by file name.
  final files = <String, Uint8List>{};

  /// The files moved in, with the paths they came from, by file name.
  final moved = <String, String>{};

  @override
  Future<String> pathOf(String fileId, ImageFormat format) async =>
      '/images/${ImageStore.fileName(fileId, format)}';

  @override
  Future<void> write(
    String fileId,
    ImageFormat format,
    Uint8List bytes,
  ) async => files[ImageStore.fileName(fileId, format)] = bytes;

  @override
  Future<Uint8List> read(String fileId, ImageFormat format) async =>
      files[ImageStore.fileName(fileId, format)] ??
      (throw FileSystemException('Not kept', fileId));

  @override
  Future<void> moveIn(
    String fileId,
    ImageFormat format,
    String sourcePath,
  ) async {
    final name = ImageStore.fileName(fileId, format);
    if (files.containsKey(name)) return;
    files[name] = Uint8List(0);
    moved[name] = sourcePath;
  }

  @override
  Future<void> delete(String fileId) async =>
      files.removeWhere((name, _) => name.startsWith('$fileId.'));

  @override
  Future<Set<String>> fileIds() async => {
    for (final name in files.keys) name.substring(0, name.indexOf('.')),
  };
}

/// Stands in for the clipboard.
class FakePhoneClipboard implements PhoneClipboard {
  /// A copy of the picture copied, if any.
  ({String path, String name})? image;

  /// The text copied, if any.
  String? text;

  /// When either was copied, if Android says.
  DateTime? copied;

  /// What reading either throws, if anything.
  Object? error;

  @override
  Future<({String path, String name})?> readImage() async {
    if (error case final error?) throw error;
    return image;
  }

  @override
  Future<String?> readText() async {
    if (error case final error?) throw error;
    return text;
  }

  @override
  Future<DateTime?> copiedAt() async => copied;
}

/// Stands in for Android passing on images dragged in from other apps.
class FakeDroppedImages implements DroppedImages {
  final _hovering = StreamController<bool>.broadcast(sync: true);
  final _drops = StreamController<ImageDrop>.broadcast(sync: true);

  /// What the app told Android, in order: whether it takes drops.
  final accepted = <bool>[];

  /// Whether the app takes drops now.
  bool get accepting => accepted.lastOrNull ?? false;

  @override
  Stream<bool> get hovering => _hovering.stream;

  @override
  Stream<ImageDrop> get drops => _drops.stream;

  @override
  Future<void> accept(bool accept) async => accepted.add(accept);

  /// Drags images over the app, or away from it.
  void hover(bool over) => _hovering.add(over);

  /// Drops images on the app.
  void drop(ImageDrop drop) {
    _hovering.add(false);
    _drops.add(drop);
  }
}
