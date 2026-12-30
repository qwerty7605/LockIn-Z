import 'package:flutter/services.dart';

import '../../../data/repositories/phone_backup_repository.dart';
import '../../../data/services/backup_place.dart';
import '../../../data/services/phone_folder.dart';
import '../../../domain/models/notebook_file.dart';
import '../../../domain/models/phone_backup.dart';
import '../../../domain/models/restored_backup.dart';
import 'restore_view_model.dart';

/// Why notebooks can't be brought back from a folder on this device.
enum PhoneRestoreProblem {
  /// The backup is damaged, isn't one, or is gone.
  unreadable,

  /// It was made by a newer version of the app.
  tooNew,

  /// There's too little room for what's in it.
  full,

  /// The device has no screen for picking a folder.
  cannotPick,

  /// Something else went wrong.
  failed,
}

/// The restore screen for the backups on this device: the days there are
/// backups of, in the app's own folder or one the user picks.
class PhoneRestoreViewModel extends RestoreViewModel<PhoneRestoreProblem> {
  /// Has the user pick the folder at once if [picksFolder].
  PhoneRestoreViewModel({
    required this._phoneBackupRepository,
    required super.settingsRepository,
    required super.plannerRepository,
    required super.reminderRepository,
    super.coverRepository,
    super.schedulePhotoRepository,
    required super.pdfRepository,
    required super.recordingRepository,
    required super.imageRepository,
    this._picksFolder = false,
  });

  final PhoneBackupRepository _phoneBackupRepository;
  bool _picksFolder;

  late BackupPlace _place = _phoneBackupRepository.here;
  bool _hasPicked = false;
  List<BackupFile>? _backups;
  BackupFile? _backup;
  OpenBackup? _open;

  /// The backups in the folder, newest first.
  List<BackupFile> get backups => _backups ?? const [];

  /// The one shown; null if there's none.
  BackupFile? get backup => _backup;

  /// Whether the folder is one the user picked.
  bool get hasPicked => _hasPicked;

  /// Whether PDFs, pictures and recordings can't come along, because the
  /// user picked the folder with the backups instead of the one it's in.
  bool get isWithoutFiles =>
      backup != null && !_place.hasCopies && contents.filesElsewhere > 0;

  @override
  Future<NotebookFileSummary> readContents() async {
    if (_picksFolder) {
      _picksFolder = false;
      await _pick();
    }
    final backups = _backups ??= await _place.backups();
    _open = null;
    _backup ??= backups.firstOrNull;
    if (_backup case final backup?) {
      return (_open = await _phoneBackupRepository.open(
        _place,
        backup,
      )).contents;
    }
    return const NotebookFileSummary([]);
  }

  /// Shows what's in [backup] instead.
  Future<void> show(BackupFile backup) {
    _backup = backup;
    return load();
  }

  /// Has the user pick a folder to look in instead.
  Future<void> pickFolder() {
    _picksFolder = true;
    return load();
  }

  Future<void> _pick() async {
    final place = await _phoneBackupRepository.pickFolder();
    // They changed their mind, so what was there stays.
    if (place == null) return;
    _place = place;
    _hasPicked = true;
    _backups = null;
    _backup = null;
  }

  @override
  Future<RestoredBackup> bringBack(
    Set<String> ids, {
    required ExistingNotebooks existing,
    required bool withSettings,
    required void Function(int done) onProgress,
  }) => _phoneBackupRepository.restore(
    _open!,
    ids,
    existing: existing,
    withSettings: withSettings,
    onProgress: onProgress,
  );

  @override
  PhoneRestoreProblem? problemOf(Object error) => switch (error) {
    NotebookFileException(problem: NotebookFileProblem.tooNew) =>
      PhoneRestoreProblem.tooNew,
    NotebookFileException() => PhoneRestoreProblem.unreadable,
    PhoneFullException() => PhoneRestoreProblem.full,
    PlatformException(code: 'not_picked') => PhoneRestoreProblem.cannotPick,
    _ => null,
  };

  @override
  PhoneRestoreProblem get unknownProblem => PhoneRestoreProblem.failed;

  @override
  void dispose() {
    _phoneBackupRepository.close().ignore();
    super.dispose();
  }
}
