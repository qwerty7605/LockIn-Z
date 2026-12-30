import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show PlatformException;
import 'package:path/path.dart' as p;

import '../../domain/models/notebook.dart';
import '../../domain/models/notebook_file.dart';
import '../../domain/models/phone_backup.dart';
import '../../domain/models/restored_backup.dart';
import '../database/app_database.dart';
import '../database/backup_reader.dart';
import '../services/backup_place.dart';
import '../services/phone_folder.dart';
import '../services/staging_folder.dart';
import 'notebook_file_repository.dart';
import 'phone_folder_repository.dart';
import 'schedule_repository.dart';
import 'settings_repository.dart';

/// Backs up every notebook on this device by itself, in the `LockIn Z`
/// folder in Documents, and brings them back from there. It's for when the
/// app gets deleted or its data is damaged; it can't help if the device is
/// lost, which is what Google Drive is for.
///
/// Each day with changes gets a file, replaced as the day goes on, so a
/// mistake noticed late can still be undone. The files hold what's in the
/// app's database: ink, text, study tools, the planner, settings and
/// stickers. PDFs, pictures and recordings would make them huge, so they
/// aren't in them: the files say where their copies are, which
/// [PhoneFolderRepository] keeps in the same folder.
///
/// The app only deletes or replaces backups it made and still remembers.
class PhoneBackupRepository {
  PhoneBackupRepository(
    this._db, {
    required this._files,
    required this._copies,
    required this._folder,
    StagingFolder? staging,
    DateTime Function()? clock,
  }) : _staging = staging ?? StagingFolder.temporary('phone-backup'),
       _clock = clock ?? DateTime.now;

  /// The setting with what's kept between backups: see [_State].
  static const _stateKey = 'phone_backup';

  /// How many days' backups are kept, unless they take more than [_mostBytes]
  /// together. Even then, [_leastKept] stay.
  static const mostKept = 7;
  static const _mostBytes = 300 << 20;
  static const _leastKept = 2;

  final AppDatabase _db;
  final NotebookFileRepository _files;
  final PhoneFolderRepository _copies;
  final BackupFolder _folder;

  /// Where a backup being looked at is copied to.
  final StagingFolder _staging;
  final DateTime Function() _clock;

  final _changes = StreamController<void>.broadcast();
  Future<void> _busy = Future.value();
  bool _isBackingUp = false;

  /// Whether devices like this one can keep backups: iOS has no folder for
  /// them that stays when the app is deleted.
  bool get isAvailable => _folder.isAvailable;

  /// Fires when a backup starts or ends, or it's turned on or off.
  Stream<void> get changes => _changes.stream;

  bool get isBackingUp => _isBackingUp;

  Future<T> _oneAtATime<T>(Future<T> Function() work) {
    final done = _busy.then((_) => work());
    _busy = done.then((_) {}, onError: (_) {});
    return done;
  }

  Future<PhoneBackupStatus> status() async {
    final state = await _readState();
    final kept = [
      for (final backup in state.kept)
        if (await _isHere(backup)) backup,
    ];
    return PhoneBackupStatus(
      isOn: state.isOn,
      last: kept.lastOrNull?.file,
      size: _sizeOf(kept),
      notCopied: state.notCopied,
      problem: state.problem,
    );
  }

  /// Turns backing up by itself on or off. Backups made before stay.
  Future<void> setOn(bool isOn) async {
    await _changeState((state) => state.copyWith(isOn: isOn));
    _changes.add(null);
  }

  /// Backs up every notebook, along with [settings], if anything changed
  /// since the last backup. While it's turned off, only if [always].
  /// Returns whether everything is backed up now. Throws
  /// [PhoneBackupException] if it fails.
  Future<bool> backUp({
    required Map<String, Object?> settings,
    bool always = false,
  }) => _oneAtATime(() async {
    if (!always && !(await _readState()).isOn) return false;
    _isBackingUp = true;
    _changes.add(null);
    try {
      final isBackedUp = await _backUp(settings);
      await _changeState((state) => state.copyWith(problem: () => null));
      return isBackedUp;
    } catch (error, stackTrace) {
      final problem = _problemOf(error);
      await _changeState((state) => state.copyWith(problem: () => problem));
      Error.throwWithStackTrace(
        PhoneBackupException(problem, error),
        stackTrace,
      );
    } finally {
      _isBackingUp = false;
      _changes.add(null);
    }
  });

