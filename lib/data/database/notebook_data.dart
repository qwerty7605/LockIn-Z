import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';

import '../../domain/models/notebook_page.dart';
import '../../domain/models/page_image.dart';
import '../../domain/models/stroke.dart';
import 'app_database.dart';
import 'stroke_points_converter.dart';

/// A notebook with all that's in it, as rows: what notebook files and
/// Google Drive backups hold, as JSON. NotebookFileRepository documents the
/// format.
class NotebookData {
  NotebookData({
    required this.notebook,
    required this.pdfFiles,
    required this.pages,
    required this.strokes,
    this.imageFiles = const [],
    this.pageImages = const [],
    this.pageTexts = const [],
    required this.recordings,
    this.summary,
    this.flashcards = const [],
    this.quiz,
    Map<String, String>? sourceIds,
  }) : sourceIds =
           sourceIds ??
           {
             for (final pdf in pdfFiles) pdf.id: pdf.id,
             for (final image in imageFiles) image.id: image.id,
             for (final recording in recordings) recording.id: recording.id,
           };

  /// Reads [notebook] from [db] with all that's in it. Of its recordings,
  /// only finished ones whose IDs are in [withAudio] are read: a recording
  /// without its audio is of no use, unlike a PDF, which its pages still
  /// point at. Of its image files, only those its pages show are read: the
  /// others are of deleted images, kept only for undo. It's all read as it
  /// was at one moment: a page added in between could leave its ink without
  /// its page, which couldn't be put back.
  static Future<NotebookData> read(
    AppDatabase db,
    NotebookRow notebook, {
    required Set<String> withAudio,
  }) => db.transaction(() => _read(db, notebook, withAudio: withAudio));

  static Future<NotebookData> _read(
    AppDatabase db,
    NotebookRow notebook, {
    required Set<String> withAudio,
  }) async {
    final id = notebook.id;
    final pdfFiles =
        await (db.select(db.pdfFiles)
              ..where((row) => row.notebookId.equals(id))
              ..orderBy([(row) => OrderingTerm(expression: row.createdAt)]))
            .get();
    final pages =
        await (db.select(db.pages)
              ..where((row) => row.notebookId.equals(id))
              ..orderBy([(row) => OrderingTerm(expression: row.position)]))
            .get();
    final pageIds = db.selectOnly(db.pages)
      ..addColumns([db.pages.id])
      ..where(db.pages.notebookId.equals(id));
    final strokes =
        await (db.select(db.strokes)
              ..where((row) => row.pageId.isInQuery(pageIds))
              ..orderBy([(row) => OrderingTerm(expression: row.startedAt)]))
            .get();
    final pageImages =
        await (db.select(db.pageImages)
              ..where((row) => row.pageId.isInQuery(pageIds))
              ..orderBy([
                (row) => OrderingTerm(expression: row.addedAt),
                (row) => OrderingTerm(expression: row.id),
              ]))
            .get();
    final pageTexts =
        await (db.select(db.pageTexts)
              ..where((row) => row.pageId.isInQuery(pageIds))
              ..orderBy([
                (row) => OrderingTerm(expression: row.addedAt),
                (row) => OrderingTerm(expression: row.id),
              ]))
            .get();
    final imageFiles = await shownImageFiles(db, id);
    final finished =
        await (db.select(db.recordings)
              ..where(
                (row) => row.notebookId.equals(id) & row.durationMs.isNotNull(),
              )
              ..orderBy([(row) => OrderingTerm(expression: row.startedAt)]))
            .get();

    final summary = await (db.select(
      db.summaries,
    )..where((row) => row.notebookId.equals(id))).getSingleOrNull();
    final flashcards =
        await (db.select(db.flashcards)
              ..where((row) => row.notebookId.equals(id))
              ..orderBy([
                (row) => OrderingTerm(expression: row.createdAt),
                (row) => OrderingTerm(expression: row.id),
              ]))
            .get();
    final quiz = await (db.select(
      db.quizzes,
    )..where((row) => row.notebookId.equals(id))).getSingleOrNull();

    return NotebookData(
      notebook: notebook,
      pdfFiles: pdfFiles,
      pages: pages,
      strokes: strokes,
      imageFiles: imageFiles,
      pageImages: pageImages,
      pageTexts: pageTexts,
      recordings: [
        for (final recording in finished)
          if (withAudio.contains(recording.id)) recording,
      ],
      summary: summary,
      flashcards: flashcards,
      quiz: quiz,
    );
  }

