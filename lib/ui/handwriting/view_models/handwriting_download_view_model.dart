import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/handwriting_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../domain/models/text_preferences.dart';

/// Gets the app ready to read the user's handwriting: they pick the language
/// it's in, which is downloaded once.
class HandwritingDownloadViewModel extends ChangeNotifier {
  /// Starts with [language] picked, or else with the one handwriting is read
  /// in.
  HandwritingDownloadViewModel({
    required this._handwritingRepository,
    required this._settingsRepository,
    String? language,
  }) {
    unawaited(_load(language));
  }

  final HandwritingRepository _handwritingRepository;
  final SettingsRepository _settingsRepository;

  String? _language;
  bool _isReady = false;
  bool _isDownloading = false;
  bool _hasFailed = false;
  bool _isDisposed = false;

  /// The tag of the language picked; null while that's looked up.
  String? get language => _language;

  /// What it's called, if one is picked.
  String get languageName => handwritingLanguages
      .firstWhere(
        (each) => each.tag == _language,
        orElse: () => handwritingLanguages.first,
      )
      .name;

  /// Whether it's on the device already.
  bool get isReady => _isReady;

  bool get isDownloading => _isDownloading;

  /// Whether the last download didn't work.
  bool get hasFailed => _hasFailed;

  Future<void> _load(String? language) async =>
      pick(language ?? (await _settingsRepository.textPreferences()).language);

  /// Picks the language [tag]. It's kept once [download] is through.
  Future<void> pick(String tag) async {
    if (_isDownloading) return;
    _language = tag;
    _isReady = false;
    _hasFailed = false;
    _notify();
    try {
      final isReady = await _handwritingRepository.isReady(tag);
      if (_language != tag) return;
      _isReady = isReady;
      _notify();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  /// Downloads the language picked, if it isn't there yet, and has the app
  /// read handwriting in it from now on. Returns whether that worked.
  Future<bool> download() async {
    final language = _language;
    if (language == null || _isDownloading) return false;
    _isDownloading = true;
    _hasFailed = false;
    _notify();
    try {
      if (!_isReady) await _handwritingRepository.download(language);
      _isReady = await _handwritingRepository.isReady(language);
      if (_isReady) {
        final text = await _settingsRepository.textPreferences();
        await _settingsRepository.setTextPreferences(
          text.withLanguage(language),
        );
      }
    } catch (error, stackTrace) {
      _isReady = false;
      _report(error, stackTrace);
    }
    _isDownloading = false;
    _hasFailed = !_isReady;
    _notify();
    return _isReady;
  }

  static void _report(Object error, StackTrace stackTrace) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'handwriting',
        ),
      );

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
