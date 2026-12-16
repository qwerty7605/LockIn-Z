import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../domain/models/notebook.dart';
import '../../domain/models/notebook_file.dart';
import '../../domain/models/notebook_page.dart';
import '../../domain/models/stroke.dart';
import '../database/app_database.dart';
import '../database/stroke_points_converter.dart';
import '../services/file_names.dart';
import '../services/notebook_archive.dart';
import '../services/opened_files.dart';
import '../services/pdf_store.dart';
import '../services/recording_store.dart';

/// Moves notebooks in and out of the app as notebook files, which the app
/// on another phone can open. Nothing is lost on the way: ink stays ink,
/// and PDFs and recordings are copied byte for byte.
///
/// A notebook file is a ZIP archive holding:
/// - `manifest.json`: `type` "lockinz"; `version`, the format the file is
///   written in; `minReaderVersion`, the oldest format an app must know to
///   read it; `createdAt`; and `notebooks`, each with its `id`, `title` and
///   `updatedAt`.
/// - `notebooks/<id>.json`: a notebook with its PDFs (`pdfFiles`), its
///   `pages` with their `strokes`, and its `recordings`. A stroke's `points`
///   are in the database's format (see [StrokePointsConverter]), in base64.
/// - `pdfs/<id>.pdf` and `recordings/<id>.m4a`: the files themselves.
///
/// Times are UTC ISO-8601 text, sizes are in PDF points, and colors are
/// 32-bit ARGB.
class NotebookFileRepository {
  NotebookFileRepository(
    this._db,
    this._pdfStore,
    this._recordingStore, {
    NotebookArchive? archive,
    OpenedFiles? openedFiles,
    this._uuid = const Uuid(),
    DateTime Function()? clock,
  }) : _archive = archive ?? NotebookArchive(),
       _openedFiles = openedFiles ?? OpenedFiles(),
       _clock = clock ?? (() => DateTime.now().toUtc());

  /// The format files are written in. Raise it when the format changes,
  /// and raise [minReaderVersion] to it too unless apps that know only
  /// older formats still read the new one correctly.
  static const version = 1;
  static const minReaderVersion = 1;

  static const _type = 'lockinz';
  static const _manifest = 'manifest.json';
  static const _points = StrokePointsConverter();

  // A notebook of ink takes a few megabytes; anything near these is no
  // notebook file.
  static const _maxManifestSize = 16 << 20;
  static const _maxNotebookSize = 512 << 20;

  final AppDatabase _db;
  final PdfStore _pdfStore;
  final RecordingStore _recordingStore;
  final NotebookArchive _archive;
  final OpenedFiles _openedFiles;
  final Uuid _uuid;
  final DateTime Function() _clock;

  /// Writes notebook [notebookId] to a notebook file named after it, in a
  /// folder the system may clear, and returns the file's path. Recordings
  /// that aren't finished are left out.
  Future<String> exportNotebook(String notebookId) async {
    final notebook = await (_db.select(
      _db.notebooks,
    )..where((row) => row.id.equals(notebookId))).getSingle();
    final files = <String, String>{};
    final data = await _notebookJson(notebook, files);
    final path = await _archive.newExportPath(
      fileNameFor(notebook.title, NotebookFile.extension),
    );
    await _archive.write(
      path,
      entries: {
        _manifest: _json({
          'type': _type,
          'version': version,
          'minReaderVersion': minReaderVersion,
          'createdAt': _time(_clock()),
          'notebooks': [
            {
              'id': notebook.id,
              'title': notebook.title,
              'updatedAt': _time(notebook.updatedAt),
            },
          ],
        }),
        _notebookEntry(notebook.id): data,
      },
      files: files,
    );
    return path;
  }

