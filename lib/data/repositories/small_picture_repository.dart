import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:image/image.dart' as img;
import 'package:uuid/uuid.dart';

import '../../domain/models/outside_values.dart';
import '../../domain/models/page_image.dart';
import '../services/image_store.dart';
import '../services/photo_picker.dart';
import '../services/picture_bytes.dart';
import '../services/picture_decoder.dart';

/// A file that isn't a picture the app can read.
class NotAPictureException implements Exception {
  const NotAPictureException();
}

/// Keeps small copies of pictures the user picked, as JPEG: at most
/// [maxSide] pixels on their longest side, and without where and when they
/// were taken.
abstract class SmallPictureRepository {
  SmallPictureRepository(
    this._store, {
    required this.maxSide,
    this._picker,
    this._decoder = const PictureDecoder(),
    this._uuid = const Uuid(),
  });

  final ImageStore _store;
  PhotoPicker? _picker;
  final PictureDecoder _decoder;
  final Uuid _uuid;
  final int maxSide;

  /// Has the user pick one of the phone's pictures, and returns where the
  /// copy of it for [keepChosen] is; null if they pick none.
  Future<String?> choosePicture() => (_picker ??= PhotoPicker()).choosePhoto();

  /// Keeps a small copy of the picture at [path] from [choosePicture], and
  /// returns its ID. Throws [NotAPictureException] if it isn't a picture.
  Future<String> keepChosen(String path) async {
    try {
      return await keepPicture(path);
    } finally {
      try {
        await _picker?.forget(path);
      } catch (_) {
        // The phone empties the app's temporary files sooner or later.
      }
    }
  }

  /// Keeps a small copy of the picture at [path] and returns its ID.
  /// Throws [NotAPictureException] if it isn't a picture.
  Future<String> keepPicture(String path) async {
    final bytes = await File(path).readAsBytes();
    final maxSide = this.maxSide;
    final jpeg = await Isolate.run(() => shrinkPicture(bytes, maxSide));
    if (jpeg == null) throw const NotAPictureException();
    final id = _uuid.v7();
    await _store.write(id, ImageFormat.jpeg, jpeg);
    return id;
  }

  /// Where picture [id] is kept.
  Future<String> pathOf(String id) => _store.pathOf(id, ImageFormat.jpeg);

  /// Picture [id], to draw.
  Future<ui.Image> open(String id) async =>
      _decoder.decode(await pathOf(id), maxPixels: maxSide * maxSide);

  /// The kept JPEG of picture [id]; null if it's gone.
  Future<Uint8List?> read(String id) async {
    try {
      return await _store.read(id, ImageFormat.jpeg);
    } on FileSystemException {
      return null;
    }
  }

  /// Keeps [bytes] from a backup as picture [id], if they're one as
  /// [keepPicture] makes them. A screen that shows one that can't be opened
  /// might not open itself.
  Future<void> restore(String id, Uint8List bytes) async {
    final header = headerOf(bytes);
    if (!isId(id) ||
        header == null ||
        header.format != ImageFormat.jpeg ||
        header.width > maxSide ||
        header.height > maxSide ||
        // More than the picture takes without being made smaller at all.
        bytes.length > 3 * maxSide * maxSide) {
      return;
    }
    await _store.write(id, ImageFormat.jpeg, bytes);
  }

  /// Deletes the kept pictures not in [keep].
  Future<void> deleteUnused(Set<String> keep) async {
    for (final id in await _store.fileIds()) {
      if (!keep.contains(id)) await _store.delete(id);
    }
  }
}

/// [bytes]' picture made at most [maxSide] on its longest side, as JPEG;
/// null if it isn't a picture.
Uint8List? shrinkPicture(Uint8List bytes, int maxSide) {
  if (headerOf(bytes) case final header? when !isOpenable(header)) {
    return null;
  }
  final img.Image? picture;
  try {
    picture = img.decodeImage(bytes);
  } catch (_) {
    // Damaged: it starts like a picture, but the rest isn't one.
    return null;
  }
  if (picture == null) return null;
  final oriented = img.bakeOrientation(picture);
  final longest = oriented.width > oriented.height
      ? oriented.width
      : oriented.height;
  final small = longest <= maxSide
      ? oriented
      : img.copyResize(
          oriented,
          width: oriented.width >= oriented.height ? maxSide : null,
          height: oriented.height > oriented.width ? maxSide : null,
          interpolation: img.Interpolation.average,
        );
  // Without where and when a photo was taken.
  return img.encodeJpg(small..exif = img.ExifData(), quality: 85);
}
