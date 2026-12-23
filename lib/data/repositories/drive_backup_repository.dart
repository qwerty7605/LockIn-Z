import 'dart:async';
import 'dart:io';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart'
    show FlutterError, FlutterErrorDetails, setEquals;
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../domain/models/drive_backup.dart';
import '../../domain/models/notebook.dart';
import '../../domain/models/notebook_file.dart';
import '../../domain/models/outside_values.dart';
import '../../domain/models/page_image.dart';
import '../../domain/models/text_font.dart';
import '../database/app_database.dart';
import '../database/notebook_data.dart';
import '../database/sticker_data.dart';
import '../services/drive_files.dart';
import '../services/file_names.dart';
import '../services/font_file.dart';
import '../services/font_store.dart';
import '../services/google_account.dart';
import '../services/image_store.dart';
import '../services/network_status.dart';
import '../services/pdf_store.dart';
import '../services/picture_files.dart';
import '../services/recording_store.dart';
import '../services/staging_folder.dart';

/// What [DriveBackupRepository.restore] brought back: the notebooks, the
/// settings to restore, if asked for, and how many stickers were added.
typedef DriveRestore = ({
  List<Notebook> notebooks,
  Map<String, Object?>? settings,
  int stickers,
});

/// Backs notebooks up to the user's own Google Drive.
///
/// PDFs, images and recordings go where the user can see them: a
/// `LockIn Z` folder with a folder for each notebook, named after it,
/// holding its PDFs under their own names, the whole notebook as a PDF
/// anyone can read, named after it with "notes", such as
/// `Biology notes.pdf`, an `Images` folder with the
/// images on its pages, and a `Recordings` folder with a file for each
/// recording, named by when it started; a `Stickers` folder with the
/// pictures of the stickers; and a `Fonts` folder with the user's own font
/// files, those not from Google Fonts. The rest goes to the app's hidden folder in
/// Drive:
/// - `backup.json`: `type` "lockinz-drive"; `version` and
///   `minReaderVersion`, as in notebook files; `updatedAt`; `folderId`, the
///   Drive ID of the `LockIn Z` folder; `settingsFileId`; since version 2,
///   `stickersFileId`, `stickersFolderId` and `stickerImages`, each with
///   its `id` and `fileId`; `fontsFolderId` and `fonts`, each with its
///   `key` and `fileId`; and `notebooks`,
///   each with its `id`, `title`, `updatedAt`, `dataFileId`, `folderId`,
///   `recordingsFolderId`, `imagesFolderId`, `notesFileId`, and its `pdfs`, `images`
///   (since version 2) and `recordings`, each with its `id` and the
///   `fileId` of its file in Drive.
/// - `notebook-<id>.json`: each notebook, as notebook files hold it (see
///   NotebookFileRepository).
/// - `settings.json`: the settings, as backup files hold them.
/// - `stickers.json`: the stickers, as backup files hold them.
///
/// Files are tracked by their Drive IDs, so renaming or moving them in
/// Drive breaks nothing, and one deleted there is uploaded again. PDFs,
/// images and recordings never change, so each is uploaded once; a
/// notebook's data is uploaded again when it changed. A notebook deleted here leaves the
/// backup too, its folder going to Drive's trash, where it can be got back
/// for a while. Notebooks backed up from another phone stay, and one
/// changed on another phone since this one backed it up is left as it is.
/// Stickers are kept the same way: those another phone backed up stay, and
/// one deleted here leaves the backup.
///
/// Fonts are only ever added: one deleted here stays in the backup.
///
/// Restoring brings notebooks from the backup onto this or another phone,
/// as importing a notebook file does, and adds the stickers and fonts that
/// aren't here.
class DriveBackupRepository {
  DriveBackupRepository(
    this._db,
    this._pdfStore,
    this._recordingStore, {
    required this._account,
    ImageStore? imageStore,
    ImageStore? stickerStore,
    FontStore? fontStore,
    this._notesPdf,
    this._network = const NetworkStatus(),
    StagingFolder? staging,
    this._isPicture = PictureFiles.isKept,
    this._uuid = const Uuid(),
    DateTime Function()? clock,
  }) : _imageStore = imageStore ?? ImageStore(),
       _stickerStore = stickerStore ?? ImageStore.stickers(),
       _fontStore = fontStore ?? FontStore(),
       _staging = staging ?? StagingFolder(),
       _clock = clock ?? (() => DateTime.now().toUtc());

  /// The format backups are written in; see NotebookFileRepository.version.
  /// Version 2 added images, and stickers, version 3 more kinds of ink,
  /// version 4 typed text, and spacing and colors of paper, version 5
  /// summaries, flashcards and quizzes, and version 6 more kinds of ink:
  /// fineliner, fountain pen, calligraphy and marker.
  static const version = 6;
  static const minReaderVersion = 6;

  /// The name of the folder the user sees.
  static const folderName = 'LockIn Z';

  static const _type = 'lockinz-drive';
  static const _manifestName = 'backup.json';
  static const _settingsName = 'settings.json';
  static const _stickersName = 'stickers.json';
  static const _stickersFolderName = 'Stickers';
  static const _fontsFolderName = 'Fonts';
  static const _recordingsFolderName = 'Recordings';
  static const _imagesFolderName = 'Images';
  static const _modeKey = 'drive_backup_mode';
  static const _stateKey = 'drive_backup';

