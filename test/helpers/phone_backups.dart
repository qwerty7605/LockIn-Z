import 'dart:async';

import 'package:lockin_z/data/repositories/phone_backup_repository.dart';
import 'package:lockin_z/data/services/backup_place.dart';
import 'package:lockin_z/domain/models/notebook.dart';
import 'package:lockin_z/domain/models/notebook_file.dart';
import 'package:lockin_z/domain/models/phone_backup.dart';
import 'package:lockin_z/domain/models/restored_backup.dart';

/// A folder with backups that aren't real files.
class FakeBackupPlace implements BackupPlace {
  FakeBackupPlace([this.inside = const {}, this.hasCopies = true]);

  /// What each backup holds, or what opening it throws; newest first.
  final Map<BackupFile, Object> inside;

  @override
  final bool hasCopies;

  @override
  Future<List<BackupFile>> backups() async => [...inside.keys];

  @override
  Future<bool> copyBackup(String name, String target) async => true;

  @override
  Future<bool> copyFile(String path, String target) async => hasCopies;
}

/// Stands in for the backups on this device.
class FakePhoneBackups implements PhoneBackupRepository {
  final _changes = StreamController<void>.broadcast();

  @override
  bool isAvailable = true;

  @override
  bool isBackingUp = false;

  var _status = const PhoneBackupStatus(isOn: true);

  /// What [status] says from now on.
  set current(PhoneBackupStatus status) {
    _status = status;
    _changes.add(null);
  }

  @override
  Stream<void> get changes => _changes.stream;

  @override
  Future<PhoneBackupStatus> status() async => _status;

  @override
  Future<void> setOn(bool isOn) async => current = PhoneBackupStatus(
    isOn: isOn,
    last: _status.last,
    size: _status.size,
    notCopied: _status.notCopied,
    problem: _status.problem,
  );

  /// Whether each backup made was asked for, instead of made by itself.
  final made = <bool>[];

  /// What backing up throws, if anything.
  Object? error;

  /// Whether there's nothing in the app to back up.
  var isEmpty = false;

  /// What backing up waits for, if anything.
  Future<void>? wait;

  @override
  Future<bool> backUp({
    required Map<String, Object?> settings,
    bool always = false,
  }) async {
    if (!always && !_status.isOn) return false;
    made.add(always);
    isBackingUp = true;
    _changes.add(null);
    try {
      await wait;
      if (error case final error?) {
        final problem = switch (error) {
          PhoneBackupException(:final problem) => problem,
          _ => PhoneBackupProblem.failed,
        };
        _status = PhoneBackupStatus(
          isOn: _status.isOn,
          last: _status.last,
          problem: problem,
        );
        throw error;
      }
      return !isEmpty;
    } finally {
      isBackingUp = false;
      _changes.add(null);
    }
  }

  /// What [takeEarlier] finds, once.
  EarlierBackup? earlier;

  @override
  Future<EarlierBackup?> takeEarlier() async {
    final found = earlier;
    earlier = null;
    return found;
  }

  @override
  BackupPlace here = FakeBackupPlace();

  /// The folder the user picks, or what asking for it throws; null if they
  /// don't pick any.
  Object? picks;

  /// How many times they were asked for one.
  var asked = 0;

  @override
  Future<BackupPlace?> pickFolder() async {
    asked++;
    final picks = this.picks;
    if (picks is BackupPlace?) return picks;
    throw picks;
  }

  /// Whether [open] left something for [close].
  var isOpen = false;

  @override
  Future<OpenBackup> open(BackupPlace place, BackupFile backup) async {
    final contents = (place as FakeBackupPlace).inside[backup]!;
    if (contents is! NotebookFileSummary) throw contents;
    isOpen = true;
    return OpenBackup(
      place: place,
      file: backup,
      contents: contents,
      path: '/staged/${backup.name}',
    );
  }

  @override
  Future<void> close() async => isOpen = false;

  /// What was brought back: from which backup, which notebooks and how.
  final restored =
      <
        ({
          BackupFile from,
          Set<String> ids,
          ExistingNotebooks existing,
          bool withSettings,
        })
      >[];

  /// How many files the backups' folder is without.
  var missing = 0;

  /// What bringing back throws, if anything.
  Object? restoreError;

  @override
  Future<RestoredBackup> restore(
    OpenBackup backup,
    Set<String> ids, {
    required ExistingNotebooks existing,
    required bool withSettings,
    void Function(int done)? onProgress,
  }) async {
    if (restoreError case final error?) throw error;
    restored.add((
      from: backup.file,
      ids: ids,
      existing: existing,
      withSettings: withSettings,
    ));
    var done = 0;
    for (final _ in ids) {
      onProgress?.call(++done);
      await wait;
    }
    return RestoredBackup(
      notebooks: [
        for (final entry in backup.contents.notebooks)
          if (ids.contains(entry.id))
            Notebook(
              id: entry.id,
              title: entry.title,
              createdAt: entry.updatedAt,
              updatedAt: entry.updatedAt,
            ),
      ],
      settings: withSettings ? const {} : null,
      missing: missing,
    );
  }
}
