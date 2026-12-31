import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/phone_backup_repository.dart';

/// What the app's menu and the Settings page say about the settings that they
/// lead to. One for the whole app.
class SettingsViewModel extends ChangeNotifier {
  SettingsViewModel({required this._phoneBackupRepository}) {
    _changes = _phoneBackupRepository.changes.listen((_) => _load());
    unawaited(_load());
  }

  final PhoneBackupRepository _phoneBackupRepository;
  late final StreamSubscription<void> _changes;
  bool _isDisposed = false;

  bool _backupFails = false;

  /// Whether the last backup on this device failed, so the user should look.
  bool get backupFails => _backupFails;

  Future<void> _load() async {
    if (!_phoneBackupRepository.isAvailable) return;
    try {
      final fails = (await _phoneBackupRepository.status()).fails;
      if (_isDisposed || fails == _backupFails) return;
      _backupFails = fails;
      notifyListeners();
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stackTrace),
      );
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    unawaited(_changes.cancel());
    super.dispose();
  }
}