  final AppDatabase _db;
  final PdfStore _pdfStore;
  final RecordingStore _recordingStore;
  final ImageStore _imageStore;
  final ImageStore _stickerStore;
  final FontStore _fontStore;

  /// Writes notebook `id`, called `title`, as a PDF anyone can read, and
  /// returns its path. Without it, backups hold no such PDFs.
  final Future<String> Function(String id, String title)? _notesPdf;
  final GoogleAccount _account;
  final NetworkStatus _network;
  final StagingFolder _staging;

  /// Whether a downloaded file is a picture as the app keeps them.
  final bool Function(String path, ImageFormat format) _isPicture;
  final Uuid _uuid;
  final DateTime Function() _clock;

  final _changes = StreamController<void>.broadcast();
  Future<void> _busy = Future.value();
  bool _isBackingUp = false;

  /// Whether this build of the app can back up to Drive.
  bool get isAvailable => _account.isAvailable;

  /// Whether a backup is running.
  bool get isBackingUp => _isBackingUp;

  /// Fires when a backup starts or ends, or the account or mode changes.
  Stream<void> get changes => _changes.stream;

  /// The connected account, signed in again without asking; null if none.
  /// When Google can't be reached, such as offline, the account connected
  /// last, by its email only.
  Future<DriveAccount?> account() async {
    final state = await _readState();
    if (state == null) return null;
    final account = await _account.restore();
    if (account == null) return DriveAccount(email: state.account);
    if (account.email != state.account) {
      // Another account's Drive: its backup starts afresh.
      await _writeState(_State(account: account.email));
    }
    return account;
  }

  /// Asks the user to pick a Google account and let the app use Drive, and
  /// returns it; null if they cancel. Throws [DriveBackupException] if it
  /// fails.
  Future<DriveAccount?> connect() => _oneAtATime(() async {
    final account = await _account.connect();
    if (account == null) return null;
    if ((await _readState())?.account != account.email) {
      await _writeState(_State(account: account.email));
    }
    _changes.add(null);
    return account;
  });

  /// Signs out of Google, takes back the app's permission to use Drive,
  /// and stops backing up. What's in Drive stays.
  Future<void> disconnect() => _oneAtATime(() async {
    await _account.disconnect();
    await (_db.delete(
      _db.settings,
    )..where((row) => row.key.equals(_stateKey))).go();
    await _write(_modeKey, DriveBackupMode.off.name);
    _changes.add(null);
  });

  /// When notebooks are backed up.
  Future<DriveBackupMode> mode() async => switch (await _read(_modeKey)) {
    final String name =>
      DriveBackupMode.values.asNameMap()[name] ?? DriveBackupMode.off,
    _ => DriveBackupMode.off,
  };

  Future<void> setMode(DriveBackupMode mode) async {
    await _write(_modeKey, mode.name);
    _changes.add(null);
  }

  /// When the last backup finished; null if there's been none.
  Future<DateTime?> lastBackup() async => (await _readState())?.lastBackup;

  /// Whether an account is connected and anything changed since the last
  /// backup: notebooks, stickers or [settings]. Checks without going
  /// online.
  Future<bool> hasChanges({required Map<String, Object?> settings}) async {
    final state = await _readState();
    if (state == null) return false;
    final notebooks = await _db.select(_db.notebooks).get();
    final stickers = {
      for (final row in await _db.select(_db.stickers).get()) row.id,
    };
    // Neither backed up from here nor restored yet.
    if (state.lastBackup == null && state.notebooks.isEmpty) {
      return notebooks.isNotEmpty || stickers.isNotEmpty;
    }
    if (!setEquals(stickers, state.stickers)) return true;
    if (notebooks.length != state.notebooks.length) return true;
    for (final notebook in notebooks) {
      if (state.notebooks[notebook.id] != jsonTime(notebook.updatedAt)) {
        return true;
      }
    }
    // Settings count once this phone has backed up: restored ones, or
    // none, aren't a change.
    return state.lastBackup != null && state.settings != jsonEncode(settings);
  }

  /// Whether the device is on a network that doesn't charge by the
  /// megabyte, for automatic backups.
  Future<bool> isOnUnmeteredNetwork() => _network.isUnmetered();

  /// Backs up every notebook and [settings]. One backup runs at a time; a
  /// second waits for the first. Throws [DriveBackupException] if it fails.
  Future<void> backUp({required Map<String, Object?> settings}) => _oneAtATime(
    () async {
      _isBackingUp = true;
      _changes.add(null);
      try {
        await _withDrive((drive, state) => _backUpOnce(drive, state, settings));
      } finally {
        _isBackingUp = false;
        _changes.add(null);
      }
    },
  );

