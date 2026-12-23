import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';

import 'package:image/image.dart' as img;
import 'package:uuid/uuid.dart';

import '../../domain/models/outside_values.dart';
import '../../domain/models/page_image.dart';
import '../services/image_store.dart';
import '../services/picture_bytes.dart';

/// A file that isn't a picture the app can read.
class CoverPictureException implements Exception {
  const CoverPictureException();
}

/// Keeps the pictures on notebooks' covers, made small, as JPEG.
class CoverRepository {
  CoverRepository(this._store, {this._uuid = const Uuid()});

  final ImageStore _store;
  final Uuid _uuid;

  /// The longest side of a kept cover picture, in pixels: sharp on a
  /// tablet's notebook card.
  static const maxSide = 720;

  /// Keeps a small copy of the picture at [path] and returns its ID.
  /// Throws [CoverPictureException] if it isn't a picture.
  Future<String> keepPicture(String path) async {
    final bytes = await File(path).readAsBytes();
    final jpeg = await Isolate.run(() => shrink(bytes));
    if (jpeg == null) throw const CoverPictureException();
    final id = _uuid.v7();
    await _store.write(id, ImageFormat.jpeg, jpeg);
    return id;
  }

  /// [bytes]' picture made at most [maxSide] on its longest side, as JPEG;
  /// null if it isn't a picture.
  static Uint8List? shrink(Uint8List bytes) {
    if (headerOf(bytes) case final header? when !isOpenable(header)) {
      return null;
    }
    final picture = img.decodeImage(bytes);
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

  /// Where cover picture [id] is kept.
  Future<String> pathOf(String id) => _store.pathOf(id, ImageFormat.jpeg);

  /// The kept JPEG of cover picture [id]; null if it's gone.
  Future<Uint8List?> read(String id) async {
    try {
      return await _store.read(id, ImageFormat.jpeg);
    } on FileSystemException {
      return null;
    }
  }

  /// Keeps [bytes] from a backup as cover picture [id], if they're one as
  /// [keepPicture] makes them. The home screen shows covers, so one that
  /// can't be opened would keep the whole app from opening.
  Future<void> restore(String id, Uint8List bytes) async {
    final header = headerOf(bytes);
    if (!isId(id) ||
        header == null ||
        header.format != ImageFormat.jpeg ||
        header.width > maxSide ||
        header.height > maxSide) {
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