  Future<bool> _backUp(Map<String, Object?> settings) async {
    try {
      // So the folder is there, and the backup says where the copies are now.
      await _copies.update();
    } catch (error, stackTrace) {
      // What's drawn and written matters more than one PDF's copy.
      _report(error, stackTrace);
    }
    final copies = await _copies.copies();
    if (copies == null) {
      throw const PhoneBackupException(PhoneBackupProblem.notAllowed);
    }
    if (await _hasNothing()) return false;

    await _forgetGone();
    final state = await _readState();
    final last = state.kept.lastOrNull;
    final lastPath = last == null ? null : await _folder.pathOf(last.file.name);
    final path = await _newPath(size: 2 * (last?.file.size ?? 0));
    if (path == null) {
      throw const PhoneBackupException(PhoneBackupProblem.notAllowed);
    }
    final BackupPrint? print;
    try {
      print = await _files.writeBackup(
        path,
        settings: settings,
        copies: copies.paths,
        earlier: switch ((lastPath, state.print)) {
          (final path?, final print?) => (path: path, print: print),
          _ => null,
        },
      );
    } catch (_) {
      await _folder.discard(path);
      rethrow;
    }
    if (print == null) {
      await _changeState((state) => state.copyWith(notCopied: copies.missing));
      return true;
    }

    final now = _clock();
    final hasNotebooks = print.notebooks.isNotEmpty;
    // Never in place of one with notebooks, if there are none now.
    final isReplaced =
        last != null &&
        _dayOf(last.file.savedAt) == _dayOf(now) &&
        (hasNotebooks || !last.hasNotebooks);
    final file = await _folder.keep(
      path,
      savedAt: now,
      replacing: isReplaced ? last.file.name : null,
    );
    final stamp = await _folder.stampOf(file.name);
    await _changeState(
      (state) => state.copyWith(
        kept: [
          for (final kept in state.kept)
            if (kept.file.name != file.name) kept,
          _Kept(file, stamp: stamp ?? '', hasNotebooks: hasNotebooks),
        ],
        print: () => print,
        notCopied: copies.missing,
      ),
    );
    await _deleteOld();
    return true;
  }

  /// Whether [backup] is still there, and nothing else was put in its place:
  /// the user may do with them what they like.
  Future<bool> _isHere(_Kept backup) async =>
      await _folder.stampOf(backup.file.name) == backup.stamp;

  /// Forgets the backups that aren't there any more.
  Future<void> _forgetGone() async {
    final kept = (await _readState()).kept;
    final gone = {
      for (final backup in kept)
        if (!await _isHere(backup)) backup.file.name,
    };
    if (gone.isEmpty) return;
    await _changeState(
      (state) => state.copyWith(
        kept: [
          for (final backup in state.kept)
            if (!gone.contains(backup.file.name)) backup,
        ],
        // It's the last one's.
        print: gone.contains(kept.last.file.name) ? () => null : null,
      ),
    );
  }

  /// Where to write a backup of about [size] bytes. If there's too little
  /// room, older ones make way.
  Future<String?> _newPath({required int size}) async {
    while (true) {
      try {
        return await _folder.newPath(size: size);
      } on PhoneFullException {
        if (!await _deleteOldest(leaving: 1)) rethrow;
      }
    }
  }

  Future<void> _deleteOld() async {
    while (true) {
      final kept = (await _readState()).kept;
      final int leaving;
      if (kept.length > mostKept) {
        leaving = mostKept;
      } else if (_sizeOf(kept) > _mostBytes) {
        leaving = _leastKept;
      } else {
        return;
      }
      if (!await _deleteOldest(leaving: leaving)) return;
    }
  }

  /// Deletes the oldest backup if there are more than [leaving], but never
  /// the last one with notebooks. Returns whether it did.
  Future<bool> _deleteOldest({required int leaving}) async {
    final kept = (await _readState()).kept;
    if (kept.length <= leaving) return false;
    final best = kept.where((backup) => backup.hasNotebooks).lastOrNull;
    final oldest = kept.where((backup) => backup != best).firstOrNull;
    if (oldest == null) return false;
    await _folder.delete(oldest.file.name);
    await _changeState(
      (state) => state.copyWith(
        kept: [
          for (final backup in state.kept)
            if (backup.file.name != oldest.file.name) backup,
        ],
      ),
    );
    return true;
  }