  Future<void> _backUpOnce(
    DriveFiles drive,
    _State state,
    Map<String, Object?> settings,
  ) async {
    final manifestId = await drive.findAppFile(_manifestName);
    final remote = manifestId == null
        ? null
        : _Manifest.read(await drive.read(manifestId));
    final live = await drive.liveIds();

    var folderId = remote?.folderId;
    if (folderId == null || !live.contains(folderId)) {
      folderId = await drive.createFolder(folderName);
    }
    final entries = {
      for (final entry in remote?.notebooks ?? const <_Entry>[])
        entry.id: entry,
    };
    final notebooks =
        await (_db.select(_db.notebooks)..orderBy([
              (row) => OrderingTerm(expression: row.createdAt),
              (row) => OrderingTerm(expression: row.id),
            ]))
            .get();
    final here = {for (final notebook in notebooks) notebook.id};

    // Deleted here since this phone backed them up.
    for (final id in state.notebooks.keys) {
      if (here.contains(id)) continue;
      final entry = entries.remove(id);
      if (entry == null) continue;
      if (live.contains(entry.folderId)) await drive.trash(entry.folderId);
      await drive.delete(entry.dataFileId);
    }

    final keptPdfs = await _pdfStore.fileIds();
    final keptAudio = await _recordingStore.finishedIds();
    // Looked for only once a notebook has an image to upload.
    Future<Set<String>>? keptImages;
    for (final notebook in notebooks) {
      final entry = entries[notebook.id];
      // Changed on another phone since: that copy is newer.
      if (entry != null && entry.updatedAt.isAfter(notebook.updatedAt)) {
        continue;
      }
      entries[notebook.id] = await _backUpNotebook(
        drive,
        notebook,
        entry,
        folderId: folderId,
        live: live,
        keptPdfs: keptPdfs,
        keptAudio: keptAudio,
        keptImages: () => keptImages ??= _imageStore.fileIds(),
      );
    }

    final stickers = await _backUpStickers(
      drive,
      remote,
      state,
      folderId: folderId,
      live: live,
    );

    final fonts = await _backUpFonts(
      drive,
      remote,
      folderId: folderId,
      live: live,
    );

    final settingsJson = jsonEncode(settings);
    var settingsFileId = remote?.settingsFileId;
    if (settingsFileId == null || state.settings != settingsJson) {
      settingsFileId = await drive.writeAppFile(
        _settingsName,
        utf8.encode(settingsJson),
        id: settingsFileId,
      );
    }

    final now = _clock();
    await drive.writeAppFile(
      _manifestName,
      _Manifest(
        updatedAt: now,
        folderId: folderId,
        settingsFileId: settingsFileId,
        stickersFileId: stickers.fileId,
        stickersFolderId: stickers.folderId,
        stickerImages: stickers.images,
        fontsFolderId: fonts.folderId,
        fonts: fonts.files,
        notebooks: entries.values.toList(),
      ).toJson(),
      id: manifestId,
    );
    await _writeState(
      _State(
        account: state.account,
        lastBackup: now,
        settings: settingsJson,
        notebooks: {
          for (final notebook in notebooks)
            notebook.id: jsonTime(notebook.updatedAt),
        },
        stickers: stickers.here,
      ),
    );
  }

  /// Backs up the stickers here, keeping those other phones backed up, and
  /// returns what the backup now holds of them, with the IDs of those
  /// here. [live] gets the folder made.
  Future<
    ({
      String? fileId,
      String? folderId,
      Map<String, String> images,
      Set<String> here,
    })
  >
  _backUpStickers(
    DriveFiles drive,
    _Manifest? remote,
    _State state, {
    required String folderId,
    required Set<String> live,
  }) async {
    final here = await StickerData.read(_db);
    final hereIds = here.ids;
    final fileId = remote?.stickersFileId;
    var backedUp = const StickerData();
    if (fileId != null) {
      final bytes = await drive.read(fileId);
      backedUp = _parse(() => StickerData.fromJson(bytes));
    }
    // Those deleted here since this phone backed them up leave the backup.
    final deleted = state.stickers.difference(hereIds);
    final all = here.plus(
      backedUp.where((id) => !hereIds.contains(id) && !deleted.contains(id)),
    );

    var stickersFolderId = remote?.stickersFolderId;
    final images = <String, String>{};
    Set<String>? kept;
    for (final image in all.images) {
      final uploaded = remote?.stickerImages[image.id];
      if (uploaded != null && live.contains(uploaded)) {
        images[image.id] = uploaded;
        continue;
      }
      kept ??= await _stickerStore.fileIds();
      if (!kept.contains(image.id)) continue;
      if (stickersFolderId == null || !live.contains(stickersFolderId)) {
        stickersFolderId = await drive.createFolder(
          _stickersFolderName,
          parent: folderId,
        );
        live.add(stickersFolderId);
      }
      images[image.id] = await drive.upload(
        await _stickerStore.pathOf(image.id, image.format),
        name: image.name,
        parent: stickersFolderId,
        mimeType: image.format.mimeType,
      );
    }
    // Of stickers deleted, so out of the backup too.
    for (final MapEntry(key: id, value: uploaded)
        in remote?.stickerImages.entries ??
            const <MapEntry<String, String>>[]) {
      if (!images.containsKey(id) && live.contains(uploaded)) {
        await drive.trash(uploaded);
      }
    }

    var newFileId = fileId;
    if (!setEquals(all.ids, backedUp.ids)) {
      newFileId = await drive.writeAppFile(
        _stickersName,
        all.toJson(),
        id: fileId,
      );
    }
    return (
      fileId: newFileId,
      folderId: stickersFolderId,
      images: images,
      here: hereIds,
    );
  }

