import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/cover_repository.dart';
import '../../../data/repositories/notebook_file_repository.dart';
import '../../../data/repositories/phone_backup_repository.dart';
import '../../../data/repositories/phone_folder_repository.dart';
import '../../../data/repositories/recording_repository.dart';
import '../../../data/repositories/schedule_photo_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../domain/models/phone_backup.dart';

/// The backup screen: how the backup on this device stands, and the other
/// ways to keep notebooks safe.
class BackupViewModel extends ChangeNotifier {
  BackupViewModel({
    required this._phoneBackupRepository,
    required this._phoneFolderRepository,
    required this._notebookFileRepository,
    required this._recordingRepository,
    required this._settingsRepository,
    this._coverRepository,
    this._schedulePhotoRepository,
  }) {
    _subscription = _phoneBackupRepository.changes.listen((_) => _load());
    _load();
  }

  final PhoneBackupRepository _phoneBackupRepository;
  final PhoneFolderRepository _phoneFolderRepository;
  final NotebookFileRepository _notebookFileRepository;
  final RecordingRepository _recordingRepository;
  final SettingsRepository _settingsRepository;
  final CoverRepository? _coverRepository;
  final SchedulePhotoRepository? _schedulePhotoRepository;
  late final StreamSubscription<void> _subscription;
  bool _isDisposed = false;

  PhoneBackupStatus? _status;
  bool _isCopying = false;
  bool _isMakingFile = false;

  /// Whether this device can keep backups by itself.
  bool get isAvailable => _phoneBackupRepository.isAvailable;

  /// How the backup on this device stands; null until that's read.
  PhoneBackupStatus? get status => _status;

  bool get isBackingUp => _phoneBackupRepository.isBackingUp || _isCopying;

  /// Whether a file with everything in it is being made.
  bool get isMakingFile => _isMakingFile;

  Future<void> _load() async {
    try {
      final status = await _phoneBackupRepository.status();
      if (_isDisposed) return;
      _status = status;
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
    if (!_isDisposed) notifyListeners();
  }

  /// Turns backing up by itself on or off.
  Future<void> setOn(bool isOn) => _phoneBackupRepository.setOn(isOn);

  /// Backs up now, if anything changed since the last time. Returns false
  /// if there's nothing to back up yet. Throws [PhoneBackupException] if it
  /// fails.
  Future<bool> backUpNow() async {
    // Asks only where Android does, and only if the user may still say yes.
    await _phoneFolderRepository.requestAccess();
    return _phoneBackupRepository.backUp(
      settings: await _userSettings(),
      always: true,
    );
  }

  /// Opens the device's settings, where the user can let the app keep files.
  Future<void> openSettings() => _phoneFolderRepository.openSettings();

  /// Copies the PDFs, pictures and recordings to the folder again whose
  /// copies the user deleted. Throws [PhoneBackupException] if it fails.
  Future<void> copyAgain() async {
    _isCopying = true;
    notifyListeners();
    try {
      await _phoneFolderRepository.copyAgain();
      await backUpNow();
    } finally {
      _isCopying = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  /// Writes every notebook and the user's settings to a backup file to
  /// share, and returns its path. Recordings cut off by a crash are
  /// finished first, so they go with it. Returns null while another file
  /// is being made.
  Future<String?> makeFile() async {
    if (_isMakingFile) return null;
    _isMakingFile = true;
    notifyListeners();
    try {
      try {
        await _recordingRepository.finishCutOff();
      } catch (error, stackTrace) {
        // The finished recordings still go with it.
        _report(error, stackTrace);
      }
      return await _notebookFileRepository.exportEverything(
        settings: await _userSettings(),
      );
    } finally {
      _isMakingFile = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  Future<Map<String, Object?>> _userSettings() =>
      _settingsRepository.userSettings(
        covers: _coverRepository,
        schedulePhotos: _schedulePhotoRepository,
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

  @override
  void dispose() {
    _isDisposed = true;
    _subscription.cancel();
    super.dispose();
  }
}