  /// [notebook] as JSON, with all that's in it. Adds the paths of its PDFs
  /// and recordings to [files].
  Future<Uint8List> _notebookJson(
    NotebookRow notebook,
    Map<String, String> files,
  ) async {
    final id = notebook.id;
    final pdfFiles =
        await (_db.select(_db.pdfFiles)
              ..where((row) => row.notebookId.equals(id))
              ..orderBy([(row) => OrderingTerm(expression: row.createdAt)]))
            .get();
    final pages =
        await (_db.select(_db.pages)
              ..where((row) => row.notebookId.equals(id))
              ..orderBy([(row) => OrderingTerm(expression: row.position)]))
            .get();
    final pageIds = _db.selectOnly(_db.pages)
      ..addColumns([_db.pages.id])
      ..where(_db.pages.notebookId.equals(id));
    final strokes =
        await (_db.select(_db.strokes)
              ..where((row) => row.pageId.isInQuery(pageIds))
              ..orderBy([(row) => OrderingTerm(expression: row.startedAt)]))
            .get();
    final finished =
        await (_db.select(_db.recordings)
              ..where(
                (row) => row.notebookId.equals(id) & row.durationMs.isNotNull(),
              )
              ..orderBy([(row) => OrderingTerm(expression: row.startedAt)]))
            .get();

    final keptPdfs = await _pdfStore.fileIds();
    for (final pdf in pdfFiles) {
      if (keptPdfs.contains(pdf.id)) {
        files['pdfs/${pdf.id}.pdf'] = await _pdfStore.pathOf(pdf.id);
      }
    }
    // A recording without its audio is of no use, unlike a PDF, which its
    // pages still point at.
    final keptAudio = await _recordingStore.fileIds();
    final recordings = [
      for (final recording in finished)
        if (keptAudio.contains(recording.id)) recording,
    ];
    for (final recording in recordings) {
      files['recordings/${recording.id}.m4a'] = await _recordingStore.pathOf(
        recording.id,
      );
    }

    final strokesByPage = <String, List<StrokeRow>>{};
    for (final stroke in strokes) {
      (strokesByPage[stroke.pageId] ??= []).add(stroke);
    }
    return _json({
      'id': id,
      'title': notebook.title,
      'createdAt': _time(notebook.createdAt),
      'updatedAt': _time(notebook.updatedAt),
      'pdfFiles': [
        for (final pdf in pdfFiles)
          {
            'id': pdf.id,
            'name': pdf.name,
            'pageCount': pdf.pageCount,
            'createdAt': _time(pdf.createdAt),
            'updatedAt': _time(pdf.updatedAt),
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
            'createdAt': _time(page.createdAt),
            'updatedAt': _time(page.updatedAt),
            'strokes': [
              for (final stroke
                  in strokesByPage[page.id] ?? const <StrokeRow>[])
                {
                  'id': stroke.id,
                  'tool': stroke.tool.name,
                  'color': stroke.color,
                  'width': stroke.width,
                  'points': base64Encode(_points.toSql(stroke.points)),
                  'startedAt': _time(stroke.startedAt),
                  'createdAt': _time(stroke.createdAt),
                  'updatedAt': _time(stroke.updatedAt),
                },
            ],
          },
      ],
      'recordings': [
        for (final recording in recordings)
          {
            'id': recording.id,
            'startedAt': _time(recording.startedAt),
            'durationMs': recording.durationMs,
            'createdAt': _time(recording.createdAt),
            'updatedAt': _time(recording.updatedAt),
          },
      ],
    });
  }

  /// Reads which notebooks the notebook file at [path] holds, and which of
  /// them are here already, to ask before importing it. Throws
  /// [NotebookFileException] if it can't be imported.
  Future<NotebookFileSummary> readSummary(String path) async {
    final manifest = await _readManifest(path);
    final here = await _notebooksHere({for (final entry in manifest) entry.id});
    return NotebookFileSummary([
      for (final entry in manifest)
        NotebookFileEntry(
          id: entry.id,
          title: entry.title,
          updatedAt: entry.updatedAt,
          existing: here[entry.id],
        ),
    ]);
  }