  /// Uploads the user's own fonts the backup hasn't got, and returns what
  /// it holds of them. [live] gets the folder made.
  Future<({String? folderId, Map<String, String> files})> _backUpFonts(
    DriveFiles drive,
    _Manifest? remote, {
    required String folderId,
    required Set<String> live,
  }) async {
    var fontsFolderId = remote?.fontsFolderId;
    final files = {
      for (final MapEntry(key: key, value: fileId)
          in remote?.fonts.entries ?? const <MapEntry<String, String>>[])
        if (live.contains(fileId)) key: fileId,
    };
    for (final key in await _fontStore.keys()) {
      final font = TextFont.fromKey(key);
      if (font == null || font.isGoogle || files.containsKey(key)) continue;
      final path = await _fontStore.pathOf(key);
      if (path == null) continue;
      if (fontsFolderId == null || !live.contains(fontsFolderId)) {
        fontsFolderId = await drive.createFolder(
          _fontsFolderName,
          parent: folderId,
        );
        live.add(fontsFolderId);
      }
      // OpenType files with outlines like PostScript's start so.
      final start = await File(path).openRead(0, 4).expand((b) => b).toList();
      final otf = String.fromCharCodes(start) == 'OTTO';
      files[key] = await drive.upload(
        path,
        name: fileNameFor(font.name, otf ? 'otf' : 'ttf'),
        parent: fontsFolderId,
        mimeType: otf ? 'font/otf' : 'font/ttf',
      );
    }
    return (folderId: fontsFolderId, files: files);
  }

  /// Keeps the backup's fonts that aren't here, downloading them into
  /// [staging]. One that can't be read is left out.
  Future<void> _restoreFonts(
    DriveFiles drive,
    _Manifest manifest,
    String staging,
  ) async {
    final here = (await _fontStore.keys()).toSet();
    var i = 0;
    for (final MapEntry(key: key, value: fileId) in manifest.fonts.entries) {
      if (here.contains(key)) continue;
      final staged = p.join(staging, 'font-${i++}');
      if (!await drive.download(fileId, staged)) continue;
      try {
        final bytes = await File(staged).readAsBytes();
        FontFile(bytes);
        await _fontStore.write(key, bytes);
      } on FormatException {
        continue;
      } on FileSystemException {
        continue;
      }
    }
  }

  /// What the backup in Drive holds, newest first, to pick what to
  /// restore. Throws [DriveBackupException] if it can't be read.
  Future<NotebookFileSummary> contents() => _withDrive((drive, _) async {
    final manifest = await _readManifest(drive);
    if (manifest == null) return const NotebookFileSummary([]);
    final ids = {for (final entry in manifest.notebooks) entry.id};
    final here = {
      if (ids.isNotEmpty)
        for (final row in await (_db.select(
          _db.notebooks,
        )..where((row) => row.id.isIn(ids))).get())
          row.id: _notebookOf(row),
    };
    final notebooks = [
      for (final entry in manifest.notebooks)
        NotebookFileEntry(
          id: entry.id,
          title: entry.title,
          updatedAt: entry.updatedAt,
          existing: here[entry.id],
        ),
    ]..sort((a, b) => b.updatedAt.compareTo(a.updatedAt));
    return NotebookFileSummary(
      notebooks,
      hasSettings: manifest.settingsFileId != null,
    );
  });

  /// Brings notebooks [ids] from the backup in Drive onto this phone, one
  /// at a time, and returns them, with the settings backed up if
  /// [withSettings], to restore. Those here already are replaced by the
  /// backup's copies, or kept along with them, as [existing] says: a kept
  /// copy gets new IDs and a number after its title. [onProgress] is told
  /// how many notebooks are done. Throws [DriveBackupException] if it
  /// fails; the notebooks restored by then stay. The PDFs, images and
  /// recordings of replaced notebooks are left for the other repositories'
  /// cleanups.
  Future<DriveRestore> restore(
    Set<String> ids, {
    required ExistingNotebooks existing,
    bool withSettings = false,
    void Function(int done)? onProgress,
  }) => _oneAtATime(() {
    // Kept for a second try, so nothing is restored twice.
    final restored = <String, Notebook>{};
    Map<String, Object?>? settings;
    return _withDrive((drive, _) async {
      final manifest = await _readManifest(drive);
      if (manifest == null) {
        return (notebooks: <Notebook>[], settings: null, stickers: 0);
      }
      final settingsFileId = manifest.settingsFileId;
      if (withSettings && settings == null && settingsFileId != null) {
        // Read first, so damaged settings stop the restore before it starts.
        final bytes = await drive.read(settingsFileId);
        settings = _parse(
          () => switch (safeJson(jsonDecode(utf8.decode(bytes)))) {
            final Map<String, Object?> json => json,
            _ => throw const FormatException('Settings must be an object'),
          },
        );
      }
      final titles = {
        for (final row in await _db.select(_db.notebooks).get()) row.title,
      };
      final staging = await _staging.create();
      final int stickers;
      try {
        for (final entry in manifest.notebooks) {
          if (!ids.contains(entry.id) || restored.containsKey(entry.id)) {
            continue;
          }
          restored[entry.id] = await _restoreNotebook(
            drive,
            entry,
            staging,
            keepBoth: existing == ExistingNotebooks.keepBoth,
            titles: titles,
          );
          onProgress?.call(restored.length);
        }
        stickers = await _restoreStickers(drive, manifest, staging);
        await _restoreFonts(drive, manifest, staging);
      } finally {
        await _deleteStaging();
      }
      if (settings case final settings?) {
        // As backed up, so the next backup has nothing to send.
        final state = await _readState();
        if (state != null) {
          await _writeState(state.copyWith(settings: jsonEncode(settings)));
        }
      }
      return (
        notebooks: restored.values.toList(),
        settings: settings,
        stickers: stickers,
      );
    });
  });

