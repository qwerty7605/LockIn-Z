import 'dart:io';
import 'dart:ui' as ui;

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../domain/models/image_drop.dart';
import '../../domain/models/page_image.dart';
import '../database/app_database.dart';
import '../services/clipboard_images.dart';
import '../services/dropped_images.dart';
import '../services/image_store.dart';
import '../services/picture_decoder.dart';

/// Thrown when a file can't be added as an image: it isn't one the device
/// can show, or it's too big.
class ImageImportException implements Exception {
  const ImageImportException(this.cause);

  final Object? cause;

  @override
  String toString() => 'ImageImportException: $cause';
}

/// Keeps the images notebooks show: brings image files in, including ones
/// dropped from other apps or pasted, and finds them to draw. Pages place
/// them through PageRepository.
class ImageRepository {
  ImageRepository(
    this._db,
    this._store, {
    this._decoder = const PictureDecoder(),
    DroppedImages? droppedImages,
    ClipboardImages? clipboardImages,
    this._uuid = const Uuid(),
    DateTime Function()? clock,
  }) : _dropped = droppedImages ?? DroppedImages(),
       _clipboard = clipboardImages ?? ClipboardImages(),
       _clock = clock ?? (() => DateTime.now().toUtc());

  /// The biggest file taken, in bytes.
  static const maxFileSize = 64 << 20;

  /// The most pixels a PNG image is kept with, about 16 million, so drawing
  /// or exporting it can't run out of memory. Bigger ones, and images that
  /// aren't PNG or JPEG, are kept as PNG made this small. JPEG photos keep
  /// their size: the device decodes them smaller, and PDFs take them whole.
  static const maxKeptPixels = 16 << 20;

  /// The most pixels an image is drawn from, so a big photo doesn't fill
  /// the memory: about 4 million, 16 MB.
  static const maxDrawnPixels = 4 << 20;

  final AppDatabase _db;
  final ImageStore _store;
  final PictureDecoder _decoder;
  final DroppedImages _dropped;
  final ClipboardImages _clipboard;
  final Uuid _uuid;
  final DateTime Function() _clock;

  /// Imports and cleanups run one at a time, so a cleanup never deletes a
  /// file whose import hasn't saved its record yet.
  Future<void> _busy = Future.value();

  /// Whether images from other apps are being dragged over this one, as
  /// that changes.
  Stream<bool> get imagesDraggedOver => _dropped.hovering;

  /// Images dropped on the app from other apps, as copies to keep with
  /// [importImage].
  Stream<ImageDrop> get imagesDropped => _dropped.drops;

  /// Lets images from other apps be dropped on this one: call with true to
  /// start taking them and false to stop. Drops are taken while any caller
  /// that started hasn't stopped, so a notebook closing as another opens
  /// doesn't stop them.
  Future<void> acceptDrops(bool accept) async {
    _dropTakers += accept ? 1 : -1;
    assert(_dropTakers >= 0, 'Stopped taking drops more often than started');
    if (_dropTakers == (accept ? 1 : 0)) await _dropped.accept(accept);
  }

  int _dropTakers = 0;

  /// A copy of the picture on the clipboard, to keep with [importImage];
  /// null if the clipboard holds none.
  Future<({String path, String name})?> clipboardImage() => _clipboard.read();

  /// Keeps a copy of the image file at [path], called [name] where it came
  /// from, for notebook [notebookId], and returns it. PNG and JPEG files
  /// are kept byte for byte, so see-through parts stay see-through; other
  /// formats, and PNG images over [maxKeptPixels], become PNG within it.
  /// Throws [ImageImportException] if the file isn't an image the device
  /// can show.
  Future<ImageFile> importImage(
    String notebookId,
    String path, {
    required String name,
  }) => _oneAtATime(() async {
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
    var format = formatOf(bytes);
    var kept = bytes;
    ({int width, int height}) size;
    try {
      size = await _decoder.sizeOf(bytes);
      if (format == null ||
          format == ImageFormat.png &&
              size.width * size.height > maxKeptPixels) {
        kept = await _decoder.toPng(bytes, maxPixels: maxKeptPixels);
        format = ImageFormat.png;
        size = await _decoder.sizeOf(kept);
      }
    } on ImageImportException {
      rethrow;
    } catch (error) {
      throw ImageImportException(error);
    }

    final id = _uuid.v7();
    final now = _clock();
    final row = ImageFileRow(
      id: id,
      notebookId: notebookId,
      name: _fileName(name, format),
      format: format,
      createdAt: now,
      updatedAt: now,
    );
    await _store.write(id, format, kept);
    try {
      await _db.into(_db.imageFiles).insert(row);
    } catch (_) {
      await _store.delete(id);
      rethrow;
    }
    return ImageFile(
      id: id,
      notebookId: notebookId,
      name: row.name,
      format: format,
      width: size.width,
      height: size.height,
    );
  });

  /// Where the kept files of images [fileIds] are, and their formats, such
  /// as to export them. Files no notebook has are left out.
  Future<Map<String, ({String path, ImageFormat format})>> filesOf(
    Set<String> fileIds,
  ) async {
    if (fileIds.isEmpty) return const {};
    final rows = await (_db.select(
      _db.imageFiles,
    )..where((row) => row.id.isIn(fileIds))).get();
    return {
      for (final row in rows)
        row.id: (
          path: await _store.pathOf(row.id, row.format),
          format: row.format,
        ),
    };
  }

  /// Image file [fileId], decoded to draw, with at most [maxPixels] pixels.
  Future<ui.Image> load(String fileId, {int maxPixels = maxDrawnPixels}) async {
    final row = await (_db.select(
      _db.imageFiles,
    )..where((file) => file.id.equals(fileId))).getSingle();
    return _decoder.decode(
      await _store.pathOf(fileId, row.format),
      maxPixels: maxPixels,
    );
  }

  /// Deletes the image files of notebook [notebookId] that none of its pages
  /// show any more, such as deleted images'. They're kept while the
  /// notebook is open, so undo can bring the images back; call this before
  /// it opens.
  Future<void> deleteUnused(String notebookId) => _oneAtATime(() async {
    final shown = _db.selectOnly(_db.pageImages)
      ..addColumns([_db.pageImages.imageFileId]);
    final unused =
        await (_db.select(_db.imageFiles)..where(
              (file) =>
                  file.notebookId.equals(notebookId) &
                  file.id.isNotInQuery(shown),
            ))
            .get();
    if (unused.isEmpty) return;
    final ids = [for (final row in unused) row.id];
    await (_db.delete(_db.imageFiles)..where((file) => file.id.isIn(ids))).go();
    for (final id in ids) {
      await _store.delete(id);
    }
  });

  /// Deletes kept image files that no notebook has, such as those of
  /// deleted notebooks.
  Future<void> deleteUnusedFiles() => _oneAtATime(() async {
    final kept = {
      for (final row in await _db.select(_db.imageFiles).get()) row.id,
    };
    for (final id in await _store.fileIds()) {
      if (!kept.contains(id)) await _store.delete(id);
    }
  });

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

  /// [name] with [format]'s extension, like `Screenshot.png`.
  static String _fileName(String name, ImageFormat format) {
    var base = p.basenameWithoutExtension(name).trim();
    if (base.isEmpty) base = 'Image';
    return '$base.${format.extension}';
  }

  Future<T> _oneAtATime<T>(Future<T> Function() task) {
    final result = _busy.then((_) => task());
    _busy = result.then<void>((_) {}, onError: (_) {});
    return result;
  }
}
