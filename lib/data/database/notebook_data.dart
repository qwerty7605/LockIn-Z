import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/models/notebook_page.dart';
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
    required this.recordings,
    Map<String, String>? sourceIds,
  }) : sourceIds =
           sourceIds ??
           {
             for (final pdf in pdfFiles) pdf.id: pdf.id,
             for (final recording in recordings) recording.id: recording.id,
           };

  /// Reads [notebook] from [db] with all that's in it. Of its recordings,
  /// only finished ones whose IDs are in [withAudio] are read: a recording
  /// without its audio is of no use, unlike a PDF, which its pages still
  /// point at.
  static Future<NotebookData> read(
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
    final finished =
        await (db.select(db.recordings)
              ..where(
                (row) => row.notebookId.equals(id) & row.durationMs.isNotNull(),
              )
              ..orderBy([(row) => OrderingTerm(expression: row.startedAt)]))
            .get();

    return NotebookData(
      notebook: notebook,
      pdfFiles: pdfFiles,
      pages: pages,
      strokes: strokes,
      recordings: [
        for (final recording in finished)
          if (withAudio.contains(recording.id)) recording,
      ],
    );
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
    final pages = <PageRow>[];
    final strokes = <StrokeRow>[];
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
            startedAt: stroke.time('startedAt'),
            createdAt: stroke.time('createdAt'),
            updatedAt: stroke.time('updatedAt'),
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
    return NotebookData(
      notebook: NotebookRow(
        id: id,
        title: json.string('title'),
        createdAt: json.time('createdAt'),
        updatedAt: json.time('updatedAt'),
      ),
      pdfFiles: pdfFiles,
      pages: pages,
      strokes: strokes,
      recordings: recordings,
    );
  }

  final NotebookRow notebook;
  final List<PdfFileRow> pdfFiles;
  final List<PageRow> pages;
  final List<StrokeRow> strokes;
  final List<RecordingRow> recordings;

  /// The ID each PDF and recording has where it came from, by its ID here:
  /// they differ in copies.
  final Map<String, String> sourceIds;

  /// As JSON.
  Uint8List toJson() {
    final id = notebook.id;
    final strokesByPage = <String, List<StrokeRow>>{};
    for (final stroke in strokes) {
      (strokesByPage[stroke.pageId] ??= []).add(stroke);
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
        'pages': [
          for (final page in pages)
            {
              'id': page.id,
              'position': page.position,
              'paper': page.paper.name,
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
                    'startedAt': jsonTime(stroke.startedAt),
                    'createdAt': jsonTime(stroke.createdAt),
                    'updatedAt': jsonTime(stroke.updatedAt),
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
          ..insertAll(db.recordings, [
            for (final recording in recordings)
              if (withAudio.contains(recording.id)) recording,
          ]);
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
      recordings: [
        for (final recording in recordings)
          recording.copyWith(id: renamed(recording.id), notebookId: copyId),
      ],
      sourceIds: {
        for (final MapEntry(:key, :value) in sourceIds.entries)
          renamed(key): value,
      },
    );
  }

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