  /// Adds the backup's stickers that aren't here, downloading their
  /// pictures into [staging], and returns how many it added.
  Future<int> _restoreStickers(
    DriveFiles drive,
    _Manifest manifest,
    String staging,
  ) async {
    final fileId = manifest.stickersFileId;
    if (fileId == null) return 0;
    final bytes = await drive.read(fileId);
    final backedUp = _parse(() => StickerData.fromJson(bytes));
    final here = {
      for (final row in await _db.select(_db.stickers).get()) row.id,
    };
    final missing = backedUp.where((id) => !here.contains(id));
    if (missing.isEmpty) return 0;

    // Files never change, so those here already stay.
    final kept = await _stickerStore.fileIds();
    final pictures = <String, ({ImageFormat format, String path})>{};
    for (final image in missing.images) {
      final uploaded = manifest.stickerImages[image.id];
      if (uploaded == null || kept.contains(image.id)) continue;
      final staged = p.join(
        staging,
        'sticker-${ImageStore.fileName(image.id, image.format)}',
      );
      if (await drive.download(uploaded, staged) &&
          _isPicture(staged, image.format)) {
        pictures[image.id] = (format: image.format, path: staged);
      }
    }
    final added = await _db.transaction(() async {
      final added = await missing.insertNew(_db);
      final state = await _readState();
      if (state != null) {
        // As backed up, so one deleted here later leaves the backup too.
        await _writeState(
          state.copyWith(stickers: {...state.stickers, ...added.ids}),
        );
      }
      return added;
    });
    for (final MapEntry(key: id, value: staged) in pictures.entries) {
      await _stickerStore.moveIn(id, staged.format, staged.path);
    }
    return added.stickers.length;
  }

