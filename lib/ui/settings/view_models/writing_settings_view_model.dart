import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/handwriting_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../domain/models/text_preferences.dart';
import '../../../domain/models/tool_preferences.dart';
import '../../editor/view_models/writing_settings.dart';

/// The settings for writing and drawing, for changing them without a notebook
/// open.
class WritingSettingsViewModel extends ChangeNotifier with WritingSettings {
  WritingSettingsViewModel({
    required SettingsRepository settingsRepository,
    required this._handwritingRepository,
  }) : _settings = settingsRepository {
    unawaited(_load());
  }

  final SettingsRepository _settings;
  final HandwritingRepository _handwritingRepository;
  ToolPreferences? _tools;
  TextPreferences? _text;
  bool _isDisposed = false;

  /// Whether they're still being read, so there's nothing to change yet.
  bool get isLoading => _tools == null || _text == null;

  @override
  ToolPreferences get toolPreferences => _tools!;

  @override
  TextPreferences get textPreferences => _text!;

  Future<void> _load() async {
    try {
      final tools = await _settings.toolPreferences();
      final text = await _settings.textPreferences();
      if (_isDisposed) return;
      _tools = tools;
      _text = text;
      notifyListeners();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  @override
  void setToolPreferences(ToolPreferences value) {
    _tools = value;
    _changed(value, _settings.setToolPreferences(value));
  }

  @override
  void setTextPreferences(TextPreferences value) {
    _text = value;
    _changed(value, _settings.setTextPreferences(value));
  }

  /// Shows [value], which [saved] keeps, here and in any open notebook.
  void _changed(Object value, Future<void> saved) {
    notifyListeners();
    _settings.tellWritingChange((by: this, value: value));
    unawaited(saved.catchError(_report));
  }

  @override
  Future<bool> canReadHandwriting({String? language}) =>
      _handwritingRepository.isReady(language ?? textPreferences.language);

  @override
  Future<void> reloadTextPreferences() async {
    final text = await _settings.textPreferences();
    if (_isDisposed) return;
    _text = text;
    notifyListeners();
  }

  static void _report(Object error, StackTrace stackTrace) =>
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stackTrace),
      );

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
