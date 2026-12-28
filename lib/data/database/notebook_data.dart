import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';

import '../../domain/models/notebook_page.dart';
import '../../domain/models/outside_text.dart';
import '../../domain/models/outside_values.dart';
import '../../domain/models/page_image.dart';
import '../../domain/models/page_link.dart';
import '../../domain/models/page_table.dart';
import '../../domain/models/text_look.dart';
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
    this.imageFiles = const [],
    required this.pages,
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

  /// Reads [notebook] from [db] with all that's in it, or with its pages
  /// empty unless [withContent]. Of its recordings, only finished ones
  /// whose IDs are in [withAudio] are read: a recording without its audio is
  /// of no use, unlike a PDF, which its pages still point at. Of its image
  /// files, only those its pages show are read: the others are of deleted
  /// images, kept only for undo. It's all read as it was at one moment: a
  /// page added in between could leave its ink without its page, which
  /// couldn't be put back.
  static Future<NotebookData> read(
    AppDatabase db,
    NotebookRow notebook, {
    required Set<String> withAudio,
    bool withContent = true,
  }) => db.transaction(() async {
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
      imageFiles: await shownImageFiles(db, id),
      pages: [
        for (final page in pages)
          withContent ? await PageData._of(db, page) : PageData(page),
      ],
      recordings: [
        for (final recording in finished)
          if (withAudio.contains(recording.id)) recording,
      ],
      summary: summary,
      flashcards: flashcards,
      quiz: quiz,
    );
  });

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
    final notebook = NotebookData.withoutPages(json, id);
    return notebook.copyWith(
      pages: [
        for (final (position, page) in pagesIn(json).indexed)
          PageData.fromJson(page, notebook: notebook, position: position),
      ],
    );
  }

  /// The pages of the notebook in [json], in order, for
  /// [PageData.fromJson]. They're numbered by that order, whatever gaps the
  /// file has.
  static List<CheckedJson> pagesIn(CheckedJson json) => json.objects('pages')
    ..sort((a, b) => a.integer('position').compareTo(b.integer('position')));

  /// Reads and checks notebook [id] from [json], with no pages.
  factory NotebookData.withoutPages(CheckedJson json, String id) {
    if (json.id('id') != id) throw const FormatException('Wrong notebook');
    final pdfFiles = [
      for (final pdf in json.objects('pdfFiles'))
        PdfFileRow(
          id: pdf.id('id'),
          notebookId: id,
          name: pdf.name('name'),
          pageCount: pdf.count('pageCount'),
          createdAt: pdf.time('createdAt'),
          updatedAt: pdf.time('updatedAt'),
        ),
    ];
    // Files written before images were added have none.
    final imageFiles = [
      for (final image in json.objectsOrNone('imageFiles'))
        ImageFileRow(
          id: image.id('id'),
          notebookId: id,
          name: image.name('name'),
          format: _byName(ImageFormat.values, image.string('format')),
          createdAt: image.time('createdAt'),
          updatedAt: image.time('updatedAt'),
        ),
    ];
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
        title: json.name('title'),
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
            front: card.text('front'),
            back: card.text('back'),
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
      imageFiles: imageFiles,
      pages: const [],
      recordings: recordings,
    );
  }

  final NotebookRow notebook;
  final List<PdfFileRow> pdfFiles;

  /// The files of the images on its pages.
  final List<ImageFileRow> imageFiles;

  /// Its pages, in order, with all that's on them.
  final List<PageData> pages;
  final List<RecordingRow> recordings;

  /// What the AI made from its notes, and the flashcards' review schedule.
  final SummaryRow? summary;
  final List<FlashcardRow> flashcards;
  final QuizRow? quiz;

  /// The ID each PDF, image file and recording has where it came from, by
  /// its ID here: they differ in copies.
  final Map<String, String> sourceIds;

  /// This notebook with another row or other pages.
  NotebookData copyWith({NotebookRow? notebook, List<PageData>? pages}) =>
      NotebookData(
        notebook: notebook ?? this.notebook,
        pdfFiles: pdfFiles,
        imageFiles: imageFiles,
        pages: pages ?? this.pages,
        recordings: recordings,
        summary: summary,
        flashcards: flashcards,
        quiz: quiz,
        sourceIds: sourceIds,
      );

  /// As JSON.
  Uint8List toJson() => _encode({
    ..._withoutPages,
    'pages': [
      for (final (position, page) in pages.indexed)
        page._toMap(position: position),
    ],
  });

  /// All but its pages as JSON, for [NotebookData.withoutPages].
  Uint8List toJsonWithoutPages() => _encode(_withoutPages);

  /// The same as [toJson], in pieces: what's on each of [pages] is read with
  /// [readPage] when its turn comes, so only one is in memory at a time. A
  /// page gone by then is left out.
  Stream<Uint8List> toJsonInPieces(
    Future<PageData?> Function(String id) readPage,
  ) async* {
    final rest = toJsonWithoutPages();
    // Its last brace comes after the pages.
    yield Uint8List.sublistView(rest, 0, rest.length - 1);
    yield utf8.encode(',"pages":[');
    var isFirst = true;
    for (final (position, PageData(:row)) in pages.indexed) {
      final page = await readPage(row.id);
      if (page == null) continue;
      if (!isFirst) yield utf8.encode(',');
      isFirst = false;
      yield page.toJson(position: position);
    }
    yield utf8.encode(']}');
  }

  static Uint8List _encode(Map<String, Object?> json) =>
      utf8.encode(jsonEncode(json));

  Map<String, Object?> get _withoutPages => {
    'id': notebook.id,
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
          'schedule': card.schedule == null ? null : jsonDecode(card.schedule!),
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
  };

  /// Saves this notebook in [db], with only the recordings whose audio is
  /// in [withAudio]: a recording without its audio is of no use, unlike a
  /// PDF, which its pages still point at.
  Future<void> insert(AppDatabase db, {required Set<String> withAudio}) =>
      db.batch((batch) {
        batch
          ..insert(db.notebooks, notebook)
          ..insertAll(db.pdfFiles, pdfFiles)
          ..insertAll(db.imageFiles, imageFiles);
        for (final page in pages) {
          page._insertWith(batch, db);
        }
        _insertRest(batch, db, withAudio);
      });

  void _insertRest(Batch batch, AppDatabase db, Set<String> withAudio) => batch
    ..insertAll(db.recordings, [
      for (final recording in recordings)
        if (withAudio.contains(recording.id)) recording,
    ])
    ..insertAll(db.summaries, [?summary])
    ..insertAll(db.flashcards, flashcards)
    ..insertAll(db.quizzes, [?quiz]);

  /// Makes the notebook in [db] what this is, but leaves its pages to
  /// [replacePages], which finds the files they show there already. What
  /// could be undone goes, as it was done to other pages. Belongs in a
  /// transaction.
  Future<void> replace(
    AppDatabase db, {
    required Set<String> withAudio,
    required Future<void> Function() replacePages,
  }) async {
    final id = notebook.id;
    await db.update(db.notebooks).replace(notebook);
    // Files never change, so those there already stay.
    await db.batch(
      (batch) => batch
        ..insertAll(db.pdfFiles, pdfFiles, mode: InsertMode.insertOrIgnore)
        ..insertAll(db.imageFiles, imageFiles, mode: InsertMode.insertOrIgnore),
    );
    await replacePages();
    await db.batch(
      (batch) => batch
        ..deleteWhere(
          db.pdfFiles,
          (row) =>
              row.notebookId.equals(id) &
              row.id.isNotIn([for (final pdf in pdfFiles) pdf.id]),
        )
        ..deleteWhere(
          db.imageFiles,
          (row) =>
              row.notebookId.equals(id) &
              row.id.isNotIn([for (final image in imageFiles) image.id]),
        )
        ..deleteWhere(db.recordings, (row) => row.notebookId.equals(id))
        ..deleteWhere(db.summaries, (row) => row.notebookId.equals(id))
        ..deleteWhere(db.flashcards, (row) => row.notebookId.equals(id))
        ..deleteWhere(db.quizzes, (row) => row.notebookId.equals(id))
        ..deleteWhere(db.undoHistories, (row) => row.notebookId.equals(id)),
    );
    await db.batch((batch) => _insertRest(batch, db, withAudio));
  }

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
    final copyId = newId();
    // Files' new IDs, by those they have here.
    final fileIds = {for (final id in sourceIds.keys) id: newId()};
    final pageIds = {for (final page in pages) page.row.id: newId()};
    return NotebookData(
      notebook: notebook.copyWith(id: copyId, title: title),
      pdfFiles: [
        for (final pdf in pdfFiles)
          pdf.copyWith(id: fileIds[pdf.id], notebookId: copyId),
      ],
      imageFiles: [
        for (final image in imageFiles)
          image.copyWith(id: fileIds[image.id], notebookId: copyId),
      ],
      pages: [
        for (final page in pages)
          page.copy(
            newId: newId,
            notebookId: copyId,
            fileIds: fileIds,
            pageIds: pageIds,
          ),
      ],
      recordings: [
        for (final recording in recordings)
          recording.copyWith(id: fileIds[recording.id], notebookId: copyId),
      ],
      summary: summary?.copyWith(notebookId: copyId),
      flashcards: [
        for (final card in flashcards)
          card.copyWith(id: newId(), notebookId: copyId),
      ],
      quiz: quiz?.copyWith(notebookId: copyId),
      sourceIds: {
        for (final MapEntry(key: id, value: source) in sourceIds.entries)
          fileIds[id]!: source,
      },
    );
  }
}