  /// Restores the notebook [entry] holds, downloading its files into
  /// [staging], and returns it. Its title is added to [titles].
  Future<Notebook> _restoreNotebook(
    DriveFiles drive,
    _Entry entry,
    String staging, {
    required bool keepBoth,
    required Set<String> titles,
  }) async {
    final bytes = await drive.read(entry.dataFileId);
    var data = _parse(() => NotebookData.fromJson(bytes, entry.id));
    final here = await (_db.select(
      _db.notebooks,
    )..where((row) => row.id.equals(entry.id))).getSingleOrNull();
    if (keepBoth && here != null) {
      data = data.copy(
        newId: _uuid.v7,
        title: NotebookData.copyTitle(data.notebook.title, titles),
      );
    }

    // Files never change, so those here already stay. The backup knows
    // them by the IDs they had there.
    final source = data.sourceIds;
    final keptPdfs = await _pdfStore.fileIds();
    final keptAudio = await _recordingStore.finishedIds();
    final pdfs = <String, String>{};
    for (final pdf in data.pdfFiles) {
      final fileId = entry.pdfs[source[pdf.id]];
      if (fileId == null || keptPdfs.contains(pdf.id)) continue;
      final staged = p.join(staging, '${pdf.id}.pdf');
      if (await drive.download(fileId, staged)) pdfs[pdf.id] = staged;
    }
    final audio = <String, String>{};
    for (final recording in data.recordings) {
      final fileId = entry.recordings[source[recording.id]];
      if (fileId == null || keptAudio.contains(recording.id)) continue;
      final staged = p.join(staging, '${recording.id}.m4a');
      if (await drive.download(fileId, staged)) audio[recording.id] = staged;
    }
    Set<String>? keptImages;
    final images = <String, ({ImageFormat format, String path})>{};
    for (final image in data.imageFiles) {
      final fileId = entry.images[source[image.id]];
      if (fileId == null) continue;
      keptImages ??= await _imageStore.fileIds();
      if (keptImages.contains(image.id)) continue;
      final staged = p.join(
        staging,
        ImageStore.fileName(image.id, image.format),
      );
      if (await drive.download(fileId, staged) &&
          _isPicture(staged, image.format)) {
        images[image.id] = (format: image.format, path: staged);
      }
    }

    final notebook = data.notebook;
    await _db.transaction(() async {
      if (here != null && !keepBoth) {
        await (_db.delete(
          _db.notebooks,
        )..where((row) => row.id.equals(here.id))).go();
      }
      await data.insert(_db, withAudio: {...keptAudio, ...audio.keys});
      final state = await _readState();
      if (state != null && notebook.id == entry.id) {
        // As backed up, so the next backup has nothing to send.
        await _writeState(
          state.copyWith(
            notebooks: {
              ...state.notebooks,
              entry.id: jsonTime(notebook.updatedAt),
            },
          ),
        );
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
    titles.add(notebook.title);
    return _notebookOf(notebook);
  }

  Future<void> _deleteStaging() async {
    try {
      await _staging.delete();
    } catch (error, stackTrace) {
      // The next restore deletes it.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'drive backup',
        ),
      );
    }
  }

  /// The backup's `backup.json`; null if there's none.
  Future<_Manifest?> _readManifest(DriveFiles drive) async {
    final id = await drive.findAppFile(_manifestName);
    return id == null ? null : _Manifest.read(await drive.read(id));
  }

  /// Runs [task] with the user's Drive, opening it again once if the
  /// permission ran out meanwhile. Throws [DriveBackupException] if no
  /// account is connected, or it can't be used.
  Future<T> _withDrive<T>(
    Future<T> Function(DriveFiles drive, _State state) task,
  ) async {
    Future<T> once() async {
      final state = await _readState();
      if (state == null) {
        throw const DriveBackupException(DriveBackupProblem.notConnected);
      }
      final drive =
          await _account.openDrive() ??
          (throw const DriveBackupException(DriveBackupProblem.notConnected));
      try {
        return await task(drive, state);
      } finally {
        drive.close();
      }
    }

    try {
      try {
        return await once();
      } on DriveAccessExpired {
        // Opening Drive again gets a fresh permission.
        return await once();
      }
    } on DriveAccessExpired catch (error) {
      throw DriveBackupException(DriveBackupProblem.notConnected, error);
    }
  }

  /// Runs [read] on what the backup holds, turning what isn't as expected
  /// into a [DriveBackupException].
  static T _parse<T>(T Function() read) {
    try {
      return read();
    } on FormatException catch (error) {
      throw DriveBackupException(DriveBackupProblem.damaged, error);
    } on ArgumentError catch (error) {
      // Such as an unknown paper or tool, or points with no bytes.
      throw DriveBackupException(DriveBackupProblem.damaged, error);
    }
  }

  static Notebook _notebookOf(NotebookRow row) => Notebook(
    id: row.id,
    title: row.title,
    createdAt: row.createdAt,
    updatedAt: row.updatedAt,
  );

  /// Backs up [notebook], whose last backup is [entry], if any, and returns
  /// what the backup now holds of it. [live] gets the folders made.
  Future<_Entry> _backUpNotebook(
    DriveFiles drive,
    NotebookRow notebook,
    _Entry? entry, {
    required String folderId,
    required Set<String> live,
    required Set<String> keptPdfs,
    required Set<String> keptAudio,
    required Future<Set<String>> Function() keptImages,
  }) async {
    var notebookFolderId = entry?.folderId;
    if (notebookFolderId == null || !live.contains(notebookFolderId)) {
      notebookFolderId = await drive.createFolder(
        notebook.title,
        parent: folderId,
      );
    } else if (entry!.title != notebook.title) {
      await drive.rename(notebookFolderId, notebook.title);
    }

    final pdfFiles = await (_db.select(
      _db.pdfFiles,
    )..where((row) => row.notebookId.equals(notebook.id))).get();
    final pdfs = <String, String>{};
    for (final pdf in pdfFiles) {
      final uploaded = entry?.pdfs[pdf.id];
      if (uploaded != null && live.contains(uploaded)) {
        pdfs[pdf.id] = uploaded;
      } else if (keptPdfs.contains(pdf.id)) {
        pdfs[pdf.id] = await drive.upload(
          await _pdfStore.pathOf(pdf.id),
          name: pdf.name,
          parent: notebookFolderId,
          mimeType: 'application/pdf',
        );
      }
    }

    final finished =
        await (_db.select(_db.recordings)..where(
              (row) =>
                  row.notebookId.equals(notebook.id) &
                  row.durationMs.isNotNull(),
            ))
            .get();
    var recordingsFolderId = entry?.recordingsFolderId;
    final recordings = <String, String>{};
    for (final recording in finished) {
      if (!keptAudio.contains(recording.id)) continue;
      final uploaded = entry?.recordings[recording.id];
      if (uploaded != null && live.contains(uploaded)) {
        recordings[recording.id] = uploaded;
        continue;
      }
      if (recordingsFolderId == null || !live.contains(recordingsFolderId)) {
        recordingsFolderId = await drive.createFolder(
          _recordingsFolderName,
          parent: notebookFolderId,
        );
        // So the next recording goes into it too.
        live.add(recordingsFolderId);
      }
      recordings[recording.id] = await drive.upload(
        await _recordingStore.pathOf(recording.id),
        name: recordingFileName(recording.startedAt),
        parent: recordingsFolderId,
        mimeType: 'audio/mp4',
      );
    }

    // Only those its pages show: the others are of deleted images.
    var imagesFolderId = entry?.imagesFolderId;
    final images = <String, String>{};
    for (final image in await NotebookData.shownImageFiles(_db, notebook.id)) {
      final uploaded = entry?.images[image.id];
      if (uploaded != null && live.contains(uploaded)) {
        images[image.id] = uploaded;
        continue;
      }
      if (!(await keptImages()).contains(image.id)) continue;
      if (imagesFolderId == null || !live.contains(imagesFolderId)) {
        imagesFolderId = await drive.createFolder(
          _imagesFolderName,
          parent: notebookFolderId,
        );
        live.add(imagesFolderId);
      }
      images[image.id] = await drive.upload(
        await _imageStore.pathOf(image.id, image.format),
        name: image.name,
        parent: imagesFolderId,
        mimeType: image.format.mimeType,
      );
    }

    // Deleted here, so out of the backup too.
    for (final MapEntry(key: id, value: fileId) in [
      ...?entry?.pdfs.entries,
      ...?entry?.images.entries,
      ...?entry?.recordings.entries,
    ]) {
      if (!pdfs.containsKey(id) &&
          !images.containsKey(id) &&
          !recordings.containsKey(id) &&
          live.contains(fileId)) {
        await drive.trash(fileId);
      }
    }

    final changed =
        entry == null || notebook.updatedAt.isAfter(entry.updatedAt);
    var notesFileId = entry?.notesFileId;
    if (_notesPdf case final notesPdf?
        when changed || notesFileId == null || !live.contains(notesFileId)) {
      final old = notesFileId;
      try {
        notesFileId = await drive.upload(
          await notesPdf(notebook.id, notebook.title),
          name: fileNameFor('${notebook.title} notes', 'pdf'),
          parent: notebookFolderId,
          mimeType: 'application/pdf',
        );
        if (old != null && live.contains(old)) await drive.trash(old);
      } on DriveAccessExpired {
        rethrow;
      } on Exception catch (error, stackTrace) {
        // The rest of the backup still goes; it's tried again next time.
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'drive backup',
          ),
        );
      }
    }