  /// The files of the images notebook [notebookId]'s pages show. Deleted
  /// images' files, kept only for undo, are left out.
  static Future<List<ImageFileRow>> shownImageFiles(
    AppDatabase db,
    String notebookId,
  ) {
    final pageIds = db.selectOnly(db.pages)
      ..addColumns([db.pages.id])
      ..where(db.pages.notebookId.equals(notebookId));
    final shown = db.selectOnly(db.pageImages)
      ..addColumns([db.pageImages.imageFileId])
      ..where(db.pageImages.pageId.isInQuery(pageIds));
    return (db.select(db.imageFiles)
          ..where((row) => row.id.isInQuery(shown))
          ..orderBy([
            (row) => OrderingTerm(expression: row.createdAt),
            (row) => OrderingTerm(expression: row.id),
          ]))
        .get();
  }

  /// Reads and checks notebook [id] from its JSON [bytes]. Throws
  /// [FormatException] or [ArgumentError] if they aren't one.
  factory NotebookData.fromJson(Uint8List bytes, String id) {
    final json = CheckedJson.decode(bytes);
    if (json.id('id') != id) throw const FormatException('Wrong notebook');
    final pdfFiles = [
      for (final pdf in json.objects('pdfFiles'))
        PdfFileRow(
          id: pdf.id('id'),
          notebookId: id,
          name: pdf.string('name'),
          pageCount: pdf.count('pageCount'),
          createdAt: pdf.time('createdAt'),
          updatedAt: pdf.time('updatedAt'),
        ),
    ];
    final pageCounts = {for (final pdf in pdfFiles) pdf.id: pdf.pageCount};
    // Files written before images were added have none.
    final imageFiles = [
      for (final image in json.objectsOrNone('imageFiles'))
        ImageFileRow(
          id: image.id('id'),
          notebookId: id,
          name: image.string('name'),
          format: _byName(ImageFormat.values, image.string('format')),
          createdAt: image.time('createdAt'),
          updatedAt: image.time('updatedAt'),
        ),
    ];
    final imageFileIds = {for (final image in imageFiles) image.id};
    final pages = <PageRow>[];
    final strokes = <StrokeRow>[];
    final pageImages = <PageImageRow>[];
    final pageTexts = <PageTextRow>[];
    // Pages are numbered by their order, whatever gaps the file has.
    final pageObjects = json.objects('pages')
      ..sort((a, b) => a.integer('position').compareTo(b.integer('position')));
    for (final (position, page) in pageObjects.indexed) {
      final pageId = page.id('id');
      final pdfFileId = page.idOrNull('pdfFileId');
      int? pdfPageIndex;
      if (pdfFileId != null) {
        pdfPageIndex = page.count('pdfPageIndex');
        if (pdfPageIndex >= (pageCounts[pdfFileId] ?? 0)) {
          throw FormatException('Page $pageId shows no PDF page');
        }
      }
      pages.add(
        PageRow(
          id: pageId,
          notebookId: id,
          position: position,
          paper: _byName(PaperStyle.values, page.string('paper')),
          paperSpacing: page.sizeOrNull('paperSpacing'),
          paperColor: page.colorOrNull('paperColor'),
          paperLineColor: page.colorOrNull('paperLineColor'),
          paperTemplate: page.stringOrNull('paperTemplate'),
          bookmark: page.stringOrNull('bookmark'),
          width: page.size('width'),
          height: page.size('height'),
          pdfFileId: pdfFileId,
          pdfPageIndex: pdfPageIndex,
          createdAt: page.time('createdAt'),
          updatedAt: page.time('updatedAt'),
        ),
      );
      for (final stroke in page.objects('strokes')) {
        strokes.add(
          StrokeRow(
            id: stroke.id('id'),
            pageId: pageId,
            tool: _byName(StrokeTool.values, stroke.string('tool')),
            color: stroke.color('color'),
            width: stroke.size('width'),
            points: const StrokePointsConverter().fromSql(
              base64Decode(stroke.string('points')),
            ),
            pattern: stroke.stringOrNull('pattern'),
            roundEnds: stroke.fraction('roundEnds'),
            startedAt: stroke.time('startedAt'),
            createdAt: stroke.time('createdAt'),
            updatedAt: stroke.time('updatedAt'),
          ),
        );
      }
      for (final image in page.objectsOrNone('images')) {
        final imageId = image.id('id');
        final fileId = image.id('imageFileId');
        if (!imageFileIds.contains(fileId)) {
          throw FormatException('Image $imageId has no file');
        }
        // Images shown whole have none.
        final crop = image.crop('crop');
        pageImages.add(
          PageImageRow(
            id: imageId,
            pageId: pageId,
            imageFileId: fileId,
            x: image.number('x'),
            y: image.number('y'),
            width: image.size('width'),
            height: image.size('height'),
            cropLeft: crop.left,
            cropTop: crop.top,
            cropRight: crop.right,
            cropBottom: crop.bottom,
            // Images not turned have none.
            rotation: image.angle('rotation'),
            addedAt: image.time('addedAt'),
            createdAt: image.time('createdAt'),
            updatedAt: image.time('updatedAt'),
          ),
        );
      }
      // Files written before text was added have none.
      for (final text in page.objectsOrNone('texts')) {
        pageTexts.add(
          PageTextRow(
            id: text.id('id'),
            pageId: pageId,
            content: text.string('content'),
            font: text.stringOrNull('font'),
            fontSize: text.size('fontSize'),
            color: text.color('color'),
            x: text.number('x'),
            y: text.number('y'),
            width: text.size('width'),
            height: text.size('height'),
            // Text not turned has none.
            rotation: text.angle('rotation'),
            addedAt: text.time('addedAt'),
            createdAt: text.time('createdAt'),
            updatedAt: text.time('updatedAt'),
          ),
        );
      }
    }
    final recordings = [
      for (final recording in json.objects('recordings'))
        RecordingRow(
          id: recording.id('id'),
          notebookId: id,
          startedAt: recording.time('startedAt'),
          durationMs: recording.countOrNull('durationMs'),
          createdAt: recording.time('createdAt'),
          updatedAt: recording.time('updatedAt'),
        ),
    ];
    // Files written before study tools have none of what they make.
    final summary = json.objectOrNull('summary');
    final quiz = json.objectOrNull('quiz');
    return NotebookData(
      notebook: NotebookRow(
        id: id,
        title: json.string('title'),
        createdAt: json.time('createdAt'),
        updatedAt: json.time('updatedAt'),
      ),
      summary: summary == null
          ? null
          : SummaryRow(
              notebookId: id,
              content: jsonEncode(summary.list('sections')),
              createdAt: summary.time('createdAt'),
            ),
      flashcards: [
        for (final card in json.objectsOrNone('flashcards'))
          FlashcardRow(
            id: card.id('id'),
            notebookId: id,
            front: card.string('front'),
            back: card.string('back'),
            due: card.time('due'),
            schedule: switch (card.objectOrNull('schedule')) {
              final schedule? => jsonEncode(schedule.map),
              null => null,
            },
            createdAt: card.time('createdAt'),
            updatedAt: card.time('updatedAt'),
          ),
      ],
      quiz: quiz == null
          ? null
          : QuizRow(
              notebookId: id,
              questions: jsonEncode(quiz.list('questions')),
              lastScore: quiz.countOrNull('lastScore'),
              createdAt: quiz.time('createdAt'),
            ),
      pdfFiles: pdfFiles,
      pages: pages,
      strokes: strokes,
      imageFiles: imageFiles,
      pageImages: pageImages,
      pageTexts: pageTexts,
      recordings: recordings,
    );
  }

