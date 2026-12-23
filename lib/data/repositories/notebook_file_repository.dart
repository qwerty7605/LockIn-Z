import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../domain/models/notebook.dart';
import '../../domain/models/notebook_file.dart';
import '../../domain/models/page_image.dart';
import '../../domain/models/text_font.dart';
import '../database/app_database.dart';
import '../database/notebook_data.dart';
import '../database/sticker_data.dart';
import '../database/stroke_points_converter.dart';
import '../services/file_names.dart';
import '../services/font_file.dart';
import '../services/font_store.dart';
import '../services/image_store.dart';
import '../services/notebook_archive.dart';
import '../services/opened_files.dart';
import '../services/pdf_store.dart';
import '../services/picture_bytes.dart';
import '../services/picture_files.dart';
import '../services/recording_store.dart';

/// Moves notebooks in and out of the app as notebook files, which the app
/// on another phone can open. Nothing is lost on the way: ink stays ink,
/// and PDFs, images and recordings are copied as they are. Only what photos
/// tell besides the picture, such as where they were taken, is left out of
/// files made to share.
///
/// A notebook file can come from anyone, so none of it is trusted: see
/// docs/SECURITY.md.
///
/// A notebook file is a ZIP archive holding:
/// - `manifest.json`: `type` "lockinz"; `version`, the format the file is
///   written in; `minReaderVersion`, the oldest format an app must know to
///   read it; `createdAt`; and `notebooks`, each with its `id`, `title` and
///   `updatedAt`.
/// - `notebooks/<id>.json`: a notebook with its PDFs (`pdfFiles`), the
///   files of its images (`imageFiles`, since version 2), its `pages` with
///   their `strokes` and `images`, its `recordings`, and since version 5
///   what study tools made: its `summary` (`sections`, `createdAt`),
///   `flashcards` (`id`, `front`, `back`, `due`, the review scheduler's
///   `schedule` or null, `createdAt`, `updatedAt`) and `quiz` (`questions`,
///   `lastScore`, `createdAt`). A stroke's `points`
///   are in the database's format (see [StrokePointsConverter]), in base64.
///   An image's place on its page is its top-left corner (`x`, `y`) and its
///   `width` and `height`.
/// - `pdfs/<id>.pdf`, `images/<id>.png` or `images/<id>.jpg`, and
///   `recordings/<id>.m4a`: the files themselves.
/// - `settings.json`, in backups only: the settings that belong to the user
///   rather than to the device, as SettingsRepository keeps them.
/// - `stickers.json`, in backups with stickers: the sticker collection's
///   `stickers`, each with its `id`, `width`, `height`, `createdAt`,
///   `updatedAt`, `strokes` in drawing order (`id`, `tool`, `color`,
///   `width`, `points`) and `images` bottom first (`id`, `name`, `format`,
///   `x`, `y`, `width`, `height`, and `crop` unless shown whole), placed
///   from the sticker's top left; and `stickers/<id>.png` or `.jpg`, the
///   files of their images. Importing adds the stickers that aren't here.
///   Apps from before stickers leave them out.
/// - `fonts/<key>.font`: the files of the user's own fonts, those not from
///   Google Fonts, which the text in the file is in, and in backups all of
///   them, each named by its key with characters other than letters and
///   digits %-encoded. The manifest lists their keys as `fonts`. Importing
///   adds those that aren't here. Apps from before leave them out, and
///   show such text in their own font.
///
/// Times are UTC ISO-8601 text, sizes are in PDF points, and colors are
/// 32-bit ARGB.
class NotebookFileRepository {
  NotebookFileRepository(
    this._db,
    this._pdfStore,
    this._recordingStore, {
    ImageStore? imageStore,
    ImageStore? stickerStore,
    FontStore? fontStore,
    NotebookArchive? archive,
    OpenedFiles? openedFiles,
    this._uuid = const Uuid(),
    DateTime Function()? clock,
  }) : _imageStore = imageStore ?? ImageStore(),
       _stickerStore = stickerStore ?? ImageStore.stickers(),
       _fontStore = fontStore ?? FontStore(),
       _archive = archive ?? NotebookArchive(),
       _openedFiles = openedFiles ?? OpenedFiles(),
       _clock = clock ?? (() => DateTime.now().toUtc());

