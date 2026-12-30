import 'dart:ui' as ui;

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../domain/models/image_drop.dart';
import '../../domain/models/page_image.dart';
import '../database/app_database.dart';
import '../database/kept_files.dart';
import '../services/phone_clipboard.dart';
import '../services/dropped_images.dart';
import '../services/image_store.dart';
import '../services/picture_decoder.dart';
import '../services/picture_files.dart';
import '../services/web_images.dart';

export '../services/picture_files.dart' show ImageImportException;
export '../services/web_images.dart' show WebImageException;

/// Keeps the images notebooks show: brings image files in, including ones
/// dropped from other apps, pasted, or from web pages, and finds them to
/// draw. Pages place
/// them through PageRepository.
class ImageRepository {
  ImageRepository(
    this._db,
    this._store, {
    this._decoder = const PictureDecoder(),
    DroppedImages? droppedImages,
    PhoneClipboard? phoneClipboard,
    WebImages? webImages,
    this._uuid = const Uuid(),
    DateTime Function()? clock,
  }) : _dropped = droppedImages ?? DroppedImages(),
       _clipboard = phoneClipboard ?? PhoneClipboard(),
       _web = webImages ?? WebImages(),
       _clock = clock ?? (() => DateTime.now().toUtc());

  /// The most pixels an image is drawn from, so a big photo doesn't fill
  /// the memory: about 4 million, 16 MB.
  static const maxDrawnPixels = 4 << 20;

  final AppDatabase _db;
  final ImageStore _store;
  final PictureDecoder _decoder;
  late final _pictures = PictureFiles(_decoder);
  final DroppedImages _dropped;
  final PhoneClipboard _clipboard;
  final WebImages _web;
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
  Future<({String path, String name})?> clipboardImage() =>
      _clipboard.readImage();

  /// A copy of the picture at [source] on the web page at [page], to keep
  /// with [importImage]. [source] is a web address, or the picture itself
  /// in a data: address; [userAgent] is the browser's. Throws
  /// [WebImageException] if it can't be downloaded or isn't a picture.
  Future<({String path, String name})> webImage(
    String source, {
    Uri? page,
    String? userAgent,
  }) async {
    final picture = await _web.download(
      source,
      page: page,
      userAgent: userAgent,
    );
    // It's shown before it's kept.
    if (await _pictures.isTooBig(picture.path)) {
      throw const WebImageException('Too big');
    }
    return picture;
  }

  /// Keeps a copy of the image file at [path], called [name] where it came
  /// from, for notebook [notebookId], and returns it. The pictures in PNG
  /// and JPEG files are kept as they are, so see-through parts stay
  /// see-through; other formats, and PNG images over
  /// [PictureFiles.maxKeptPixels], become PNG within it.
  /// Throws [ImageImportException] if the file isn't an image the device
  /// can show.
  Future<ImageFile> importImage(
    String notebookId,
    String path, {
    required String name,
  }) => _oneAtATime(
    () async => _keep(notebookId, await _pictures.read(path), name: name),
  );

  /// Keeps the picture a file's [bytes] hold for notebook [notebookId], as
  /// [importImage] keeps a file, and returns it. A picture from [sourceId],
  /// such as a sticker's or another notebook's, is kept once for each
  /// notebook: keeping it again returns the same file, and so does keeping
  /// one of the notebook's own.
  Future<ImageFile> importBytes(
    String notebookId,
    Uint8List bytes, {
    required String name,
    String? sourceId,
  }) => _oneAtATime(() async {
    final picture = await _pictures.keep(bytes);
    if (sourceId == null) return _keep(notebookId, picture, name: name);
    // The same for the same picture in the same notebook, on any device.
    final id = _uuid.v5(Namespace.url.value, 'lockinz:$notebookId/$sourceId');
    final kept =
        await (_db.select(_db.imageFiles)
              ..where(
                (file) =>
                    file.id.isIn([id, sourceId]) &
                    file.notebookId.equals(notebookId),
              )
              ..limit(1))
            .getSingleOrNull();
    if (kept == null) return _keep(notebookId, picture, name: name, id: id);
    return ImageFile(
      id: kept.id,
      notebookId: notebookId,
      name: kept.name,
      format: kept.format,
      width: picture.width,
      height: picture.height,
    );
  });

  /// The bytes of image file [fileId] as it's kept, with its name and
  /// format.
  Future<({Uint8List bytes, String name, ImageFormat format})> readFile(
    String fileId,
  ) async {
    final row = await (_db.select(
      _db.imageFiles,
    )..where((file) => file.id.equals(fileId))).getSingle();
    return (
      bytes: await _store.read(fileId, row.format),
      name: row.name,
      format: row.format,
    );
  }

  Future<ImageFile> _keep(
    String notebookId,
    KeptPicture picture, {
    required String name,
    String? id,
  }) async {
    final format = picture.format;
    id ??= _uuid.v7();
    final now = _clock();
    final row = ImageFileRow(
      id: id,
      notebookId: notebookId,
      name: _fileName(name, format),
      format: format,
      createdAt: now,
      updatedAt: now,
    );
    await _store.write(id, format, picture.bytes);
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
      width: picture.width,
      height: picture.height,
    );
  }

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

  /// The size in pixels of image file [fileId], the right way up.
  Future<({int width, int height})> sizeOf(String fileId) async =>
      _decoder.sizeOf((await readFile(fileId)).bytes);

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
    // Saved versions may still show them.
    final kept = await filesKeptForHistory(_db);
    final ids = [
      for (final row in unused)
        if (!kept.contains(row.id)) row.id,
    ];
    if (ids.isEmpty) return;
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
