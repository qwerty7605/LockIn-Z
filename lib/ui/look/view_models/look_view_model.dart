import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/settings_repository.dart';
import '../../../data/services/start_screen.dart';
import '../../../domain/models/app_look.dart';

/// The app's look: its main color, light or dark, and word size. Made once
/// for the whole app, which it colors, and for the screen that changes it.
class LookViewModel extends ChangeNotifier {
  LookViewModel({
    required SettingsRepository settingsRepository,
    this._look = const AppLook(),
    this._startScreen = const StartScreen(),
  }) : _settings = settingsRepository {
    _subscription = _settings.watchAppLook().listen((look) {
      // While its own changes are saved, what's read may be older.
      if (_saving > 0 || look == _look) return;
      _look = look;
      notifyListeners();
      unawaited(_tellPhone());
    }, onError: _report);
    unawaited(_tellPhone());
  }

  final SettingsRepository _settings;
  final StartScreen _startScreen;
  late final StreamSubscription<AppLook> _subscription;
  AppLook _look;
  int _saving = 0;

  AppLook get look => _look;

  /// Colors the app with [color], or with its own lilac and blush if null.
  Future<void> setColor(int? color) => _set(_look.withColor(color));

  Future<void> setDark(DarkLook dark) => _set(_look.withDark(dark));

  Future<void> setWordSize(double size) => _set(_look.withWordSize(size));

  /// Has the screen shown while the app starts match it.
  Future<void> _tellPhone() async {
    try {
      await _startScreen.setDark(_look.dark);
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  Future<void> _set(AppLook look) async {
    if (look == _look) return;
    // At once, before it's saved.
    _look = look;
    notifyListeners();
    unawaited(_tellPhone());
    _saving++;
    try {
      await _settings.setAppLook(look);
    } finally {
      _saving--;
    }
  }

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }

  static void _report(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stackTrace, library: 'look'),
    );
  }
}
