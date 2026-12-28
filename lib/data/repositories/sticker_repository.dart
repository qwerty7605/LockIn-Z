import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../domain/models/page_image.dart';
import '../../domain/models/page_link.dart';
import '../../domain/models/page_table.dart';
import '../../domain/models/text_look.dart';
import '../../domain/models/sticker.dart';
import '../database/app_database.dart';
import '../services/phone_clipboard.dart';
import '../services/image_store.dart';
import '../services/picture_decoder.dart';
import '../services/picture_files.dart';

export '../services/picture_files.dart' show ImageImportException;

/// A picture to put in a new sticker: its file's bytes, as a notebook keeps
/// them, and where it goes in the sticker.
typedef NewStickerImage = ({
  Uint8List bytes,
  String name,
  ImageFormat format,
  double x,
  double y,
  double width,
  double height,
  ImageCrop crop,
  double rotation,
});

/// Keeps the user's sticker collection: stickers saved from what's selected
/// on a page, or from pictures. Their pictures' files are kept apart from
/// notebooks', so deleting a notebook leaves its stickers. The editor puts
/// copies of stickers on pages.
class StickerRepository {
  StickerRepository(
    this._db,
    this._store, {
    this._decoder = const PictureDecoder(),
    PhoneClipboard? phoneClipboard,
    this._uuid = const Uuid(),
    DateTime Function()? clock,
  }) : _clipboard = phoneClipboard ?? PhoneClipboard(),
       _clock = clock ?? (() => DateTime.now().toUtc());

  /// The most pixels a sticker's picture is shown from in the collection,
  /// where it's small.
  static const maxPreviewPixels = 256 * 256;

  /// The most page points across a sticker made from a picture starts at.
  static const maxPictureSize = 240.0;

  final AppDatabase _db;
  final ImageStore _store;
  final PictureDecoder _decoder;
  late final _pictures = PictureFiles(_decoder);
  final PhoneClipboard _clipboard;
  final Uuid _uuid;
  final DateTime Function() _clock;

  /// Saves and cleanups run one at a time, so a cleanup never deletes a
  /// file whose sticker isn't saved yet.
  Future<void> _busy = Future.value();

  /// The stickers, newest first.
  Future<List<Sticker>> stickers() async {
    final rows =
        await (_db.select(_db.stickers)..orderBy([
              (sticker) => OrderingTerm.desc(sticker.createdAt),
              (sticker) => OrderingTerm.desc(sticker.id),
            ]))
            .get();
    final ink = <String, List<StickerInk>>{};
    final strokes = _db.select(_db.stickerStrokes)
      ..orderBy([(stroke) => OrderingTerm.asc(stroke.position)]);
    for (final row in await strokes.get()) {
      (ink[row.stickerId] ??= []).add(
        StickerInk(
          tool: row.tool,
          color: row.color,
          width: row.width,
          points: row.points,
          pattern: row.pattern,
          roundEnds: row.roundEnds,
        ),
      );
    }
    final images = <String, List<StickerImage>>{};
    final pictures = _db.select(_db.stickerImages)
      ..orderBy([(image) => OrderingTerm.asc(image.position)]);
    for (final row in await pictures.get()) {
      (images[row.stickerId] ??= []).add(
        StickerImage(
          fileId: row.id,
          name: row.name,
          format: row.format,
          x: row.x,
          y: row.y,
          width: row.width,
          height: row.height,
          crop: ImageCrop(
            row.cropLeft,
            row.cropTop,
            row.cropRight,
            row.cropBottom,
          ),
          rotation: row.rotation,
        ),
      );
    }
    final texts = <String, List<StickerText>>{};
    final typed = _db.select(_db.stickerTexts)
      ..orderBy([(text) => OrderingTerm.asc(text.position)]);
    for (final row in await typed.get()) {
      (texts[row.stickerId] ??= []).add(
        StickerText(
          content: row.content,
          font: row.font,
          fontSize: row.fontSize,
          color: row.color,
          x: row.x,
          y: row.y,
          width: row.width,
          height: row.height,
          rotation: row.rotation,
          link: PageLink.parse(row.link),
          table: PageTable.parse(row.tableLook),
          look: TextLook.parse(row.look),
        ),
      );
    }
    return [
      for (final row in rows)
        Sticker(
          id: row.id,
          width: row.width,
          height: row.height,
          ink: ink[row.id] ?? const [],
          images: images[row.id] ?? const [],
          texts: texts[row.id] ?? const [],
          createdAt: row.createdAt,
        ),
    ];
  }

  /// Saves a sticker [width] by [height] page points of [ink] over [texts]
  /// over [images], keeping copies of the images' files, and returns it.
  Future<Sticker> addSticker({
    required double width,
    required double height,
    List<StickerInk> ink = const [],
    List<NewStickerImage> images = const [],
    List<StickerText> texts = const [],
  }) => _oneAtATime(() async {
    final kept = <StickerImage>[];
    try {
      for (final image in images) {
        final fileId = _uuid.v7();
        await _store.write(fileId, image.format, image.bytes);
        kept.add(
          StickerImage(
            fileId: fileId,
            name: image.name,
            format: image.format,
            x: image.x,
            y: image.y,
            width: image.width,
            height: image.height,
            crop: image.crop,
            rotation: image.rotation,
          ),
        );
      }
      return await _save(
        width: width,
        height: height,
        ink: ink,
        images: kept,
        texts: texts,
      );
    } catch (_) {
      for (final image in kept) {
        await _store.delete(image.fileId);
      }
      rethrow;
    }
  });

