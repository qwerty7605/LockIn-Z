import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../domain/models/notebook.dart';
import '../../domain/models/notebook_file.dart';
import '../../domain/models/outside_values.dart';
import '../../domain/models/page_image.dart';
import '../../domain/models/text_font.dart';
import '../database/app_database.dart';
import '../database/backup_reader.dart';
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
import '../services/staging_folder.dart';
import 'notebook_restorer.dart';

/// What [NotebookFileRepository.writeBackup] reads from the database.
typedef _ReadForBackup = ({
  List<BackupNotebook> notebooks,
  Uint8List settings,
  StickerData stickers,
  Uint8List stickersJson,
  BackupPrint print,
});

/// A notebook as the manifest of a notebook file lists it.
typedef _ManifestEntry = ({
  String id,
  String title,
  DateTime updatedAt,
  bool isDeleted,
});

/// Pictures unpacked from a notebook file, by ID.
typedef _Pictures = Map<String, ({ImageFormat format, String path})>;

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
///   `updatedAt`, and `isDeleted` if it was in Recently deleted.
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
/// - `copies.json`, in the backups the app makes by itself, which leave out
///   the PDFs, images and recordings: the path of each one's copy in the
///   `LockIn Z` folder the backup is in, by its ID, such as
///   `Biology/Week 1.pdf`.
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
    StagingFolder? backupStaging,
    this._uuid = const Uuid(),
    DateTime Function()? clock,
    this._inBackground = true,
  }) : _imageStore = imageStore ?? ImageStore(),
       _stickerStore = stickerStore ?? ImageStore.stickers(),
       _fontStore = fontStore ?? FontStore(),
       _archive = archive ?? NotebookArchive(),
       _openedFiles = openedFiles ?? OpenedFiles(),
       _backupStaging =
           backupStaging ?? StagingFolder.temporary('backup-staging'),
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
  static const _copies = 'copies.json';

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

  /// Apart from the archive's own, as a backup may be made while the user
  /// shares a notebook.
  final StagingFolder _backupStaging;
  final Uuid _uuid;
  final DateTime Function() _clock;

  /// Whether [BackupReader] works on a thread of its own, so the screen and
  /// the pen keep moving. Widget tests turn it off, as their pretend clock
  /// doesn't run other threads.
  final bool _inBackground;

  late final _restorer = NotebookRestorer(
    _db,
    pdfStore: _pdfStore,
    recordingStore: _recordingStore,
    imageStore: _imageStore,
    newId: _uuid.v7,
  );

  /// Files come in one at a time, as they go through the same folder.
  Future<void> _busy = Future.value();

  Future<T> _oneAtATime<T>(Future<T> Function() work) {
    final done = _busy.then((_) => work());
    _busy = done.then((_) {}, onError: (_) {});
    return done;
  }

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

  /// Writes a backup to [path] that leaves out the PDFs, images and
  /// recordings: [copies] says where in the `LockIn Z` folder the copy of
  /// each is, by its ID. Notebooks that didn't change since the backup
  /// [earlier] are taken from it, so making one again takes a moment.
  ///
  /// Returns what tells the backup from one made after any change; null if
  /// nothing changed since [earlier], and then nothing is written.
  Future<BackupPrint?> writeBackup(
    String path, {
    required Map<String, Object?> settings,
    required Map<String, String> copies,
    ({String path, BackupPrint print})? earlier,
  }) async {
    try {
      final fonts = await _ownFonts(await _fontStore.keys());
      final copiesJson = _json(copies);
      final read = await _readForBackup(
        _db,
        earlier: earlier?.print.notebooks ?? const {},
        folder: await _backupStaging.create(),
        withAudio: await _recordingStore.finishedIds(),
        settings: settings,
        others: [
          copiesJson,
          _json([...fonts.keys]),
        ],
        inBackground: _inBackground,
      );
      if (read.print == earlier?.print) return null;
      final notebooks = read.notebooks;
      final unchanged = {
        for (final notebook in notebooks)
          if (notebook.path == null) _notebookEntry(notebook.id),
      };
      await _archive.write(
        path,
        entries: {
          _manifest: _manifestJson(notebooks, fonts: fonts.keys),
          _settings: read.settings,
          if (!read.stickers.isEmpty) _stickers: read.stickersJson,
          _copies: copiesJson,
        },
        compressedFiles: {
          for (final notebook in notebooks)
            _notebookEntry(notebook.id): ?notebook.path,
        },
        files: {
          ...await _stickerFiles(read.stickers),
          for (final MapEntry(:key, :value) in fonts.entries)
            _fontEntry(key): value,
        },
        unchanged: earlier == null || unchanged.isEmpty
            ? null
            : (path: earlier.path, names: unchanged),
      );
      // One that can't be read back is worse than none.
      await _archive.check(path);
      return read.print;
    } on FormatException {
      if (earlier == null) rethrow;
    } finally {
      await _backupStaging.delete();
    }
    // The backup before is damaged, so nothing can be taken from it.
    return writeBackup(path, settings: settings, copies: copies);
  }

  // Static, so the other thread is sent only the arguments: this repository
  // can't go there.
  static Future<_ReadForBackup> _readForBackup(
    AppDatabase db, {
    required Map<String, String> earlier,
    required String folder,
    required Set<String> withAudio,
    required Map<String, Object?> settings,
    required List<Uint8List> others,
    required bool inBackground,
  }) {
    Future<_ReadForBackup> read(AppDatabase db) async {
      final notebooks = await BackupReader(db)
          .read(earlier: earlier, folder: folder, withAudio: withAudio);
      final stickers = await StickerData.read(db);
      final stickersJson = stickers.toJson();
      final settingsJson = _json(settings);
      return (
        notebooks: notebooks,
        settings: settingsJson,
        stickers: stickers,
        stickersJson: stickersJson,
        print: BackupPrint(
          notebooks: {
            for (final notebook in notebooks) notebook.id: notebook.print,
          },
          rest: BackupPrint.of([
            settingsJson,
            stickersJson,
            ...others,
            _json([
              for (final notebook in notebooks)
                if (notebook.isDeleted) notebook.id,
            ]),
          ]),
        ),
      );
    }

    return inBackground
        ? db.computeWithDatabase(computation: read, connect: AppDatabase.new)
        : read(db);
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
    final files = await _stickerFiles(stickers);
    final staged = <String, String>{};
    final fonts = <String>{
      for (final text in stickers.texts) ?text.font,
      if (allFonts) ...await _fontStore.keys(),
    };
    try {
      for (final notebook in notebooks) {
        // Each notebook waits on disk, so only one is in memory at a time.
        staged[_notebookEntry(notebook.id)] = await _archive.stage(
          '${notebook.id}.json',
          await _notebookJson(notebook, files, fonts),
        );
      }
      if (toShare) await _takeOutDetails(files);
      final ownFonts = await _ownFonts(fonts);
      for (final MapEntry(:key, :value) in ownFonts.entries) {
        files[_fontEntry(key)] = value;
      }
      await _archive.write(
        path,
        entries: {
          _manifest: _manifestJson([
            for (final notebook in notebooks)
              BackupNotebook(
                id: notebook.id,
                title: notebook.title,
                updatedAt: notebook.updatedAt,
              ),
          ], fonts: ownFonts.keys),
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

  Uint8List _manifestJson(
    Iterable<BackupNotebook> notebooks, {
    required Iterable<String> fonts,
  }) => _json({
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
          if (notebook.isDeleted) 'isDeleted': true,
        },
    ],
    if (fonts.isNotEmpty) 'fonts': [...fonts],
  });

  /// The paths of the files of the pictures in [stickers], by what they're
  /// called in a notebook file.
  Future<Map<String, String>> _stickerFiles(StickerData stickers) async {
    if (stickers.isEmpty) return {};
    final kept = await _stickerStore.fileIds();
    return {
      for (final image in stickers.images)
        if (kept.contains(image.id))
          _stickerEntry(image.id, image.format): await _stickerStore.pathOf(
            image.id,
            image.format,
          ),
    };
  }

  /// The files of those of the fonts [keys] that the user brought in, by
  /// their keys, in the same order each time.
  Future<Map<String, String>> _ownFonts(Iterable<String> keys) async => {
    for (final key in [...keys]..sort())
      if (TextFont.fromKey(key) case final font? when !font.isGoogle)
        key: ?await _fontStore.pathOf(key),
  };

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
    final elsewhere = {...?(await _readCopies(path))?.keys};
    if (elsewhere.isNotEmpty) {
      elsewhere
        ..removeAll(await _pdfStore.fileIds())
        ..removeAll(await _imageStore.fileIds())
        ..removeAll(await _recordingStore.finishedIds());
    }
    return NotebookFileSummary(
      [
        for (final entry in manifest)
          NotebookFileEntry(
            id: entry.id,
            title: entry.title,
            updatedAt: entry.updatedAt,
            isDeleted: entry.isDeleted,
            existing: here[entry.id],
          ),
      ],
      hasSettings: settings.isNotEmpty,
      hasStickers: !stickers.isEmpty,
      filesElsewhere: elsewhere.length,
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
  }) => _oneAtATime(() => _importFile(path, existing: existing));

  Future<List<Notebook>> _importFile(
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
    final _Pictures images = {};
    final audio = <String, String>{};
    var stickerImages = <String, ({ImageFormat format, String path})>{};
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
        stickerImages = await _unpackStickers(path, added, staging);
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
      await _moveInStickers(stickerImages);
      await restoreFonts(path);
    } finally {
      await _deleteImported();
    }
    return imported;
  }

  /// Copies the pictures of the stickers [added] that aren't here from the
  /// backup file at [path] into [staging].
  Future<_Pictures> _unpackStickers(
    String path,
    StickerData added,
    String staging,
  ) async {
    if (added.images.isEmpty) return {};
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
    return {
      for (final image in added.images)
        if (extracted.contains(staged(image)) &&
            PictureFiles.isKept(staged(image), image.format))
          image.id: (format: image.format, path: staged(image)),
    };
  }

  Future<void> _moveInStickers(_Pictures images) async {
    for (final MapEntry(key: id, value: staged) in images.entries) {
      await _stickerStore.moveIn(id, staged.format, staged.path);
    }
  }

  Future<void> _deleteImported() async {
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

  /// Imports only notebook [id] from the backup at [path], and returns it,
  /// with how many of its files are gone. If it's here already, it's
  /// replaced, or kept along with the backup's if [keepBoth]. [titles] has
  /// the titles taken, and gets this one.
  ///
  /// A backup may leave out the PDFs, images and recordings: those that
  /// aren't here come from [copyFile], which is told where a file's copy is
  /// in the folder the backup is from, and says whether it's there. Throws
  /// [NotebookFileException] if the notebook can't be read.
  Future<({Notebook notebook, int missing})> restoreNotebook(
    String path,
    String id, {
    required bool keepBoth,
    required Set<String> titles,
    required Future<bool> Function(String copy, String target) copyFile,
  }) => _oneAtATime(() async {
    final data = await _readNotebook(path, id);
    final copies = await _readCopies(path);
    final entries = {
      for (final pdf in data.pdfFiles) pdf.id: _pdfEntry(pdf.id),
      for (final image in data.imageFiles)
        image.id: _imageEntry(image.id, image.format),
      for (final recording in data.recordings)
        recording.id: _audioEntry(recording.id),
    };
    Future<bool> unpack(String id, String target) async {
      try {
        final copied = await _archive.extract(path, {target: entries[id]!});
        return copied.isNotEmpty;
      } on FormatException {
        // The rest of the notebook is worth having without it.
        return false;
      }
    }

    try {
      return await _restorer.restore(
        data,
        keepBoth: keepBoth,
        titles: titles,
        staging: await _archive.newImportDirectory(),
        fetch: (id, target) async {
          if (copies == null) return unpack(id, target);
          final copy = copies[id];
          return copy != null && await copyFile(copy, target);
        },
      );
    } finally {
      await _deleteImported();
    }
  });

  /// Adds the stickers in the backup at [path] that aren't here, and
  /// returns how many. Throws [NotebookFileException] if they can't be read.
  Future<int> restoreStickers(String path) => _oneAtATime(() async {
    final stickers = await _readStickers(path);
    if (stickers.isEmpty) return 0;
    try {
      final staging = await _archive.newImportDirectory();
      var images = <String, ({ImageFormat format, String path})>{};
      final added = await _db.transaction(() async {
        final added = await stickers.insertNew(_db);
        images = await _unpackStickers(path, added, staging);
        return added.stickers.length;
      });
      await _moveInStickers(images);
      return added;
    } finally {
      await _deleteImported();
    }
  });

  /// Fires when another app opens a file with this one while it runs. Take
  /// the file with [takeOpenedFile].
  Stream<void> get filesOpened => _openedFiles.opened;

  /// The copy of the file another app opened with this one; null if there's
  /// none, or it was taken already.
  Future<OpenedFile?> takeOpenedFile() => _openedFiles.take();

  /// The notebooks the manifest of the notebook file at [path] lists.
  Future<List<_ManifestEntry>> _readManifest(String path) async {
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
            isDeleted: notebook.map['isDeleted'] == true,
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
  Future<void> restoreFonts(String path) async {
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

  /// Where in the `LockIn Z` folder the copies of the PDFs, images and
  /// recordings are that the backup at [path] leaves out, by their IDs. Null
  /// if it's a notebook file with all of them in it.
  Future<Map<String, String>?> _readCopies(String path) async {
    final entries = await _readEntries(path, {
      _copies,
    }, maxSize: _maxManifestSize);
    final bytes = entries[_copies];
    if (bytes == null) return null;
    return _parse(
      () => {
        for (final MapEntry(key: id, value: copy) in CheckedJson.decode(
          bytes,
        ).map.entries)
          // Whether it's a path at all is for BackupPlace to see.
          if (isId(id) && copy is String) id: copy,
      },
    );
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