  /// Whether there's nothing yet that a backup could bring back. The notebook
  /// to try things in is nothing either until something is written in it.
  Future<bool> _hasNothing() async {
    final practice = (await SettingsRepository(_db).practice()).notebookId;
    final notebooks = _db.select(_db.notebooks)
      ..where(
        (n) =>
            n.id.equals(practice ?? '').not() |
            n.updatedAt.equalsExp(n.createdAt).not(),
      )
      ..limit(1);
    if (await notebooks.getSingleOrNull() != null) return false;
    for (final table in [_db.stickers, _db.planItems]) {
      final first = await (_db.select(
        table as TableInfo<Table, Object?>,
      )..limit(1)).getSingleOrNull();
      if (first != null) return false;
    }
    return (await ScheduleRepository(_db).schedules()).isEmpty;
  }

  /// The backup on this device from before the app was installed, to ask
  /// whether to bring it back. That's asked once, and only while there's
  /// nothing in the app. Null if there's none.
  Future<EarlierBackup?> takeEarlier() async {
    final state = await _readState();
    if (state.askedAboutEarlier || state.kept.isNotEmpty) return null;
    if (!await _hasNothing()) return null;
    final earlier = await _findEarlier();
    if (earlier != null) {
      await _changeState((state) => state.copyWith(askedAboutEarlier: true));
    }
    return earlier;
  }

  Future<EarlierBackup?> _findEarlier() async {
    // Those the app can see it can open too: only its data was deleted, or
    // Android is old enough to show it every file.
    if (await _folder.backups() case [final newest, ...]) {
      return EarlierBackup(savedAt: newest.savedAt, canRead: true);
    }
    final day = await _folder.newestDay(_clock());
    return day == null ? null : EarlierBackup(savedAt: day, canRead: false);
  }

  /// The `LockIn Z` folder on this device, as far as the app can open what's
  /// in it.
  BackupPlace get here => _folder;

  /// Has the user pick a `LockIn Z` folder, which lets the app open all of
  /// it. Null if they didn't. Throws [PlatformException] if the device can't
  /// ask.
  Future<BackupPlace?> pickFolder() => PickedFolder.pick();

  /// Opens [backup] in [place], to see what's in it and [restore] it. Only
  /// one is open at a time. Throws [NotebookFileException] if it can't be
  /// read.
  Future<OpenBackup> open(BackupPlace place, BackupFile backup) =>
      _oneAtATime(() async {
        final path = p.join(
          await _staging.create(),
          'backup.${NotebookFile.extension}',
        );
        if (!await place.copyBackup(backup.name, path)) {
          throw const NotebookFileException(
            NotebookFileProblem.unreadable,
            'Gone',
          );
        }
        return OpenBackup(
          place: place,
          file: backup,
          contents: await _files.readSummary(path),
          path: path,
        );
      });

  /// Deletes what [open] copied.
  Future<void> close() => _oneAtATime(_staging.delete);

  /// Brings back the notebooks [ids] in [backup], one at a time, with their
  /// PDFs, images and recordings from the same folder, and adds the stickers
  /// and fonts that aren't here. Notebooks here already are replaced, or
  /// kept along with them, as [existing] says. [onProgress] is told how many
  /// are done. The settings to restore come with them if [withSettings].
  ///
  /// Throws [NotebookFileException] if the backup can't be read; what was
  /// brought back by then stays.
  Future<RestoredBackup> restore(
    OpenBackup backup,
    Set<String> ids, {
    required ExistingNotebooks existing,
    required bool withSettings,
    void Function(int done)? onProgress,
  }) => _oneAtATime(() async {
    final settings = withSettings
        ? await _files.readSettings(backup.path)
        : null;
    final titles = {
      for (final row in await _db.select(_db.notebooks).get()) row.title,
    };
    final notebooks = <Notebook>[];
    var missing = 0;
    for (final NotebookFileEntry(:id) in backup.contents.notebooks) {
      if (!ids.contains(id)) continue;
      final restored = await _files.restoreNotebook(
        backup.path,
        id,
        keepBoth: existing == ExistingNotebooks.keepBoth,
        titles: titles,
        copyFile: backup.place.copyFile,
      );
      notebooks.add(restored.notebook);
      missing += restored.missing;
      onProgress?.call(notebooks.length);
    }
    final stickers = await _files.restoreStickers(backup.path);
    await _files.restoreFonts(backup.path);
    return RestoredBackup(
      notebooks: notebooks,
      settings: settings,
      stickers: stickers,
      missing: missing,
    );
  });