  final NotebookRow notebook;
  final List<PdfFileRow> pdfFiles;
  final List<PageRow> pages;
  final List<StrokeRow> strokes;

  /// The files of the images on its pages.
  final List<ImageFileRow> imageFiles;

  /// The images on its pages, with their places.
  final List<PageImageRow> pageImages;

  /// The typed text on its pages.
  final List<PageTextRow> pageTexts;
  final List<RecordingRow> recordings;

  /// What the AI made from its notes, and the flashcards' review schedule.
  final SummaryRow? summary;
  final List<FlashcardRow> flashcards;
  final QuizRow? quiz;

  /// The ID each PDF, image file and recording has where it came from, by
  /// its ID here: they differ in copies.
  final Map<String, String> sourceIds;

  /// As JSON.
  Uint8List toJson() {
    final id = notebook.id;
    final strokesByPage = <String, List<StrokeRow>>{};
    for (final stroke in strokes) {
      (strokesByPage[stroke.pageId] ??= []).add(stroke);
    }
    final imagesByPage = <String, List<PageImageRow>>{};
    for (final image in pageImages) {
      (imagesByPage[image.pageId] ??= []).add(image);
    }
    final textsByPage = <String, List<PageTextRow>>{};
    for (final text in pageTexts) {
      (textsByPage[text.pageId] ??= []).add(text);
    }
    return utf8.encode(
      jsonEncode({
        'id': id,
        'title': notebook.title,
        'createdAt': jsonTime(notebook.createdAt),
        'updatedAt': jsonTime(notebook.updatedAt),
        'pdfFiles': [
          for (final pdf in pdfFiles)
            {
              'id': pdf.id,
              'name': pdf.name,
              'pageCount': pdf.pageCount,
              'createdAt': jsonTime(pdf.createdAt),
              'updatedAt': jsonTime(pdf.updatedAt),
            },
        ],
        'imageFiles': [
          for (final image in imageFiles)
            {
              'id': image.id,
              'name': image.name,
              'format': image.format.name,
              'createdAt': jsonTime(image.createdAt),
              'updatedAt': jsonTime(image.updatedAt),
            },
        ],
        'pages': [
          for (final page in pages)
            {
              'id': page.id,
              'position': page.position,
              'paper': page.paper.name,
              'paperSpacing': ?page.paperSpacing,
              'paperColor': ?page.paperColor,
              'paperLineColor': ?page.paperLineColor,
              'paperTemplate': ?page.paperTemplate,
              'bookmark': ?page.bookmark,
              'width': page.width,
              'height': page.height,
              'pdfFileId': page.pdfFileId,
              'pdfPageIndex': page.pdfPageIndex,
              'createdAt': jsonTime(page.createdAt),
              'updatedAt': jsonTime(page.updatedAt),
              'strokes': [
                for (final stroke
                    in strokesByPage[page.id] ?? const <StrokeRow>[])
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
                    'startedAt': jsonTime(stroke.startedAt),
                    'createdAt': jsonTime(stroke.createdAt),
                    'updatedAt': jsonTime(stroke.updatedAt),
                  },
              ],
              'images': [
                for (final image
                    in imagesByPage[page.id] ?? const <PageImageRow>[])
                  {
                    'id': image.id,
                    'imageFileId': image.imageFileId,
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
                    'addedAt': jsonTime(image.addedAt),
                    'createdAt': jsonTime(image.createdAt),
                    'updatedAt': jsonTime(image.updatedAt),
                  },
              ],
              'texts': [
                for (final text
                    in textsByPage[page.id] ?? const <PageTextRow>[])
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
                    'addedAt': jsonTime(text.addedAt),
                    'createdAt': jsonTime(text.createdAt),
                    'updatedAt': jsonTime(text.updatedAt),
                  },
              ],
            },
        ],
        'recordings': [
          for (final recording in recordings)
            {
              'id': recording.id,
              'startedAt': jsonTime(recording.startedAt),
              'durationMs': recording.durationMs,
              'createdAt': jsonTime(recording.createdAt),
              'updatedAt': jsonTime(recording.updatedAt),
            },
        ],
        if (summary case final summary?)
          'summary': {
            'sections': jsonDecode(summary.content),
            'createdAt': jsonTime(summary.createdAt),
          },
        'flashcards': [
          for (final card in flashcards)
            {
              'id': card.id,
              'front': card.front,
              'back': card.back,
              'due': jsonTime(card.due),
              'schedule': card.schedule == null
                  ? null
                  : jsonDecode(card.schedule!),
              'createdAt': jsonTime(card.createdAt),
              'updatedAt': jsonTime(card.updatedAt),
            },
        ],
        if (quiz case final quiz?)
          'quiz': {
            'questions': jsonDecode(quiz.questions),
            'lastScore': quiz.lastScore,
            'createdAt': jsonTime(quiz.createdAt),
          },
      }),
    );
  }

  /// Saves this notebook in [db], with only the recordings whose audio is
  /// in [withAudio]: a recording without its audio is of no use, unlike a
  /// PDF, which its pages still point at.
  Future<void> insert(AppDatabase db, {required Set<String> withAudio}) =>
      db.batch((batch) {
        batch
          ..insert(db.notebooks, notebook)
          ..insertAll(db.pdfFiles, pdfFiles)
          ..insertAll(db.pages, pages)
          ..insertAll(db.strokes, strokes)
          ..insertAll(db.imageFiles, imageFiles)
          ..insertAll(db.pageImages, pageImages)
          ..insertAll(db.pageTexts, pageTexts)
          ..insertAll(db.recordings, [
            for (final recording in recordings)
              if (withAudio.contains(recording.id)) recording,
          ])
          ..insertAll(db.summaries, [?summary])
          ..insertAll(db.flashcards, flashcards)
          ..insertAll(db.quizzes, [?quiz]);
      });

  /// [title] with the first number after it, like "Biology (2)", that's
  /// not in [taken], which it's then added to. For a kept copy's title.
  static String copyTitle(String title, Set<String> taken) {
    for (var number = 2; ; number++) {
      final copy = '$title ($number)';
      if (taken.add(copy)) return copy;
    }
  }

  /// This notebook with new IDs throughout, made by [newId], and [title].
  NotebookData copy({required String Function() newId, required String title}) {
    final ids = <String, String>{};
    String renamed(String id) => ids[id] ??= newId();
    final copyId = renamed(notebook.id);
    return NotebookData(
      notebook: notebook.copyWith(id: copyId, title: title),
      pdfFiles: [
        for (final pdf in pdfFiles)
          pdf.copyWith(id: renamed(pdf.id), notebookId: copyId),
      ],
      pages: [
        for (final page in pages)
          page.copyWith(
            id: renamed(page.id),
            notebookId: copyId,
            pdfFileId: Value(switch (page.pdfFileId) {
              final pdfFileId? => renamed(pdfFileId),
              null => null,
            }),
          ),
      ],
      strokes: [
        for (final stroke in strokes)
          stroke.copyWith(
            id: renamed(stroke.id),
            pageId: renamed(stroke.pageId),
          ),
      ],
      imageFiles: [
        for (final image in imageFiles)
          image.copyWith(id: renamed(image.id), notebookId: copyId),
      ],
      pageImages: [
        for (final image in pageImages)
          image.copyWith(
            id: renamed(image.id),
            pageId: renamed(image.pageId),
            imageFileId: renamed(image.imageFileId),
          ),
      ],
      pageTexts: [
        for (final text in pageTexts)
          text.copyWith(id: renamed(text.id), pageId: renamed(text.pageId)),
      ],
      recordings: [
        for (final recording in recordings)
          recording.copyWith(id: renamed(recording.id), notebookId: copyId),
      ],
      summary: summary?.copyWith(notebookId: copyId),
      flashcards: [
        for (final card in flashcards)
          card.copyWith(id: renamed(card.id), notebookId: copyId),
      ],
      quiz: quiz?.copyWith(notebookId: copyId),
      sourceIds: {
        for (final MapEntry(:key, :value) in sourceIds.entries)
          renamed(key): value,
      },
    );
  }

  static ImageCrop _cropOf(PageImageRow image) => ImageCrop(
    image.cropLeft,
    image.cropTop,
    image.cropRight,
    image.cropBottom,
  );

  static T _byName<T extends Enum>(List<T> values, String name) =>
      values.asNameMap()[name] ?? (throw FormatException('Unknown: $name'));
}

