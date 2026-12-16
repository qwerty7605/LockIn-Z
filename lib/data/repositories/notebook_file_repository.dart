import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../domain/models/notebook.dart';
import '../../domain/models/notebook_file.dart';
import '../database/app_database.dart';
import '../database/notebook_data.dart';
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
/// - `settings.json`, in backups only: the settings that belong to the user
///   rather than to the device, as SettingsRepository keeps them.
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
  static const _settings = 'settings.json';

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
    return _export([
      notebook,
    ], fileNameFor(notebook.title, NotebookFile.extension));
  }

  /// Writes every notebook and [settings] to a backup file named after
  /// today, such as `Lock In Z backup 2026-12-16.lockinz`, in a folder the
  /// system may clear, and returns its path.
  Future<String> exportEverything({
    required Map<String, Object?> settings,
  }) async {
    final notebooks =
        await (_db.select(_db.notebooks)..orderBy([
              (row) => OrderingTerm(expression: row.createdAt),
              (row) => OrderingTerm(expression: row.id),
            ]))
            .get();
    final today = _clock().toLocal();
    String two(int number) => '$number'.padLeft(2, '0');
    return _export(
      notebooks,
      'Lock In Z backup ${today.year}-${two(today.month)}-${two(today.day)}'
      '.${NotebookFile.extension}',
      settings: settings,
    );
  }

  /// The settings a backup file at [path] holds, to restore; null if it
  /// holds none. Throws [NotebookFileException] if it can't be read.
  Future<Map<String, Object?>?> readSettings(String path) async {
    final entries = await _readEntries(path, {
      _settings,
    }, maxSize: _maxManifestSize);
    final bytes = entries[_settings];
    if (bytes == null) return null;
    return _parse(
      () => switch (jsonDecode(utf8.decode(bytes))) {
        final Map<String, Object?> settings => settings,
        _ => throw const FormatException('Settings aren\'t an object'),
      },
    );
  }

  Future<String> _export(
    List<NotebookRow> notebooks,
    String fileName, {
    Map<String, Object?>? settings,
  }) async {
    final path = await _archive.newExportPath(fileName);
    final files = <String, String>{};
    final staged = <String, String>{};
    try {
      for (final notebook in notebooks) {
        // Each notebook waits on disk, so only one is in memory at a time.
        staged[_notebookEntry(notebook.id)] = await _archive.stage(
          '${notebook.id}.json',
          await _notebookJson(notebook, files),
        );
      }
      await _archive.write(
        path,
        entries: {
          _manifest: _json({
            'type': _type,
            'version': version,
            'minReaderVersion': minReaderVersion,
            'createdAt': jsonTime(_clock()),
            'notebooks': [
              for (final notebook in notebooks)
                {
                  'id': notebook.id,
                  'title': notebook.title,
                  'updatedAt': jsonTime(notebook.updatedAt),
                },
            ],
          }),
          if (settings != null) _settings: _json(settings),
        },
        compressedFiles: staged,
        files: files,
      );
    } finally {
      await _archive.deleteStaged();
    }
    return path;
  }

  /// [notebook] as JSON, with all that's in it. Adds the paths of its PDFs
  /// and recordings to [files].
  Future<Uint8List> _notebookJson(
    NotebookRow notebook,
    Map<String, String> files,
  ) async {
    final data = await NotebookData.read(
      _db,
      notebook,
      withAudio: await _recordingStore.fileIds(),
    );
    final keptPdfs = await _pdfStore.fileIds();
    for (final pdf in data.pdfFiles) {
      if (keptPdfs.contains(pdf.id)) {
        files[_pdfEntry(pdf.id)] = await _pdfStore.pathOf(pdf.id);
      }
    }
    for (final recording in data.recordings) {
      files[_audioEntry(recording.id)] = await _recordingStore.pathOf(
        recording.id,
      );
    }
    return data.toJson();
  }

  /// Reads which notebooks the notebook file at [path] holds, and which of
  /// them are here already, to ask before importing it. Throws
  /// [NotebookFileException] if it can't be imported.
  Future<NotebookFileSummary> readSummary(String path) async {
    final manifest = await _readManifest(path);
    final here = await _notebooksHere({for (final entry in manifest) entry.id});
    final settings = await _readEntries(path, {
      _settings,
    }, maxSize: _maxManifestSize);
    return NotebookFileSummary([
      for (final entry in manifest)
        NotebookFileEntry(
          id: entry.id,
          title: entry.title,
          updatedAt: entry.updatedAt,
          existing: here[entry.id],
        ),
    ], hasSettings: settings.isNotEmpty);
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
    final here = await _notebooksHere({for (final entry in manifest) entry.id});
    final titles = {
      for (final row in await _db.select(_db.notebooks).get()) row.title,
    };
    final keepBoth = existing == ExistingNotebooks.keepBoth;
    final imported = <Notebook>[];
    // The files copied out, by ID, to move into the stores only once the
    // database has their records, so a cleanup in between can't take them
    // for leftovers.
    final pdfs = <String, String>{};
    final audio = <String, String>{};
    final staging = await _archive.newImportDirectory();
    try {
      // Kept files never change, so those here already stay.
      final keptPdfs = await _pdfStore.fileIds();
      final keptAudio = await _recordingStore.finishedIds();
      await _db.transaction(() async {
        if (!keepBoth) {
          for (final id in here.keys) {
            await (_db.delete(
              _db.notebooks,
            )..where((row) => row.id.equals(id))).go();
          }
        }
        // One notebook at a time, so a big backup fits in memory. If one
        // can't be read, the transaction undoes the rest.
        for (final entry in manifest) {
          var notebook = await _readNotebook(path, entry.id);
          if (keepBoth && here.containsKey(entry.id)) {
            notebook = notebook.copy(
              newId: _uuid.v7,
              title: _copyTitle(notebook.notebook.title, titles),
            );
          }
          // Files are found in the file by the IDs they have there.
          final source = notebook.sourceIds;
          final files = <String, String>{
            for (final pdf in notebook.pdfFiles)
              if (!keptPdfs.contains(pdf.id))
                p.join(staging, '${pdf.id}.pdf'): _pdfEntry(source[pdf.id]!),
            for (final recording in notebook.recordings)
              if (!keptAudio.contains(recording.id))
                p.join(staging, '${recording.id}.m4a'): _audioEntry(
                  source[recording.id]!,
                ),
          };
          final Set<String> extracted;
          try {
            extracted = await _archive.extract(path, files);
          } on FormatException catch (error) {
            throw NotebookFileException(NotebookFileProblem.unreadable, error);
          }
          for (final pdf in notebook.pdfFiles) {
            final staged = p.join(staging, '${pdf.id}.pdf');
            if (extracted.contains(staged)) pdfs[pdf.id] = staged;
          }
          for (final recording in notebook.recordings) {
            final staged = p.join(staging, '${recording.id}.m4a');
            if (extracted.contains(staged)) audio[recording.id] = staged;
          }
          await _db.batch((batch) {
            batch
              ..insert(_db.notebooks, notebook.notebook)
              ..insertAll(_db.pdfFiles, notebook.pdfFiles)
              ..insertAll(_db.pages, notebook.pages)
              ..insertAll(_db.strokes, notebook.strokes)
              // A recording without its audio is of no use, unlike a PDF,
              // which its pages still point at.
              ..insertAll(_db.recordings, [
                for (final recording in notebook.recordings)
                  if (keptAudio.contains(recording.id) ||
                      audio.containsKey(recording.id))
                    recording,
              ]);
          });
          final row = notebook.notebook;
          imported.add(
            Notebook(
              id: row.id,
              title: row.title,
              createdAt: row.createdAt,
              updatedAt: row.updatedAt,
            ),
          );
        }
      });
      for (final MapEntry(key: id, value: staged) in pdfs.entries) {
        await _pdfStore.moveIn(id, staged);
      }
      for (final MapEntry(key: id, value: staged) in audio.entries) {
        await _recordingStore.moveIn(id, staged);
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
    return imported;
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
      final manifest = CheckedJson.decode(bytes);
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

  /// Reads and checks notebook [id] in the notebook file at [path].
  Future<NotebookData> _readNotebook(String path, String id) async {
    final name = _notebookEntry(id);
    final entries = await _readEntries(path, {name}, maxSize: _maxNotebookSize);
    return _parse(
      () => NotebookData.fromJson(
        entries[name] ?? (throw FormatException('$id is missing')),
        id,
      ),
    );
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

  static String _pdfEntry(String id) => 'pdfs/$id.pdf';

  static String _audioEntry(String id) => 'recordings/$id.m4a';

  static Uint8List _json(Object value) => utf8.encode(jsonEncode(value));
}