    var dataFileId = entry?.dataFileId;
    if (changed) {
      final data = await NotebookData.read(_db, notebook, withAudio: keptAudio);
      dataFileId = await drive.writeAppFile(
        'notebook-${notebook.id}.json',
        data.toJson(),
        id: dataFileId,
      );
    }
    return _Entry(
      id: notebook.id,
      title: notebook.title,
      updatedAt: notebook.updatedAt,
      dataFileId: dataFileId!,
      folderId: notebookFolderId,
      recordingsFolderId: recordingsFolderId,
      imagesFolderId: imagesFolderId,
      notesFileId: notesFileId,
      pdfs: pdfs,
      images: images,
      recordings: recordings,
    );
  }

  Future<_State?> _readState() async {
    final json = await _read(_stateKey);
    return json is Map<String, Object?> ? _State.fromJson(json) : null;
  }

  Future<void> _writeState(_State state) => _write(_stateKey, state.toJson());

  Future<Object?> _read(String key) async {
    final row = await (_db.select(
      _db.settings,
    )..where((row) => row.key.equals(key))).getSingleOrNull();
    return row == null ? null : jsonDecode(row.value);
  }

  Future<void> _write(String key, Object? value) => _db
      .into(_db.settings)
      .insertOnConflictUpdate(SettingRow(key: key, value: jsonEncode(value)));

  Future<T> _oneAtATime<T>(Future<T> Function() task) {
    final result = _busy.then((_) => task());
    _busy = result.then<void>((_) {}, onError: (_) {});
    return result;
  }
}

/// What this phone knows of its backups, kept with the settings: the
/// account they go to, and what was backed up last.
class _State {
  _State({
    required this.account,
    this.lastBackup,
    this.settings,
    this.notebooks = const {},
    this.stickers = const {},
  });

  factory _State.fromJson(Map<String, Object?> json) => _State(
    account: json['account'] as String? ?? '',
    lastBackup: switch (json['lastBackup']) {
      final String time => DateTime.tryParse(time),
      _ => null,
    },
    settings: json['settings'] as String?,
    notebooks: {
      if (json['notebooks'] case final Map<String, Object?> notebooks)
        for (final MapEntry(:key, :value) in notebooks.entries)
          if (value is String) key: value,
    },
    stickers: {
      if (json['stickers'] case final List<Object?> stickers)
        for (final id in stickers)
          if (id is String) id,
    },
  );

  /// The account's email address.
  final String account;
  final DateTime? lastBackup;

  /// The settings backed up, as JSON.
  final String? settings;

  /// When each notebook backed up had last changed, by ID.
  final Map<String, String> notebooks;

  /// The IDs of the stickers here when they were backed up, or restored.
  final Set<String> stickers;

  _State copyWith({
    String? settings,
    Map<String, String>? notebooks,
    Set<String>? stickers,
  }) => _State(
    account: account,
    lastBackup: lastBackup,
    settings: settings ?? this.settings,
    notebooks: notebooks ?? this.notebooks,
    stickers: stickers ?? this.stickers,
  );

  Map<String, Object?> toJson() => {
    'account': account,
    'lastBackup': lastBackup == null ? null : jsonTime(lastBackup!),
    'settings': settings,
    'notebooks': notebooks,
    'stickers': [...stickers],
  };
}

/// `backup.json`: what the backup holds, and where in Drive.
class _Manifest {
  _Manifest({
    required this.updatedAt,
    required this.folderId,
    required this.settingsFileId,
    this.stickersFileId,
    this.stickersFolderId,
    this.stickerImages = const {},
    this.fontsFolderId,
    this.fonts = const {},
    required this.notebooks,
  });

