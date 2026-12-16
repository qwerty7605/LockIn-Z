import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/models/notebook_file.dart';
import '../database/app_database.dart';
import '../database/stroke_points_converter.dart';
import '../services/file_names.dart';
import '../services/notebook_archive.dart';
import '../services/pdf_store.dart';
import '../services/recording_store.dart';

/// Moves notebooks out of the app as notebook files, which the app on
/// another phone can open. Nothing is lost on the way: ink stays ink, and
/// PDFs and recordings are copied byte for byte.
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
    DateTime Function()? clock,
  }) : _archive = archive ?? NotebookArchive(),
       _clock = clock ?? (() => DateTime.now().toUtc());

  /// The format files are written in. Raise it when the format changes,
  /// and raise [minReaderVersion] to it too unless apps that know only
  /// older formats still read the new one correctly.
  static const version = 1;
  static const minReaderVersion = 1;

  static const _type = 'lockinz';
  static const _points = StrokePointsConverter();

  final AppDatabase _db;
  final PdfStore _pdfStore;
  final RecordingStore _recordingStore;
  final NotebookArchive _archive;
  final DateTime Function() _clock;

  /// Writes notebook [notebookId] to a notebook file named after it, in a
  /// folder the system may clear, and returns the file's path. Recordings
  /// that aren't finished are left out.
  Future<String> exportNotebook(String notebookId) async {
    final notebook = await (_db.select(
      _db.notebooks,
    )..where((row) => row.id.equals(notebookId))).getSingle();
    final files = <String, String>{};
    final data = await _notebookEntry(notebook, files);
    final path = await _archive.newExportPath(
      fileNameFor(notebook.title, NotebookFile.extension),
    );
    await _archive.write(
      path,
      entries: {
        'manifest.json': _json({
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
        'notebooks/${notebook.id}.json': data,
      },
      files: files,
    );
    return path;
  }

  /// [notebook] as JSON, with all that's in it. Adds the paths of its PDFs
  /// and recordings to [files].
  Future<Uint8List> _notebookEntry(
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

  static Uint8List _json(Object value) => utf8.encode(jsonEncode(value));

  static String _time(DateTime time) => time.toUtc().toIso8601String();
}
