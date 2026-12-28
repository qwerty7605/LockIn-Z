import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/models/outside_values.dart';
import '../../domain/models/page_image.dart';
import '../../domain/models/page_link.dart';
import '../../domain/models/page_table.dart';
import '../../domain/models/text_look.dart';
import '../../domain/models/stroke.dart';
import 'app_database.dart';
import 'notebook_data.dart';
import 'stroke_points_converter.dart';

/// The sticker collection as rows: what backup files and Google Drive
/// backups hold of it, as JSON. NotebookFileRepository documents the
/// format. Stickers never change once saved, so two with the same ID are
/// the same.
class StickerData {
  const StickerData({
    this.stickers = const [],
    this.strokes = const [],
    this.images = const [],
    this.texts = const [],
  });

  /// Oldest first.
  final List<StickerRow> stickers;

  /// By sticker, in drawing order.
  final List<StickerStrokeRow> strokes;

  /// By sticker, bottom first. Each one's ID is its file's.
  final List<StickerImageRow> images;

  /// By sticker, bottom first.
  final List<StickerTextRow> texts;

  bool get isEmpty => stickers.isEmpty;

  /// The IDs of the stickers.
  Set<String> get ids => {for (final sticker in stickers) sticker.id};

  /// Every sticker in [db].
  static Future<StickerData> read(AppDatabase db) async => StickerData(
    stickers:
        await (db.select(db.stickers)..orderBy([
              (row) => OrderingTerm(expression: row.createdAt),
              (row) => OrderingTerm(expression: row.id),
            ]))
            .get(),
    strokes:
        await (db.select(db.stickerStrokes)..orderBy([
              (row) => OrderingTerm(expression: row.stickerId),
              (row) => OrderingTerm(expression: row.position),
            ]))
            .get(),
    images:
        await (db.select(db.stickerImages)..orderBy([
              (row) => OrderingTerm(expression: row.stickerId),
              (row) => OrderingTerm(expression: row.position),
            ]))
            .get(),
    texts:
        await (db.select(db.stickerTexts)..orderBy([
              (row) => OrderingTerm(expression: row.stickerId),
              (row) => OrderingTerm(expression: row.position),
            ]))
            .get(),
  );

  /// Reads and checks stickers as [toJson] writes them. Throws
  /// [FormatException] if they aren't as expected.
  factory StickerData.fromJson(Uint8List bytes) {
    final json = CheckedJson.decode(bytes);
    final stickers = <StickerRow>[];
    final strokes = <StickerStrokeRow>[];
    final images = <StickerImageRow>[];
    final texts = <StickerTextRow>[];
    for (final sticker in json.objects('stickers')) {
      final id = sticker.id('id');
      stickers.add(
        StickerRow(
          id: id,
          width: sticker.size('width'),
          height: sticker.size('height'),
          createdAt: sticker.time('createdAt'),
          updatedAt: sticker.time('updatedAt'),
        ),
      );
      for (final (position, stroke) in sticker.objects('strokes').indexed) {
        strokes.add(
          StickerStrokeRow(
            id: stroke.id('id'),
            stickerId: id,
            position: position,
            tool: _byName(StrokeTool.values, stroke.string('tool')),
            color: stroke.color('color'),
            width: stroke.size('width', thickestInk),
            points: const StrokePointsConverter().fromSql(
              stroke.bytes('points'),
            ),
            pattern: stroke.nameOrNull('pattern'),
            roundEnds: stroke.fraction('roundEnds'),
          ),
        );
      }
      for (final (position, image) in sticker.objects('images').indexed) {
        // Pictures shown whole have none.
        final crop = image.crop('crop');
        images.add(
          StickerImageRow(
            id: image.id('id'),
            stickerId: id,
            position: position,
            name: image.name('name'),
            format: _byName(ImageFormat.values, image.string('format')),
            x: image.place('x'),
            y: image.place('y'),
            width: image.size('width'),
            height: image.size('height'),
            cropLeft: crop.left,
            cropTop: crop.top,
            cropRight: crop.right,
            cropBottom: crop.bottom,
            // Images not turned have none.
            rotation: image.angle('rotation'),
          ),
        );
      }
      // Stickers without text, or from before it, have none.
      for (final (position, text) in sticker.objectsOrNone('texts').indexed) {
        texts.add(
          StickerTextRow(
            id: text.id('id'),
            stickerId: id,
            position: position,
            content: text.text('content'),
            font: text.nameOrNull('font'),
            fontSize: text.size('fontSize', thickestInk),
            color: text.color('color'),
            x: text.place('x'),
            y: text.place('y'),
            width: text.size('width'),
            height: text.size('height'),
            rotation: text.angle('rotation'),
            link: PageLink.parse(text.stringOrNull('link'))?.toString(),
            tableLook: PageTable.parse(text.stringOrNull('table'))?.toString(),
            look: TextLook.parse(text.stringOrNull('look'))?.toString(),
          ),
        );
      }
    }
    final ids = [
      for (final sticker in stickers) sticker.id,
      for (final stroke in strokes) stroke.id,
      for (final image in images) image.id,
      for (final text in texts) text.id,
    ];
    if (ids.toSet().length != ids.length) {
      throw const FormatException('An ID is used twice');
    }
    return StickerData(
      stickers: stickers,
      strokes: strokes,
      images: images,
      texts: texts,
    );
  }