/// IDs are also file names, so only UUIDs as the app makes them pass.
final _uuidPattern = RegExp(
  r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
);

/// A JSON object from a notebook file or a backup. Its getters check each
/// value and throw [FormatException] for anything unexpected.
extension type const CheckedJson(Map<String, Object?> _map) {
  static CheckedJson decode(Uint8List bytes) =>
      switch (jsonDecode(utf8.decode(bytes))) {
        final Map<String, Object?> map => CheckedJson(map),
        _ => throw const FormatException('Not a JSON object'),
      };

  T _value<T>(String key) => switch (_map[key]) {
    final T value => value,
    final other => throw FormatException('$key: $other'),
  };

  String string(String key) => _value<String>(key);

  String? stringOrNull(String key) => _value<String?>(key);

  int integer(String key) => _value<int>(key);

  int? integerOrNull(String key) => _value<int?>(key);

  /// An integer of 0 or more.
  int count(String key) => _check(key, integer(key), (value) => value >= 0);

  int? countOrNull(String key) => _map[key] == null ? null : count(key);

  double? sizeOrNull(String key) => _map[key] == null ? null : size(key);

  int? colorOrNull(String key) => _map[key] == null ? null : color(key);

  /// A number from 0 to 1; 0 if it's missing.
  double fraction(String key) => _map[key] == null
      ? 0
      : _check(
          key,
          _value<num>(key).toDouble(),
          (value) => value >= 0 && value <= 1,
        );

