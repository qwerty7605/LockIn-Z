import 'package:flutter/foundation.dart';

import '../../../data/repositories/phone_folder_repository.dart';
import '../../../data/repositories/recording_repository.dart';
import '../../../data/repositories/settings_repository.dart';

/// Asks the user for what the app uses on their device.
class PermissionsViewModel extends ChangeNotifier {
  PermissionsViewModel({
    required this._recordingRepository,
    required this._phoneFolderRepository,
    required this._settingsRepository,
  });

  final RecordingRepository _recordingRepository;
  final PhoneFolderRepository _phoneFolderRepository;
  final SettingsRepository _settingsRepository;
  bool _isAsking = false;
  bool _isDisposed = false;

  /// Whether the device is asking the user now.
  bool get isAsking => _isAsking;

  /// Has the device ask for each thing in turn, then remembers that it did.
  /// The app works without any of them, so their answers don't matter here.
  Future<void> ask() async {
    if (_isAsking) return;
    _isAsking = true;
    notifyListeners();
    for (final step in [
      _recordingRepository.requestMicrophone,
      _recordingRepository.requestNotifications,
      _phoneFolderRepository.requestAccess,
      _settingsRepository.setAskedForPermissions,
    ]) {
      try {
        await step();
      } catch (error, stackTrace) {
        // The others still go.
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'permissions',
          ),
        );
      }
    }
    _isAsking = false;
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