  Uint8List toJson() {
    final strokesOf = <String, List<StickerStrokeRow>>{};
    for (final stroke in strokes) {
      (strokesOf[stroke.stickerId] ??= []).add(stroke);
    }
    final imagesOf = <String, List<StickerImageRow>>{};
    for (final image in images) {
      (imagesOf[image.stickerId] ??= []).add(image);
    }
    final textsOf = <String, List<StickerTextRow>>{};
    for (final text in texts) {
      (textsOf[text.stickerId] ??= []).add(text);
    }
    return utf8.encode(
      jsonEncode({
        'stickers': [
          for (final sticker in stickers)
            {
              'id': sticker.id,
              'width': sticker.width,
              'height': sticker.height,
              'createdAt': jsonTime(sticker.createdAt),
              'updatedAt': jsonTime(sticker.updatedAt),
              'strokes': [
                for (final stroke
                    in strokesOf[sticker.id] ?? const <StickerStrokeRow>[])
                  {
                    'id': stroke.id,
                    'tool': stroke.tool.name,
                    'color': stroke.color,
                    'width': stroke.width,
                    'points': base64Encode(
                      const StrokePointsConverter().toSql(stroke.points),
                    ),
                    'pattern': ?stroke.pattern,
                    if (stroke.roundEnds > 0) 'roundEnds': stroke.roundEnds,
                  },
              ],
              'images': [
                for (final image
                    in imagesOf[sticker.id] ?? const <StickerImageRow>[])
                  {
                    'id': image.id,
                    'name': image.name,
                    'format': image.format.name,
                    'x': image.x,
                    'y': image.y,
                    'width': image.width,
                    'height': image.height,
                    if (!_cropOf(image).isWhole)
                      'crop': [
                        image.cropLeft,
                        image.cropTop,
                        image.cropRight,
                        image.cropBottom,
                      ],
                    if (image.rotation != 0) 'rotation': image.rotation,
                  },
              ],
              if (textsOf[sticker.id] case final texts?)
                'texts': [
                  for (final text in texts)
                    {
                      'id': text.id,
                      'content': text.content,
                      'font': ?text.font,
                      'fontSize': text.fontSize,
                      'color': text.color,
                      'x': text.x,
                      'y': text.y,
                      'width': text.width,
                      'height': text.height,
                      if (text.rotation != 0) 'rotation': text.rotation,
                      'link': ?text.link,
                      'table': ?text.tableLook,
                      'look': ?text.look,
                    },
                ],
            },
        ],
      }),
    );
  }

  /// These stickers, with only those whose IDs [keep] accepts.
  StickerData where(bool Function(String stickerId) keep) => StickerData(
    stickers: [
      for (final sticker in stickers)
        if (keep(sticker.id)) sticker,
    ],
    strokes: [
      for (final stroke in strokes)
        if (keep(stroke.stickerId)) stroke,
    ],
    images: [
      for (final image in images)
        if (keep(image.stickerId)) image,
    ],
    texts: [
      for (final text in texts)
        if (keep(text.stickerId)) text,
    ],
  );

  /// These stickers and [other]'s, oldest first.
  StickerData plus(StickerData other) => StickerData(
    stickers: [...stickers, ...other.stickers]
      ..sort((a, b) {
        final byTime = a.createdAt.compareTo(b.createdAt);
        return byTime != 0 ? byTime : a.id.compareTo(b.id);
      }),
    strokes: [...strokes, ...other.strokes],
    images: [...images, ...other.images],
    texts: [...texts, ...other.texts],
  );

  /// Saves in [db] those of these stickers it doesn't have, and returns
  /// them.
  Future<StickerData> insertNew(AppDatabase db) async {
    final here = {for (final row in await db.select(db.stickers).get()) row.id};
    final added = where((id) => !here.contains(id));
    if (added.isEmpty) return added;
    await db.batch((batch) {
      batch
        ..insertAll(db.stickers, added.stickers)
        ..insertAll(db.stickerStrokes, added.strokes)
        ..insertAll(db.stickerImages, added.images)
        ..insertAll(db.stickerTexts, added.texts);
    });
    return added;
  }

  static ImageCrop _cropOf(StickerImageRow image) => ImageCrop(
    image.cropLeft,
    image.cropTop,
    image.cropRight,
    image.cropBottom,
  );

  static T _byName<T extends Enum>(List<T> values, String name) =>
      values.asNameMap()[name] ?? (throw FormatException('Unknown: $name'));
}