  /// A finite number above 0.
  double size(String key) => _check(
    key,
    _value<num>(key).toDouble(),
    (value) => value > 0 && value.isFinite,
  );

  /// A 32-bit ARGB color.
  int color(String key) =>
      _check(key, integer(key), (value) => value >= 0 && value <= 0xFFFFFFFF);

  DateTime time(String key) => DateTime.parse(string(key)).toUtc();

  String id(String key) =>
      _check(key, string(key), (value) => _uuidPattern.hasMatch(value));

  String? idOrNull(String key) => _map[key] == null ? null : id(key);

  /// A finite number.
  double number(String key) =>
      _check(key, _value<num>(key).toDouble(), (value) => value.isFinite);

  /// The part of a picture an image shows: its left, top, right and bottom
  /// as shares of the whole picture, or all of it if [key] is missing.
  ImageCrop crop(String key) {
    if (_map[key] == null) return ImageCrop.whole;
    final sides = [
      for (final side in _value<List<Object?>>(key))
        switch (side) {
          final num side when side.isFinite => side.toDouble(),
          _ => throw FormatException('$key: $side'),
        },
    ];
    return switch (sides) {
      [final left, final top, final right, final bottom]
          when 0 <= left &&
              left < right &&
              right <= 1 &&
              0 <= top &&
              top < bottom &&
              bottom <= 1 =>
        ImageCrop(left, top, right, bottom),
      _ => throw FormatException('$key: $sides'),
    };
  }