  /// The format files are written in. Raise it when the format changes,
  /// and raise [minReaderVersion] to it too unless apps that know only
  /// older formats still read the new one correctly. Version 2 added
  /// images, which older apps would leave out, version 3 kinds of ink they
  /// don't know: straight pencil and highlighter lines, and tape, and
  /// version 4 typed text, and spacing and colors of paper, version 5
  /// summaries, flashcards and quizzes, and version 6 more kinds of ink:
  /// fineliner, fountain pen, calligraphy and marker.
  static const version = 6;
  static const minReaderVersion = 6;

  static const _type = 'lockinz';
  static const _manifest = 'manifest.json';
  static const _settings = 'settings.json';
  static const _stickers = 'stickers.json';

  // A notebook of ink takes a few megabytes; anything near these is no
  // notebook file.
  static const _maxManifestSize = 16 << 20;
  static const _maxNotebookSize = 512 << 20;
  static const _maxFontSize = 64 << 20;

  /// The most fonts taken from one file.
  static const _maxFonts = 100;

  final AppDatabase _db;
  final PdfStore _pdfStore;
  final RecordingStore _recordingStore;
  final ImageStore _imageStore;
  final ImageStore _stickerStore;
  final FontStore _fontStore;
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
    return _export(
      [notebook],
      fileNameFor(notebook.title, NotebookFile.extension),
      toShare: true,
    );
  }

  /// Writes every notebook, the stickers and [settings] to a backup file
  /// named after today, such as `LockIn Z backup 2026-12-16.lockinz`, in a
  /// folder the system may clear, and returns its path.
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
      'LockIn Z backup ${today.year}-${two(today.month)}-${two(today.day)}'
      '.${NotebookFile.extension}',
      settings: settings,
      stickers: await StickerData.read(_db),
      allFonts: true,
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
    StickerData stickers = const StickerData(),
    bool allFonts = false,
    bool toShare = false,
  }) async {
    final path = await _archive.newExportPath(fileName);
    final files = <String, String>{};
    final staged = <String, String>{};
    final fonts = <String>{
      for (final text in stickers.texts) ?text.font,
      if (allFonts) ...await _fontStore.keys(),
    };
    if (!stickers.isEmpty) {
      final kept = await _stickerStore.fileIds();
      for (final image in stickers.images) {
        if (kept.contains(image.id)) {
          files[_stickerEntry(image.id, image.format)] = await _stickerStore
              .pathOf(image.id, image.format);
        }
      }
    }
    try {
      for (final notebook in notebooks) {
        // Each notebook waits on disk, so only one is in memory at a time.
        staged[_notebookEntry(notebook.id)] = await _archive.stage(
          '${notebook.id}.json',
          await _notebookJson(notebook, files, fonts),
        );
      }
      if (toShare) await _takeOutDetails(files);
      final ownFonts = <String>[];
      for (final key in fonts) {
        if (TextFont.fromKey(key) case final font? when !font.isGoogle) {
          if (await _fontStore.pathOf(key) case final fontPath?) {
            files[_fontEntry(key)] = fontPath;
            ownFonts.add(key);
          }
        }
      }
      ownFonts.sort();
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
            if (ownFonts.isNotEmpty) 'fonts': ownFonts,
          }),
          if (settings != null) _settings: _json(settings),
          if (!stickers.isEmpty) _stickers: stickers.toJson(),
        },
        compressedFiles: staged,
        files: files,
      );
    } finally {
      await _archive.deleteStaged();
    }
    return path;
  }

  /// Puts a clean copy in place of each photo in [files] that tells more
  /// than its picture, such as where it was taken. New photos are kept
  /// without; those kept before may still have it.
  Future<void> _takeOutDetails(Map<String, String> files) async {
    for (final MapEntry(key: entry, value: path) in files.entries.toList()) {
      if (!entry.startsWith('images/')) continue;
      final bytes = await File(path).readAsBytes();
      final clean = withoutDetails(bytes);
      if (identical(clean, bytes)) continue;
      files[entry] = await _archive.stage(p.basename(path), clean);
    }
  }

  /// [notebook] as JSON, with all that's in it. Adds the paths of its PDFs,
  /// images and recordings to [files], and the keys of its text's fonts to
  /// [fonts].
  Future<Uint8List> _notebookJson(
    NotebookRow notebook,
    Map<String, String> files,
    Set<String> fonts,
  ) async {
    final data = await NotebookData.read(
      _db,
      notebook,
      withAudio: await _recordingStore.fileIds(),
    );
    fonts.addAll([
      for (final page in data.pages)
        for (final text in page.texts) ?text.font,
    ]);
    final keptPdfs = await _pdfStore.fileIds();
    for (final pdf in data.pdfFiles) {
      if (keptPdfs.contains(pdf.id)) {
        files[_pdfEntry(pdf.id)] = await _pdfStore.pathOf(pdf.id);
      }
    }
    if (data.imageFiles.isNotEmpty) {
      final keptImages = await _imageStore.fileIds();
      for (final image in data.imageFiles) {
        if (keptImages.contains(image.id)) {
          files[_imageEntry(image.id, image.format)] = await _imageStore.pathOf(
            image.id,
            image.format,
          );
        }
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
    final stickers = await _readStickers(path);
    return NotebookFileSummary(
      [
        for (final entry in manifest)
          NotebookFileEntry(
            id: entry.id,
            title: entry.title,
            updatedAt: entry.updatedAt,
            existing: here[entry.id],
          ),
      ],
      hasSettings: settings.isNotEmpty,
      hasStickers: !stickers.isEmpty,
    );
  }

  /// Imports the notebooks in the notebook file at [path], and returns
  /// them. Those here already are replaced by the file's copies, or kept
  /// along with them, as [existing] says: a kept copy gets new IDs and a
  /// number after its title. A backup's stickers that aren't here are
  /// added. Throws [NotebookFileException] if the file can't be imported,
  /// and then imports nothing. The PDFs, images and recordings of replaced
  /// notebooks are left for the other repositories' cleanups.
  Future<List<Notebook>> importFile(
    String path, {
    required ExistingNotebooks existing,
  }) async {
    final manifest = await _readManifest(path);
    final stickers = await _readStickers(path);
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
    final images = <String, ({ImageFormat format, String path})>{};
    final audio = <String, String>{};
    final stickerImages = <String, ({ImageFormat format, String path})>{};
    final staging = await _archive.newImportDirectory();
    try {
      // Kept files never change, so those here already stay.
      final keptPdfs = await _pdfStore.fileIds();
      final keptAudio = await _recordingStore.finishedIds();
      Set<String>? keptImages;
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
              title: NotebookData.copyTitle(notebook.notebook.title, titles),
            );
          }
          if (notebook.imageFiles.isNotEmpty) {
            keptImages ??= await _imageStore.fileIds();
          }
          // Files are found in the file by the IDs they have there.
          final source = notebook.sourceIds;
          String stagedImage(ImageFileRow image) =>
              p.join(staging, ImageStore.fileName(image.id, image.format));
          final files = <String, String>{
            for (final pdf in notebook.pdfFiles)
              if (!keptPdfs.contains(pdf.id))
                p.join(staging, '${pdf.id}.pdf'): _pdfEntry(source[pdf.id]!),
            for (final image in notebook.imageFiles)
              if (!keptImages!.contains(image.id))
                stagedImage(image): _imageEntry(
                  source[image.id]!,
                  image.format,
                ),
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
          for (final image in notebook.imageFiles) {
            final staged = stagedImage(image);
            if (extracted.contains(staged) &&
                PictureFiles.isKept(staged, image.format)) {
              images[image.id] = (format: image.format, path: staged);
            }
          }
          for (final recording in notebook.recordings) {
            final staged = p.join(staging, '${recording.id}.m4a');
            if (extracted.contains(staged)) audio[recording.id] = staged;
          }
          await notebook.insert(_db, withAudio: {...keptAudio, ...audio.keys});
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
        final added = await stickers.insertNew(_db);
        if (added.images.isNotEmpty) {
          final kept = await _stickerStore.fileIds();
          String staged(StickerImageRow image) => p.join(
            staging,
            'sticker-${ImageStore.fileName(image.id, image.format)}',
          );
          final Set<String> extracted;
          try {
            extracted = await _archive.extract(path, {
              for (final image in added.images)
                if (!kept.contains(image.id))
                  staged(image): _stickerEntry(image.id, image.format),
            });
          } on FormatException catch (error) {
            throw NotebookFileException(NotebookFileProblem.unreadable, error);
          }
          for (final image in added.images) {
            if (extracted.contains(staged(image)) &&
                PictureFiles.isKept(staged(image), image.format)) {
              stickerImages[image.id] = (
                format: image.format,
                path: staged(image),
              );
            }
          }
        }
      });
      for (final MapEntry(key: id, value: staged) in pdfs.entries) {
        await _pdfStore.moveIn(id, staged);
      }
      for (final MapEntry(key: id, value: staged) in images.entries) {
        await _imageStore.moveIn(id, staged.format, staged.path);
      }
      for (final MapEntry(key: id, value: staged) in audio.entries) {
        await _recordingStore.moveIn(id, staged);
      }
      for (final MapEntry(key: id, value: staged) in stickerImages.entries) {
        await _stickerStore.moveIn(id, staged.format, staged.path);
      }
      await _importFonts(path);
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
            title: notebook.name('title'),
            updatedAt: notebook.time('updatedAt'),
          ),
      ];
      if ({for (final n in notebooks) n.id}.length != notebooks.length) {
        throw const FormatException('A notebook is listed twice');
      }
      return notebooks;
    });
  }

  /// Keeps the fonts in the notebook file at [path] that aren't here. One
  /// that can't be read is left out: its text shows in the app's font.
  Future<void> _importFonts(String path) async {
    final manifest = await _readEntries(path, {
      _manifest,
    }, maxSize: _maxManifestSize);
    final List<String> keys;
    try {
      keys = [
        for (final key in CheckedJson.decode(
          manifest[_manifest]!,
        ).stringsOrNone('fonts'))
          if (TextFont.fromKey(key) case final font? when !font.isGoogle) key,
      ];
    } on FormatException {
      return;
    }
    final here = (await _fontStore.keys()).toSet();
    final wanted = [
      for (final key in keys)
        if (!here.contains(key)) key,
    ];
    for (final key in wanted.take(_maxFonts)) {
      final entry = _fontEntry(key);
      try {
        // One at a time, so only one is in memory.
        final entries = await _archive.read(path, {
          entry,
        }, maxSize: _maxFontSize);
        final bytes = entries[entry];
        if (bytes == null) continue;
        FontFile(bytes);
        await _fontStore.write(key, bytes);
      } on FormatException {
        continue;
      } on FileSystemException {
        // Such as a name too long for a file's.
        continue;
      }
    }
  }

  /// Reads and checks the stickers in the backup file at [path]: none if
  /// it isn't one with stickers.
  Future<StickerData> _readStickers(String path) async {
    final entries = await _readEntries(path, {
      _stickers,
    }, maxSize: _maxNotebookSize);
    final bytes = entries[_stickers];
    if (bytes == null) return const StickerData();
    return _parse(() => StickerData.fromJson(bytes));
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

  static String _imageEntry(String id, ImageFormat format) =>
      'images/${ImageStore.fileName(id, format)}';

  static String _audioEntry(String id) => 'recordings/$id.m4a';

  static String _fontEntry(String key) =>
      'fonts/${Uri.encodeComponent(key)}.font';

  static String _stickerEntry(String id, ImageFormat format) =>
      'stickers/${ImageStore.fileName(id, format)}';

  static Uint8List _json(Object value) => utf8.encode(jsonEncode(value));
}