T _byName<T extends Enum>(List<T> values, String name) =>
    values.asNameMap()[name] ?? (throw FormatException('Unknown: $name'));

/// A page with all that's on it, as rows.
class PageData {
  const PageData(
    this.row, {
    this.strokes = const [],
    this.images = const [],
    this.texts = const [],
  });

  /// Reads the page with [id] and all that's on it from [db], as they are
  /// at one moment. Null if it's gone.
  static Future<PageData?> read(AppDatabase db, String id) =>
      db.transaction(() async {
        final row = await (db.select(
          db.pages,
        )..where((page) => page.id.equals(id))).getSingleOrNull();
        return row == null ? null : _of(db, row);
      });

  static Future<PageData> _of(AppDatabase db, PageRow row) async => PageData(
    row,
    strokes:
        await (db.select(db.strokes)
              ..where((stroke) => stroke.pageId.equals(row.id))
              ..orderBy([
                (stroke) => OrderingTerm(expression: stroke.startedAt),
              ]))
            .get(),
    images:
        await (db.select(db.pageImages)
              ..where((image) => image.pageId.equals(row.id))
              ..orderBy([
                (image) => OrderingTerm(expression: image.addedAt),
                (image) => OrderingTerm(expression: image.id),
              ]))
            .get(),
    texts:
        await (db.select(db.pageTexts)
              ..where((text) => text.pageId.equals(row.id))
              ..orderBy([
                (text) => OrderingTerm(expression: text.addedAt),
                (text) => OrderingTerm(expression: text.id),
              ]))
            .get(),
  );