  static DateTime _dayOf(DateTime time) {
    final local = time.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  static int _sizeOf(List<_Kept> kept) =>
      kept.fold(0, (size, backup) => size + backup.file.size);

  static PhoneBackupProblem _problemOf(Object error) => switch (error) {
    PhoneBackupException(:final problem) => problem,
    PhoneFullException() => PhoneBackupProblem.full,
    // Android's number for a device with no room left.
    FileSystemException(osError: OSError(errorCode: 28)) =>
      PhoneBackupProblem.full,
    _ => PhoneBackupProblem.failed,
  };

  Future<_State> _readState() async {
    final row = await (_db.select(
      _db.settings,
    )..where((row) => row.key.equals(_stateKey))).getSingleOrNull();
    if (row == null) return const _State();
    try {
      return _State.fromJson(jsonDecode(row.value));
    } on FormatException {
      return const _State();
    }
  }

  Future<void> _changeState(_State Function(_State state) change) =>
      _db.transaction(
        () async => _db
            .into(_db.settings)
            .insertOnConflictUpdate(
              SettingRow(
                key: _stateKey,
                value: jsonEncode(change(await _readState()).toJson()),
              ),
            ),
      );

  static void _report(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'backup',
      ),
    );
  }
}

/// A backup that's open, to see what's in it and bring it back.
class OpenBackup {
  const OpenBackup({
    required this.place,
    required this.file,
    required this.contents,
    required this.path,
  });

  /// The folder it's in, with the copies of PDFs, images and recordings.
  final BackupPlace place;
  final BackupFile file;
  final NotebookFileSummary contents;

  /// Where the copy is that's read.
  final String path;
}

/// What's remembered between backups.
class _State {
  const _State({
    this.isOn = true,
    this.kept = const [],
    this.print,
    this.notCopied = 0,
    this.problem,
    this.askedAboutEarlier = false,
  });

  factory _State.fromJson(Object? json) => switch (json) {
    final Map<String, Object?> json => _State(
      isOn: json['isOn'] != false,
      kept: [
        if (json['kept'] case final List<Object?> kept)
          for (final backup in kept) ?_Kept.fromJson(backup),
      ],
      print: BackupPrint.fromJson(json['print']),
      notCopied: switch (json['notCopied']) {
        final int count => count,
        _ => 0,
      },
      problem: PhoneBackupProblem.values.asNameMap()[json['problem']],
      askedAboutEarlier: json['askedAboutEarlier'] == true,
    ),
    _ => const _State(),
  };

  /// Whether backups are made by themselves.
  final bool isOn;

  /// The backups the app made that are still there, oldest first.
  final List<_Kept> kept;

  /// What tells the last of [kept] from one made after any change.
  final BackupPrint? print;

  /// How many files had no copy in the folder when it was last backed up.
  final int notCopied;

  /// Why the last backup failed; null if it didn't.
  final PhoneBackupProblem? problem;

  /// Whether the user was asked about a backup from before the app was
  /// installed.
  final bool askedAboutEarlier;

  _State copyWith({
    bool? isOn,
    List<_Kept>? kept,
    BackupPrint? Function()? print,
    int? notCopied,
    PhoneBackupProblem? Function()? problem,
    bool? askedAboutEarlier,
  }) => _State(
    isOn: isOn ?? this.isOn,
    kept: kept ?? this.kept,
    print: print == null ? this.print : print(),
    notCopied: notCopied ?? this.notCopied,
    problem: problem == null ? this.problem : problem(),
    askedAboutEarlier: askedAboutEarlier ?? this.askedAboutEarlier,
  );

  Map<String, Object?> toJson() => {
    'isOn': isOn,
    'kept': [for (final backup in kept) backup.toJson()],
    'print': ?print?.toJson(),
    'notCopied': notCopied,
    'problem': ?problem?.name,
    'askedAboutEarlier': askedAboutEarlier,
  };
}

/// A backup the app made.
class _Kept {
  const _Kept(this.file, {required this.stamp, required this.hasNotebooks});

  static _Kept? fromJson(Object? json) => switch (json) {
    {
      'name': final String name,
      'savedAt': final String savedAt,
      'size': final int size,
      'stamp': final String stamp,
      'hasNotebooks': final bool hasNotebooks,
    } =>
      switch (DateTime.tryParse(savedAt)) {
        final time? => _Kept(
          BackupFile(name: name, savedAt: time, size: size),
          stamp: stamp,
          hasNotebooks: hasNotebooks,
        ),
        null => null,
      },
    _ => null,
  };

  final BackupFile file;

  /// See [BackupFolder.stampOf].
  final String stamp;
  final bool hasNotebooks;

  Map<String, Object?> toJson() => {
    'name': file.name,
    'savedAt': file.savedAt.toUtc().toIso8601String(),
    'size': file.size,
    'stamp': stamp,
    'hasNotebooks': hasNotebooks,
  };
}