  /// Imports the notebooks in the notebook file at [path], and returns
  /// them. Those here already are replaced by the file's copies, or kept
  /// along with them, as [existing] says: a kept copy gets new IDs and a
  /// number after its title. Throws [NotebookFileException] if the file
  /// can't be imported, and then imports nothing. The PDFs and recordings
  /// of replaced notebooks are left for the other repositories' cleanups.
  Future<List<Notebook>> importFile(
    String path, {
    required ExistingNotebooks existing,
  }) async {
    final manifest = await _readManifest(path);
    final entries = await _readEntries(path, {
      for (final entry in manifest) _notebookEntry(entry.id),
    }, maxSize: _maxNotebookSize);
    final read = [
      for (final entry in manifest)
        _parse(
          () => _FileNotebook.read(
            entries[_notebookEntry(entry.id)] ??
                (throw FormatException('${entry.id} is missing')),
            entry.id,
          ),
        ),
    ];
    final here = await _notebooksHere({for (final entry in manifest) entry.id});
    final titles = {
      for (final row in await _db.select(_db.notebooks).get()) row.title,
    };
    final keepBoth = existing == ExistingNotebooks.keepBoth;
    final notebooks = [
      for (final notebook in read)
        if (keepBoth && here.containsKey(notebook.notebook.id))
          notebook.copy(
            newId: _uuid.v7,
            title: _copyTitle(notebook.notebook.title, titles),
          )
        else
          notebook,
    ];
    final replaced = keepBoth ? const <String>{} : here.keys.toSet();

    final staging = await _archive.newImportDirectory();
    try {
      // Kept files never change, so those here already stay.
      final keptPdfs = await _pdfStore.fileIds();
      final keptAudio = await _recordingStore.finishedIds();
      final pdfs = <String, String>{};
      final audio = <String, String>{};
      final files = <String, String>{};
      for (final notebook in notebooks) {
        for (final MapEntry(key: id, value: entry)
            in notebook.pdfEntries.entries) {
          if (keptPdfs.contains(id)) continue;
          files[pdfs[id] = p.join(staging, '$id.pdf')] = entry;
        }
        for (final MapEntry(key: id, value: entry)
            in notebook.audioEntries.entries) {
          if (keptAudio.contains(id)) continue;
          files[audio[id] = p.join(staging, '$id.m4a')] = entry;
        }
      }
      final Set<String> extracted;
      try {
        extracted = await _archive.extract(path, files);
      } on FormatException catch (error) {
        throw NotebookFileException(NotebookFileProblem.unreadable, error);
      }
      // A recording without its audio is of no use, unlike a PDF, which
      // its pages still point at.
      final noAudio = {
        for (final MapEntry(key: id, value: staged) in audio.entries)
          if (!extracted.contains(staged)) id,
      };

      await _db.transaction(() async {
        for (final id in replaced) {
          await (_db.delete(
            _db.notebooks,
          )..where((row) => row.id.equals(id))).go();
        }
        await _db.batch((batch) {
          for (final notebook in notebooks) {
            batch
              ..insert(_db.notebooks, notebook.notebook)
              ..insertAll(_db.pdfFiles, notebook.pdfFiles)
              ..insertAll(_db.pages, notebook.pages)
              ..insertAll(_db.strokes, notebook.strokes)
              ..insertAll(_db.recordings, [
                for (final recording in notebook.recordings)
                  if (!noAudio.contains(recording.id)) recording,
              ]);
          }
        });
      });
      // Only now, so a cleanup in between can't take them for leftovers.
      for (final MapEntry(key: id, value: staged) in pdfs.entries) {
        if (extracted.contains(staged)) await _pdfStore.moveIn(id, staged);
      }
      for (final MapEntry(key: id, value: staged) in audio.entries) {
        if (extracted.contains(staged)) {
          await _recordingStore.moveIn(id, staged);
        }
      }
    } finally {
      try {
        await _archive.deleteImportDirectory();
      } catch (error, stackTrace) {
        // The next import deletes it.
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'notebook files',
          ),
        );
      }
    }
    return [
      for (final notebook in notebooks)
        Notebook(
          id: notebook.notebook.id,
          title: notebook.notebook.title,
          createdAt: notebook.notebook.createdAt,
          updatedAt: notebook.notebook.updatedAt,
        ),
    ];
  }

  /// Fires when another app opens a file with this one while it runs. Take
  /// the file with [takeOpenedFile].
  Stream<void> get filesOpened => _openedFiles.opened;

  /// Copies the file another app opened with this one into the app, and
  /// returns it; null if there's none, or it was taken already.
  Future<OpenedFile?> takeOpenedFile() => _openedFiles.take();

  /// The notebooks the manifest of the notebook file at [path] lists.
  Future<List<({String id, String title, DateTime updatedAt})>> _readManifest(
    String path,
  ) async {
    final entries = await _readEntries(path, {
      _manifest,
    }, maxSize: _maxManifestSize);
    final bytes =
        entries[_manifest] ??
        (throw const NotebookFileException(
          NotebookFileProblem.unreadable,
          'No manifest',
        ));
    return _parse(() {
      final manifest = _Json.decode(bytes);
      if (manifest.string('type') != _type) {
        throw const FormatException('Not a notebook file');
      }
      final readable =
          manifest.integerOrNull('minReaderVersion') ??
          manifest.integer('version');
      if (readable > version) {
        throw NotebookFileException(
          NotebookFileProblem.tooNew,
          'Needs format $readable',
        );
      }
      final notebooks = [
        for (final notebook in manifest.objects('notebooks'))
          (
            id: notebook.id('id'),
            title: notebook.string('title'),
            updatedAt: notebook.time('updatedAt'),
          ),
      ];
      if ({for (final n in notebooks) n.id}.length != notebooks.length) {
        throw const FormatException('A notebook is listed twice');
      }
      return notebooks;
    });
  }

  Future<Map<String, Uint8List>> _readEntries(
    String path,
    Set<String> names, {
    required int maxSize,
  }) async {
    try {
      return await _archive.read(path, names, maxSize: maxSize);
    } on FormatException catch (error) {
      throw NotebookFileException(NotebookFileProblem.unreadable, error);
    }
  }

  Future<Map<String, Notebook>> _notebooksHere(Set<String> ids) async {
    if (ids.isEmpty) return {};
    final rows = await (_db.select(
      _db.notebooks,
    )..where((row) => row.id.isIn(ids))).get();
    return {
      for (final row in rows)
        row.id: Notebook(
          id: row.id,
          title: row.title,
          createdAt: row.createdAt,
          updatedAt: row.updatedAt,
        ),
    };
  }

  /// [title] with the first number after it, like "Biology (2)", that's
  /// not in [taken], which it's then added to.
  static String _copyTitle(String title, Set<String> taken) {
    for (var number = 2; ; number++) {
      final copy = '$title ($number)';
      if (taken.add(copy)) return copy;
    }
  }

  /// Runs [read] on what a notebook file holds, turning what isn't as
  /// expected into a [NotebookFileException].
  static T _parse<T>(T Function() read) {
    try {
      return read();
    } on NotebookFileException {
      rethrow;
    } on FormatException catch (error) {
      throw NotebookFileException(NotebookFileProblem.unreadable, error);
    } on ArgumentError catch (error) {
      // Such as an unknown paper or tool, or points with no bytes.
      throw NotebookFileException(NotebookFileProblem.unreadable, error);
    }
  }

  static String _notebookEntry(String id) => 'notebooks/$id.json';

  static Uint8List _json(Object value) => utf8.encode(jsonEncode(value));

  static String _time(DateTime time) => time.toUtc().toIso8601String();
}