  /// Reads and checks the page of [notebook] in [json], whose place there is
  /// [position]. Throws [FormatException] or [ArgumentError] if it isn't
  /// one.
  factory PageData.fromJson(
    CheckedJson json, {
    required NotebookData notebook,
    required int position,
  }) {
    final id = json.id('id');
    final pdfFileId = json.idOrNull('pdfFileId');
    int? pdfPageIndex;
    if (pdfFileId != null) {
      pdfPageIndex = json.count('pdfPageIndex');
      final pdf = notebook.pdfFiles.where((pdf) => pdf.id == pdfFileId);
      if (pdf.isEmpty || pdfPageIndex >= pdf.first.pageCount) {
        throw FormatException('Page $id shows no PDF page');
      }
    }
    final (:width, :height) = safePageSize(
      json.size('width', double.maxFinite),
      json.size('height', double.maxFinite),
    );
    return PageData(
      PageRow(
        id: id,
        notebookId: notebook.notebook.id,
        position: position,
        paper: _byName(PaperStyle.values, json.string('paper')),
        paperSpacing: json.sizeOrNull('paperSpacing'),
        paperColor: json.colorOrNull('paperColor'),
        paperLineColor: json.colorOrNull('paperLineColor'),
        paperTemplate: json.stringOrNull('paperTemplate'),
        bookmark: json.nameOrNull('bookmark'),
        width: width,
        height: height,
        pdfFileId: pdfFileId,
        pdfPageIndex: pdfPageIndex,
        createdAt: json.time('createdAt'),
        updatedAt: json.time('updatedAt'),
      ),
      strokes: [
        for (final stroke in json.objects('strokes'))
          StrokeRow(
            id: stroke.id('id'),
            pageId: id,
            tool: _byName(StrokeTool.values, stroke.string('tool')),
            color: stroke.color('color'),
            width: stroke.size('width', thickestInk),
            points: const StrokePointsConverter().fromSql(
              stroke.bytes('points'),
            ),
            pattern: stroke.nameOrNull('pattern'),
            roundEnds: stroke.fraction('roundEnds'),
            startedAt: stroke.time('startedAt'),
            createdAt: stroke.time('createdAt'),
            updatedAt: stroke.time('updatedAt'),
          ),
      ],
      // Files written before images were added have none.
      images: [
        for (final image in json.objectsOrNone('images'))
          _imageFromJson(image, id, notebook),
      ],
      // Files written before text was added have none.
      texts: [
        for (final text in json.objectsOrNone('texts'))
          PageTextRow(
            id: text.id('id'),
            pageId: id,
            content: text.text('content'),
            font: text.nameOrNull('font'),
            fontSize: text.size('fontSize', thickestInk),
            color: text.color('color'),
            x: text.place('x'),
            y: text.place('y'),
            width: text.size('width'),
            height: text.size('height'),
            // Text not turned has none.
            rotation: text.angle('rotation'),
            // Only links have one.
            link: PageLink.parse(text.stringOrNull('link'))?.toString(),
            tableLook: PageTable.parse(text.stringOrNull('table'))?.toString(),
            look: TextLook.parse(text.stringOrNull('look'))?.toString(),
            addedAt: text.time('addedAt'),
            createdAt: text.time('createdAt'),
            updatedAt: text.time('updatedAt'),
          ),
      ],
    );
  }

