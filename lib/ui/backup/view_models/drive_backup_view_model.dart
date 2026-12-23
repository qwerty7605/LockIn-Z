import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/cover_repository.dart';
import '../../../data/repositories/drive_backup_repository.dart';
import '../../../data/repositories/schedule_photo_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../domain/models/drive_backup.dart';

/// The Google Drive backup screen: the account notebooks are backed up to,
/// when they're backed up, and backing up now.
class DriveBackupViewModel extends ChangeNotifier {
  DriveBackupViewModel({
    required this._driveBackupRepository,
    required this._settingsRepository,
    this._coverRepository,
    this._schedulePhotoRepository,
  }) {
    _subscription = _driveBackupRepository.changes.listen((_) => _load());
    _load();
  }

  final DriveBackupRepository _driveBackupRepository;
  final SettingsRepository _settingsRepository;
  final CoverRepository? _coverRepository;
  final SchedulePhotoRepository? _schedulePhotoRepository;
  late final StreamSubscription<void> _subscription;
  bool _isDisposed = false;

  bool _isLoading = true;
  bool _isConnecting = false;
  DriveAccount? _account;
  DriveBackupMode _mode = DriveBackupMode.off;
  DateTime? _lastBackup;

  /// Whether this build of the app can back up to Google Drive.
  bool get isAvailable => _driveBackupRepository.isAvailable;

  bool get isLoading => _isLoading;

  /// Whether the user is being asked to pick an account.
  bool get isConnecting => _isConnecting;

  bool get isBackingUp => _driveBackupRepository.isBackingUp;

  /// The account connected; null if none.
  DriveAccount? get account => _account;

  DriveBackupMode get mode => _mode;

  /// When the last backup finished; null if there's been none.
  DateTime? get lastBackup => _lastBackup;

  Future<void> _load() async {
    try {
      final account = await _driveBackupRepository.account();
      final mode = await _driveBackupRepository.mode();
      final lastBackup = await _driveBackupRepository.lastBackup();
      if (_isDisposed) return;
      _account = account;
      _mode = mode;
      _lastBackup = lastBackup;
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
    if (_isDisposed) return;
    _isLoading = false;
    notifyListeners();
  }

  /// Asks the user to pick a Google account and let the app use Drive.
  /// Returns whether one is connected. Throws [DriveBackupException] if it
  /// fails.
  Future<bool> connect() async {
    _isConnecting = true;
    notifyListeners();
    try {
      final account = await _driveBackupRepository.connect();
      if (account != null && _mode == DriveBackupMode.off) {
        // Asking first is the gentlest way to start.
        await _driveBackupRepository.setMode(DriveBackupMode.ask);
      }
      return account != null;
    } finally {
      _isConnecting = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  /// How many notebooks in the backup aren't on this phone; 0 if the
  /// backup can't be read.
  Future<int> notebooksNotHere() async {
    try {
      final contents = await _driveBackupRepository.contents();
      return contents.notebooks
          .where((notebook) => notebook.existing == null)
          .length;
    } on DriveBackupException {
      return 0;
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      return 0;
    }
  }

  Future<void> disconnect() => _driveBackupRepository.disconnect();

  Future<void> setMode(DriveBackupMode mode) async {
    _mode = mode;
    notifyListeners();
    await _driveBackupRepository.setMode(mode);
  }

  /// Backs up every notebook and the settings now. Throws
  /// [DriveBackupException] if it fails.
  Future<void> backUpNow() async {
    await _driveBackupRepository.backUp(
      settings: await _settingsRepository.userSettings(
        covers: _coverRepository,
        schedulePhotos: _schedulePhotoRepository,
      ),
    );
  }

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