/// A notebook read from a notebook file, ready to insert.
class _FileNotebook {
  _FileNotebook({
    required this.notebook,
    required this.pdfFiles,
    required this.pages,
    required this.strokes,
    required this.recordings,
    required this.pdfEntries,
    required this.audioEntries,
  });

  /// Reads notebook [id] from its entry in a notebook file. Throws
  /// [FormatException] or [ArgumentError] if it isn't one.
  factory _FileNotebook.read(Uint8List bytes, String id) {
    final json = _Json.decode(bytes);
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
    return _FileNotebook(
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
      pdfEntries: {for (final pdf in pdfFiles) pdf.id: 'pdfs/${pdf.id}.pdf'},
      audioEntries: {
        for (final recording in recordings)
          recording.id: 'recordings/${recording.id}.m4a',
      },
    );
  }

  final NotebookRow notebook;
  final List<PdfFileRow> pdfFiles;
  final List<PageRow> pages;
  final List<StrokeRow> strokes;
  final List<RecordingRow> recordings;

  /// The entries holding the PDFs' and the recordings' files, by ID.
  final Map<String, String> pdfEntries;
  final Map<String, String> audioEntries;

  /// This notebook with new IDs throughout, made by [newId], and [title].
  _FileNotebook copy({
    required String Function() newId,
    required String title,
  }) {
    final ids = <String, String>{};
    String renamed(String id) => ids[id] ??= newId();
    final copyId = renamed(notebook.id);
    return _FileNotebook(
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
      pdfEntries: {
        for (final MapEntry(:key, :value) in pdfEntries.entries)
          renamed(key): value,
      },
      audioEntries: {
        for (final MapEntry(:key, :value) in audioEntries.entries)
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

/// A JSON object from a notebook file. Its getters check each value and
/// throw [FormatException] for anything unexpected.
extension type const _Json(Map<String, Object?> _map) {
  static _Json decode(Uint8List bytes) =>
      switch (jsonDecode(utf8.decode(bytes))) {
        final Map<String, Object?> map => _Json(map),
        _ => throw const FormatException('Not a JSON object'),
      };

  T _value<T>(String key) => switch (_map[key]) {
    final T value => value,
    final other => throw FormatException('$key: $other'),
  };

  String string(String key) => _value<String>(key);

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

  List<_Json> objects(String key) => [
    for (final item in _value<List<Object?>>(key))
      switch (item) {
        final Map<String, Object?> map => _Json(map),
        _ => throw FormatException('$key: $item'),
      },
  ];

  static T _check<T>(String key, T value, bool Function(T value) valid) =>
      valid(value) ? value : throw FormatException('$key: $value');
}