  /// How far an image is turned clockwise, in radians, from 0 up to a full
  /// turn: 0 if [key] is missing.
  double angle(String key) => _map[key] == null
      ? 0
      : _check(
          key,
          _value<num>(key).toDouble(),
          (value) => value >= 0 && value < 2 * math.pi,
        );

  /// The text listed at [key], or none if it's missing.
  List<String> stringsOrNone(String key) => [
    if (_map[key] != null)
      for (final item in _value<List<Object?>>(key))
        switch (item) {
          final String text => text,
          _ => throw FormatException('$key: $item'),
        },
  ];

  /// This object's values, to keep as they are.
  Map<String, Object?> get map => _map;

  /// The list at [key], as it is.
  List<Object?> list(String key) => _value<List<Object?>>(key);

  /// The object at [key], or null if it's missing.
  CheckedJson? objectOrNull(String key) => switch (_map[key]) {
    null => null,
    final Map<String, Object?> map => CheckedJson(map),
    final other => throw FormatException('$key: $other'),
  };

  /// The objects listed at [key], or none if it's missing.
  List<CheckedJson> objectsOrNone(String key) =>
      _map[key] == null ? const [] : objects(key);

  List<CheckedJson> objects(String key) => [
    for (final item in _value<List<Object?>>(key))
      switch (item) {
        final Map<String, Object?> map => CheckedJson(map),
        _ => throw FormatException('$key: $item'),
      },
  ];

  static T _check<T>(String key, T value, bool Function(T value) valid) =>
      valid(value) ? value : throw FormatException('$key: $value');
}

/// [time] as notebook files and backups write it: UTC ISO-8601 text.
String jsonTime(DateTime time) => time.toUtc().toIso8601String();