  static PageImageRow _imageFromJson(
    CheckedJson json,
    String pageId,
    NotebookData notebook,
  ) {
    final id = json.id('id');
    final fileId = json.id('imageFileId');
    if (!notebook.imageFiles.any((file) => file.id == fileId)) {
      throw FormatException('Image $id has no file');
    }
    // Images shown whole have none.
    final crop = json.crop('crop');
    return PageImageRow(
      id: id,
      pageId: pageId,
      imageFileId: fileId,
      x: json.place('x'),
      y: json.place('y'),
      width: json.size('width'),
      height: json.size('height'),
      cropLeft: crop.left,
      cropTop: crop.top,
      cropRight: crop.right,
      cropBottom: crop.bottom,
      // Images not turned have none.
      rotation: json.angle('rotation'),
      addedAt: json.time('addedAt'),
      createdAt: json.time('createdAt'),
      updatedAt: json.time('updatedAt'),
    );
  }

  final PageRow row;

  /// Its ink, in the order it was drawn.
  final List<StrokeRow> strokes;

  /// The images on it, with their places, bottom first.
  final List<PageImageRow> images;

  /// The typed text on it, bottom first.
  final List<PageTextRow> texts;

  /// Saves this page in [db], where its notebook is already.
  Future<void> insert(AppDatabase db) =>
      db.batch((batch) => _insertWith(batch, db));

  void _insertWith(Batch batch, AppDatabase db) => batch
    ..insert(db.pages, row)
    ..insertAll(db.strokes, strokes)
    ..insertAll(db.pageImages, images)
    ..insertAll(db.pageTexts, texts);

  /// This page with new IDs, made by [newId], for notebook [notebookId],
  /// where the files it shows have the IDs [fileIds] gives by their own, and
  /// the pages, with this one, the IDs [pageIds] gives.
  PageData copy({
    required String Function() newId,
    required String notebookId,
    required Map<String, String> fileIds,
    required Map<String, String> pageIds,
  }) {
    final id = pageIds[row.id]!;
    return PageData(
      row.copyWith(
        id: id,
        notebookId: notebookId,
        pdfFileId: Value(fileIds[row.pdfFileId]),
      ),
      strokes: [
        for (final stroke in strokes) stroke.copyWith(id: newId(), pageId: id),
      ],
      images: [
        for (final image in images)
          image.copyWith(
            id: newId(),
            pageId: id,
            imageFileId: fileIds[image.imageFileId],
          ),
      ],
      texts: [
        for (final text in texts)
          text.copyWith(
            id: newId(),
            pageId: id,
            link: Value(
              PageLink.parse(text.link)
                  ?.inCopy(
                    from: row.notebookId,
                    to: notebookId,
                    pageIds: pageIds,
                  )
                  .toString(),
            ),
          ),
      ],
    );
  }

  /// As JSON, with its place in the notebook if [position] says it: that can
  /// change without the page changing.
  Uint8List toJson({int? position}) =>
      NotebookData._encode(_toMap(position: position));

