import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;

import '../database/app_database.dart';
import '../services/backup_place.dart';
import '../services/device_permissions.dart';
import '../services/file_names.dart';
import '../services/image_store.dart';
import '../services/pdf_store.dart';
import '../services/phone_folder.dart';
import '../services/recording_store.dart';

/// Keeps copies of every notebook's PDFs, images and recordings in the
/// [PhoneFolder], in folders named after the notebooks, so the user finds
/// them with any app. The app itself only uses the files it keeps privately.
///
/// The copies follow the app: they come and go with its files, and move when
/// a notebook is renamed. What the user does there stays: a copy they delete
/// doesn't come back, unless they delete the whole folder or ask for it with
/// [copyAgain].
class PhoneFolderRepository {
  PhoneFolderRepository(
    this._db,
    this._pdfStore,
    this._recordingStore,
    this._imageStore, {
    PhoneFolder? folder,
    this._permissions = const DevicePermissions(),
  }) : _folder = folder ?? PhoneFolder();

  /// The settings that say where the copies are: this, then a notebook's ID.
  static const _copiesKey = 'phone_folder:';

  final AppDatabase _db;
  final PdfStore _pdfStore;
  final RecordingStore _recordingStore;
  final ImageStore _imageStore;
  final PhoneFolder _folder;
  final DevicePermissions _permissions;

  Future<void>? _updating;
  bool _isOutdated = false;
  bool _copiesDeleted = false;

  /// Asks the user whether the app may keep files in the folder, on devices
  /// that ask.
  Future<void> requestAccess() => _permissions.requestFiles();

  /// Opens the app's page in the device's settings, where the user can allow
  /// it after saying no.
  Future<void> openSettings() => _permissions.openSettings();

  /// Brings the copies up to date, if the app may keep files in the folder.
  /// Files there's no room for now are copied once there is.
  Future<void> update() {
    _isOutdated = true;
    return _updating ??= _updateWhileOutdated().whenComplete(
      () => _updating = null,
    );
  }

  /// Brings the copies up to date, also those the user deleted.
  Future<void> copyAgain() {
    _copiesDeleted = true;
    return update();
  }

  /// Where in the folder the copy of each file is, by the file's ID, and how
  /// many files have none: the user deleted it, or there was no room for it.
  /// Null where the app may not keep files.
  Future<({Map<String, String> paths, int missing})?> copies() async {
    if (!await _folder.open()) return null;
    final paths = <String, String>{};
    var missing = 0;
    final copies = await _readCopies();
    for (final MapEntry(key: id, value: file) in (await _files()).entries) {
      final path = copies[file.notebookId]?.paths[id];
      if (path != null && await _folder.has(path)) {
        paths[id] = path;
      } else {
        missing++;
      }
    }
    return (paths: paths, missing: missing);
  }

  Future<void> _updateWhileOutdated() async {
    while (_isOutdated) {
      _isOutdated = false;
      await _updateOnce();
    }
  }

  Future<void> _updateOnce() async {
    if (!await _folder.open()) return;
    // Either the user deleted it, or the settings came from another device.
    if (_folder.isNew) await _forgetCopies();

    final titles = {
      for (final row in await _db.select(_db.notebooks).get())
        row.id: row.title,
    };
    final files = await _files();
    final copies = await _readCopies();
    if (_copiesDeleted) {
      _copiesDeleted = false;
      await _forgetDeleted(copies);
    }
    await _deleteOld(copies, files);
    await _followTitles(copies, titles);
    await _copyNew(copies, files, titles);
  }

  /// The files to copy, by ID.
  Future<Map<String, _File>> _files() async {
    final pdfs = await _db.select(_db.pdfFiles).get();
    final recordings = await (_db.select(
      _db.recordings,
    )..where((row) => row.durationMs.isNotNull())).get();
    // Only those on pages: the others are of deleted images.
    final shown = _db.selectOnly(_db.pageImages)
      ..addColumns([_db.pageImages.imageFileId]);
    final images = await (_db.select(
      _db.imageFiles,
    )..where((row) => row.id.isInQuery(shown))).get();

    final keptPdfs = await _pdfStore.fileIds();
    final keptRecordings = await _recordingStore.finishedIds();
    final keptImages = await _imageStore.fileIds();
    return {
      for (final pdf in pdfs)
        if (keptPdfs.contains(pdf.id))
          pdf.id: _File(
            notebookId: pdf.notebookId,
            source: await _pdfStore.pathOf(pdf.id),
            name: fileNameFor(pdf.name, 'pdf'),
          ),
      for (final recording in recordings)
        if (keptRecordings.contains(recording.id))
          recording.id: _File(
            notebookId: recording.notebookId,
            source: await _recordingStore.pathOf(recording.id),
            name: p.join('Recordings', recordingFileName(recording.startedAt)),
          ),
      for (final image in images)
        if (keptImages.contains(image.id))
          image.id: _File(
            notebookId: image.notebookId,
            source: await _imageStore.pathOf(image.id, image.format),
            name: p.join(
              'Images',
              fileNameFor(image.name, image.format.extension),
            ),
          ),
    };
  }

  /// Deletes the copies of files the app no longer has.
  Future<void> _deleteOld(
    Map<String, _Copies> copies,
    Map<String, _File> files,
  ) async {
    for (final MapEntry(key: notebookId, value: kept) in copies.entries) {
      for (final MapEntry(key: id, value: path) in [...kept.paths.entries]) {
        if (files.containsKey(id)) continue;
        await _folder.delete(path);
        kept.paths.remove(id);
        await _writeCopies(notebookId, kept);
      }
    }
    // Their folders are free for other notebooks now.
    copies.removeWhere((_, kept) => kept.paths.isEmpty);
  }