  /// A copy of the picture on the clipboard, to add with [addPicture]; null
  /// if the clipboard holds none.
  Future<({String path, String name})?> clipboardImage() =>
      _clipboard.readImage();

  /// Saves the picture in the file at [path], called [name] where it came
  /// from, as a sticker of its own, and returns it. It's [pointsPerPixel]
  /// page points to the picture's pixel, and at most [maxPictureSize]
  /// across. Throws [ImageImportException] if the file isn't a picture the
  /// device can show, or is too big.
  Future<Sticker> addPicture(
    String path, {
    required String name,
    required double pointsPerPixel,
  }) => _oneAtATime(() async {
    final picture = await _pictures.read(path);
    final fileId = _uuid.v7();
    final scale = math.min(
      pointsPerPixel,
      maxPictureSize / math.max(picture.width, picture.height),
    );
    final width = picture.width * scale;
    final height = picture.height * scale;
    await _store.write(fileId, picture.format, picture.bytes);
    try {
      return await _save(
        width: width,
        height: height,
        images: [
          StickerImage(
            fileId: fileId,
            name: _fileName(name, picture.format),
            format: picture.format,
            x: 0,
            y: 0,
            width: width,
            height: height,
          ),
        ],
      );
    } catch (_) {
      await _store.delete(fileId);
      rethrow;
    }
  });

  Future<Sticker> _save({
    required double width,
    required double height,
    List<StickerInk> ink = const [],
    List<StickerImage> images = const [],
    List<StickerText> texts = const [],
  }) async {
    final id = _uuid.v7();
    final now = _clock();
    await _db.batch((batch) {
      batch
        ..insert(
          _db.stickers,
          StickerRow(
            id: id,
            width: width,
            height: height,
            createdAt: now,
            updatedAt: now,
          ),
        )
        ..insertAll(_db.stickerStrokes, [
          for (final (position, stroke) in ink.indexed)
            StickerStrokeRow(
              id: _uuid.v7(),
              stickerId: id,
              position: position,
              tool: stroke.tool,
              color: stroke.color,
              width: stroke.width,
              points: stroke.points,
              pattern: stroke.pattern,
              roundEnds: stroke.roundEnds,
            ),
        ])
        ..insertAll(_db.stickerImages, [
          for (final (position, image) in images.indexed)
            StickerImageRow(
              id: image.fileId,
              stickerId: id,
              position: position,
              name: image.name,
              format: image.format,
              x: image.x,
              y: image.y,
              width: image.width,
              height: image.height,
              cropLeft: image.crop.left,
              cropTop: image.crop.top,
              cropRight: image.crop.right,
              cropBottom: image.crop.bottom,
              rotation: image.rotation,
            ),
        ])
        ..insertAll(_db.stickerTexts, [
          for (final (position, text) in texts.indexed)
            StickerTextRow(
              id: _uuid.v7(),
              stickerId: id,
              position: position,
              content: text.content,
              font: text.font,
              fontSize: text.fontSize,
              color: text.color,
              x: text.x,
              y: text.y,
              width: text.width,
              height: text.height,
              rotation: text.rotation,
              link: text.link?.toString(),
              tableLook: text.table?.toString(),
              look: text.look?.toString(),
            ),
        ]);
    });
    return Sticker(
      id: id,
      width: width,
      height: height,
      ink: ink,
      images: images,
      texts: texts,
      createdAt: now,
    );
  }

  /// The bytes of [image]'s file, such as to put it on a page.
  Future<Uint8List> readImage(StickerImage image) =>
      _store.read(image.fileId, image.format);

  /// Sticker picture [fileId], decoded small, to show in the collection.
  Future<ui.Image> load(String fileId) async {
    final row = await (_db.select(
      _db.stickerImages,
    )..where((image) => image.id.equals(fileId))).getSingle();
    return _decoder.decode(
      await _store.pathOf(fileId, row.format),
      maxPixels: maxPreviewPixels,
    );
  }

  /// Deletes sticker [id] and its pictures' files.
  Future<void> deleteSticker(String id) => _oneAtATime(() async {
    final images = await (_db.select(
      _db.stickerImages,
    )..where((image) => image.stickerId.equals(id))).get();
    await (_db.delete(
      _db.stickers,
    )..where((sticker) => sticker.id.equals(id))).go();
    for (final image in images) {
      await _store.delete(image.id);
    }
  });

  /// Deletes kept sticker files that no sticker has, such as those left
  /// when the app stopped while saving one.
  Future<void> deleteUnusedFiles() => _oneAtATime(() async {
    final kept = {
      for (final row in await _db.select(_db.stickerImages).get()) row.id,
    };
    for (final id in await _store.fileIds()) {
      if (!kept.contains(id)) await _store.delete(id);
    }
  });

  /// [name] with [format]'s extension, like `Screenshot.png`.
  static String _fileName(String name, ImageFormat format) {
    var base = p.basenameWithoutExtension(name).trim();
    if (base.isEmpty) base = 'Sticker';
    return '$base.${format.extension}';
  }

  Future<T> _oneAtATime<T>(Future<T> Function() task) {
    final result = _busy.then((_) => task());
    _busy = result.then<void>((_) {}, onError: (_) {});
    return result;
  }
}