  Map<String, Object?> _toMap({int? position}) => {
    'id': row.id,
    'position': ?position,
    'paper': row.paper.name,
    'paperSpacing': ?row.paperSpacing,
    'paperColor': ?row.paperColor,
    'paperLineColor': ?row.paperLineColor,
    'paperTemplate': ?row.paperTemplate,
    'bookmark': ?row.bookmark,
    'width': row.width,
    'height': row.height,
    'pdfFileId': row.pdfFileId,
    'pdfPageIndex': row.pdfPageIndex,
    'createdAt': jsonTime(row.createdAt),
    'updatedAt': jsonTime(row.updatedAt),
    'strokes': [
      for (final stroke in strokes)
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
      for (final image in images)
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
          'addedAt': jsonTime(text.addedAt),
          'createdAt': jsonTime(text.createdAt),
          'updatedAt': jsonTime(text.updatedAt),
        },
    ],
  };

  static ImageCrop _cropOf(PageImageRow image) => ImageCrop(
    image.cropLeft,
    image.cropTop,
    image.cropRight,
    image.cropBottom,
  );
}

/// A JSON object from a notebook file or a backup. Its getters check each
/// value and throw [FormatException] for anything unexpected. Values the
/// app can't show come out as the nearest it can.
extension type const CheckedJson(Map<String, Object?> _map) {
  static CheckedJson decode(Uint8List bytes) =>
      switch (jsonDecode(utf8.decode(bytes))) {
        final Map<String, Object?> map => CheckedJson(map),
        _ => throw const FormatException('Not a JSON object'),
      };

  T _value<T>(String key) => switch (_map[key]) {
    final T value => value,
    final other => throw FormatException('$key is a ${other.runtimeType}'),
  };

  String string(String key) => wellFormed(_value<String>(key));

  String? stringOrNull(String key) => switch (_value<String?>(key)) {
    final text? => wellFormed(text),
    null => null,
  };

  /// Bytes, written in base64.
  Uint8List bytes(String key) => base64Decode(_value<String>(key));

  /// A short text, such as a title.
  String name(String key) => firstPart(string(key), longestName);

  String? nameOrNull(String key) => _map[key] == null ? null : name(key);

  /// A long text, to lay out on a page.
  String text(String key) => breakable(string(key));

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

  /// A finite number above 0, and no more than [most].
  double size(String key, [double most = farthestPlace]) => safeSize(
    _check(
      key,
      _value<num>(key).toDouble(),
      (value) => value > 0 && value.isFinite,
    ),
    most,
  );

  /// A 32-bit ARGB color.
  int color(String key) =>
      _check(key, integer(key), (value) => value >= 0 && value <= 0xFFFFFFFF);

  DateTime time(String key) => safeTime(DateTime.parse(string(key)).toUtc());

  String id(String key) => _check(key, string(key), isId);

  String? idOrNull(String key) => _map[key] == null ? null : id(key);

  /// How far across or down a page something is.
  double place(String key) => safePlace(
    _check(key, _value<num>(key).toDouble(), (value) => value.isFinite),
  );

  /// The part of a picture an image shows: its left, top, right and bottom
  /// as shares of the whole picture, or all of it if [key] is missing.
  ImageCrop crop(String key) {
    if (_map[key] == null) return ImageCrop.whole;
    final sides = [
      for (final side in _value<List<Object?>>(key))
        switch (side) {
          final num side when side.isFinite => side.toDouble(),
          _ => throw FormatException('$key: not a number'),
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
          final String text => wellFormed(text),
          _ => throw FormatException('$key: not text'),
        },
  ];

  /// This object's values, to keep; see [safeJson].
  Map<String, Object?> get map => safeJson(_map)! as Map<String, Object?>;

  /// The list at [key], to keep; see [safeJson].
  List<Object?> list(String key) =>
      safeJson(_value<List<Object?>>(key))! as List<Object?>;

  /// The object at [key], or null if it's missing.
  CheckedJson? objectOrNull(String key) => switch (_map[key]) {
    null => null,
    final Map<String, Object?> map => CheckedJson(map),
    _ => throw FormatException('$key: not an object'),
  };

  /// The objects listed at [key], or none if it's missing.
  List<CheckedJson> objectsOrNone(String key) =>
      _map[key] == null ? const [] : objects(key);

  List<CheckedJson> objects(String key) => [
    for (final item in _value<List<Object?>>(key))
      switch (item) {
        final Map<String, Object?> map => CheckedJson(map),
        _ => throw FormatException('$key: not an object'),
      },
  ];

  static T _check<T>(String key, T value, bool Function(T value) valid) =>
      valid(value) ? value : throw FormatException('$key: $value');
}

/// [time] as notebook files and backups write it: UTC ISO-8601 text.
String jsonTime(DateTime time) => time.toUtc().toIso8601String();