  /// Forgets the copies the user deleted, so their files are copied again.
  Future<void> _forgetDeleted(Map<String, _Copies> copies) async {
    for (final MapEntry(key: notebookId, value: kept) in copies.entries) {
      for (final MapEntry(key: id, value: path) in [...kept.paths.entries]) {
        if (!await _folder.has(path)) kept.paths.remove(id);
      }
      await _writeCopies(notebookId, kept);
    }
    copies.removeWhere((_, kept) => kept.paths.isEmpty);
  }

  /// Moves the copies of renamed notebooks to folders with the new names.
  Future<void> _followTitles(
    Map<String, _Copies> copies,
    Map<String, String> titles,
  ) async {
    for (final MapEntry(key: notebookId, value: kept) in copies.entries) {
      final title = titles[notebookId];
      if (title == null || title == kept.title) continue;
      // Android's storage sees no difference between upper and lower case,
      // so a folder keeps the one it has.
      if (folderNameFor(title).toLowerCase() !=
          folderNameFor(kept.title).toLowerCase()) {
        final folder = _freeFolder(title, copies);
        for (final MapEntry(key: id, value: path) in [...kept.paths.entries]) {
          kept.paths[id] = await _folder.move(
            path,
            p.joinAll([folder, ...p.split(path).skip(1)]),
            taken: kept.takenPaths,
          );
          await _writeCopies(notebookId, kept);
        }
        kept.folder = folder;
      }
      // Last, so a move that's cut off goes on the next time.
      kept.title = title;
      await _writeCopies(notebookId, kept);
    }
  }

  /// Copies the files that aren't there yet, and weren't there before.
  Future<void> _copyNew(
    Map<String, _Copies> copies,
    Map<String, _File> files,
    Map<String, String> titles,
  ) async {
    (Object, StackTrace)? problem;
    for (final MapEntry(key: id, value: file) in files.entries) {
      final title = titles[file.notebookId];
      // Added since the notebooks were read: the next update gets it.
      if (title == null) continue;
      final kept = copies[file.notebookId] ??= _Copies(
        title: title,
        folder: _freeFolder(title, copies),
        paths: {},
      );
      if (kept.paths.containsKey(id)) continue;
      try {
        kept.paths[id] = await _folder.save(
          file.source,
          p.join(kept.folder, file.name),
          taken: kept.takenPaths,
        );
      } on PhoneFullException {
        return;
      } on FileSystemException catch (error, stackTrace) {
        // Such as a file deleted meanwhile. The others still go.
        problem ??= (error, stackTrace);
        continue;
      }
      await _writeCopies(file.notebookId, kept);
    }
    if (problem case (final error, final stackTrace)?) {
      Error.throwWithStackTrace(error, stackTrace);
    }
  }

  /// A folder for a notebook called [title] that nothing else has: no other
  /// notebook, and not the backups.
  static String _freeFolder(String title, Map<String, _Copies> copies) {
    final taken = {
      BackupPlace.folder.toLowerCase(),
      for (final kept in copies.values) kept.folder.toLowerCase(),
    };
    final name = folderNameFor(title);
    var folder = name;
    for (var number = 2; taken.contains(folder.toLowerCase()); number++) {
      folder = '$name ($number)';
    }
    return folder;
  }

  /// Where the copies are, by the ID of their notebook.
  Future<Map<String, _Copies>> _readCopies() async {
    final rows = await (_db.select(
      _db.settings,
    )..where((row) => row.key.like('$_copiesKey%'))).get();
    return {
      for (final row in rows)
        row.key.substring(_copiesKey.length): _Copies.fromJson(
          jsonDecode(row.value) as Map<String, Object?>,
        ),
    };
  }

  Future<void> _writeCopies(String notebookId, _Copies copies) async {
    final key = '$_copiesKey$notebookId';
    if (copies.paths.isEmpty) {
      await (_db.delete(
        _db.settings,
      )..where((row) => row.key.equals(key))).go();
    } else {
      await _db
          .into(_db.settings)
          .insertOnConflictUpdate(
            SettingRow(key: key, value: jsonEncode(copies.toJson())),
          );
    }
  }

  Future<void> _forgetCopies() => (_db.delete(
    _db.settings,
  )..where((row) => row.key.like('$_copiesKey%'))).go();
}

/// A file to copy: where the app keeps it, and its name in its notebook's
/// folder.
class _File {
  const _File({
    required this.notebookId,
    required this.source,
    required this.name,
  });

  final String notebookId;
  final String source;
  final String name;
}

/// The copies of one notebook's files.
class _Copies {
  _Copies({required this.title, required this.folder, required this.paths});

  factory _Copies.fromJson(Map<String, Object?> json) => _Copies(
    title: json['title']! as String,
    folder: json['folder']! as String,
    paths: (json['paths']! as Map<String, Object?>).cast(),
  );

  /// The title the [folder] is named after.
  String title;

  /// Where new copies go. Older ones may be elsewhere, if they couldn't be
  /// moved when the notebook was renamed.
  String folder;

  /// Where each file's copy is, by the file's ID.
  final Map<String, String> paths;

  Set<String> get takenPaths => {
    for (final path in paths.values) path.toLowerCase(),
  };

  Map<String, Object?> toJson() => {
    'title': title,
    'folder': folder,
    'paths': paths,
  };
}