  /// Throws [DriveBackupException] if [bytes] can't be read.
  factory _Manifest.read(Uint8List bytes) {
    try {
      final json = CheckedJson.decode(bytes);
      if (json.string('type') != DriveBackupRepository._type) {
        throw const FormatException('Not a backup');
      }
      final readable =
          json.integerOrNull('minReaderVersion') ?? json.integer('version');
      if (readable > DriveBackupRepository.version) {
        throw DriveBackupException(
          DriveBackupProblem.tooNew,
          'Needs format $readable',
        );
      }
      Map<String, String> files(List<CheckedJson> files) => {
        for (final file in files) file.id('id'): _driveId(file, 'fileId'),
      };
      return _Manifest(
        updatedAt: json.time('updatedAt'),
        folderId: _driveId(json, 'folderId'),
        settingsFileId: _driveIdOrNull(json, 'settingsFileId'),
        // Backups made before stickers were added have none.
        stickersFileId: _driveIdOrNull(json, 'stickersFileId'),
        stickersFolderId: _driveIdOrNull(json, 'stickersFolderId'),
        stickerImages: files(json.objectsOrNone('stickerImages')),
        // Backups made before fonts were added have none.
        fontsFolderId: _driveIdOrNull(json, 'fontsFolderId'),
        fonts: {
          for (final font in json.objectsOrNone('fonts'))
            if (TextFont.fromKey(font.string('key')) case final own?
                when !own.isGoogle)
              own.key: _driveId(font, 'fileId'),
        },
        notebooks: [
          for (final notebook in json.objects('notebooks'))
            _Entry(
              id: notebook.id('id'),
              title: notebook.name('title'),
              updatedAt: notebook.time('updatedAt'),
              dataFileId: _driveId(notebook, 'dataFileId'),
              folderId: _driveId(notebook, 'folderId'),
              recordingsFolderId: _driveIdOrNull(
                notebook,
                'recordingsFolderId',
              ),
              imagesFolderId: _driveIdOrNull(notebook, 'imagesFolderId'),
              notesFileId: _driveIdOrNull(notebook, 'notesFileId'),
              pdfs: files(notebook.objects('pdfs')),
              // Backups made before images were added have none.
              images: files(notebook.objectsOrNone('images')),
              recordings: files(notebook.objects('recordings')),
            ),
        ],
      );
    } on FormatException catch (error) {
      throw DriveBackupException(DriveBackupProblem.damaged, error);
    }
  }

  final DateTime updatedAt;
  final String? folderId;
  final String? settingsFileId;
  final String? stickersFileId;
  final String? stickersFolderId;

  /// The Drive IDs of the files of the stickers' pictures, by their IDs.
  final Map<String, String> stickerImages;
  final String? fontsFolderId;

  /// The Drive IDs of the files of the user's own fonts, by their keys.
  final Map<String, String> fonts;
  final List<_Entry> notebooks;

  Uint8List toJson() => utf8.encode(
    jsonEncode({
      'type': DriveBackupRepository._type,
      'version': DriveBackupRepository.version,
      'minReaderVersion': DriveBackupRepository.minReaderVersion,
      'updatedAt': jsonTime(updatedAt),
      'folderId': folderId,
      'settingsFileId': settingsFileId,
      'stickersFileId': stickersFileId,
      'stickersFolderId': stickersFolderId,
      'stickerImages': [
        for (final MapEntry(:key, :value) in stickerImages.entries)
          {'id': key, 'fileId': value},
      ],
      'fontsFolderId': fontsFolderId,
      'fonts': [
        for (final MapEntry(:key, :value) in fonts.entries)
          {'key': key, 'fileId': value},
      ],
      'notebooks': [
        for (final notebook in notebooks)
          {
            'id': notebook.id,
            'title': notebook.title,
            'updatedAt': jsonTime(notebook.updatedAt),
            'dataFileId': notebook.dataFileId,
            'folderId': notebook.folderId,
            'recordingsFolderId': notebook.recordingsFolderId,
            'imagesFolderId': notebook.imagesFolderId,
            'notesFileId': notebook.notesFileId,
            'pdfs': [
              for (final MapEntry(:key, :value) in notebook.pdfs.entries)
                {'id': key, 'fileId': value},
            ],
            'images': [
              for (final MapEntry(:key, :value) in notebook.images.entries)
                {'id': key, 'fileId': value},
            ],
            'recordings': [
              for (final MapEntry(:key, :value) in notebook.recordings.entries)
                {'id': key, 'fileId': value},
            ],
          },
      ],
    }),
  );

  static final _driveIdPattern = RegExp(r'^[A-Za-z0-9_-]+$');

  static String _driveId(CheckedJson json, String key) {
    final id = json.string(key);
    if (!_driveIdPattern.hasMatch(id)) throw FormatException('$key: $id');
    return id;
  }

  static String? _driveIdOrNull(CheckedJson json, String key) =>
      json.stringOrNull(key) == null ? null : _driveId(json, key);
}

/// A notebook in a backup.
class _Entry {
  _Entry({
    required this.id,
    required this.title,
    required this.updatedAt,
    required this.dataFileId,
    required this.folderId,
    required this.recordingsFolderId,
    required this.imagesFolderId,
    this.notesFileId,
    required this.pdfs,
    required this.images,
    required this.recordings,
  });

  final String id;
  final String title;

  /// When the notebook backed up had last changed.
  final DateTime updatedAt;
  final String dataFileId;
  final String folderId;
  final String? recordingsFolderId;
  final String? imagesFolderId;

  /// The Drive ID of the notebook as a PDF anyone can read.
  final String? notesFileId;

  /// The Drive IDs of its PDFs', images' and recordings' files, by their
  /// IDs.
  final Map<String, String> pdfs;
  final Map<String, String> images;
  final Map<String, String> recordings;
}
