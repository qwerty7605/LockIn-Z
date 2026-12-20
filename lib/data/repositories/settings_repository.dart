import 'dart:convert';

import '../../domain/models/ai_usage.dart';
import '../../domain/models/color_preferences.dart';
import '../../domain/models/library.dart';
import '../../domain/models/search_engine.dart';
import '../../domain/models/study_timer.dart';
import '../../domain/models/text_preferences.dart';
import '../../domain/models/tool_bar_preferences.dart';
import '../../domain/models/tool_preferences.dart';
import '../database/app_database.dart';

/// Reads and writes app settings, stored as JSON values by key.
class SettingsRepository {
  SettingsRepository(this._db);

  final AppDatabase _db;

  static const _drawWithFinger = 'draw_with_finger';
  static const _penDetected = 'pen_detected';
  static const _askedForPermissions = 'asked_for_permissions';
  static const _askedAboutDrive = 'asked_about_drive';
  static const _tools = 'tools';
  static const _colors = 'colors';
  static const _toolBar = 'tool_bar';
  static const _text = 'text';
  static const _searchEngine = 'search_engine';
  static const _aiUsage = 'ai_usage';
  static const _library = 'library';
  static const _studyTimer = 'study_timer';

  /// Whether fingers draw. Turns off by itself the first time a pen is used.
  Future<bool> drawWithFinger() async =>
      (await _read(_drawWithFinger)) as bool? ?? true;

  Future<void> setDrawWithFinger(bool value) => _write(_drawWithFinger, value);

  /// Whether a pen has ever been used on this device.
  Future<bool> penDetected() async =>
      (await _read(_penDetected)) as bool? ?? false;

  Future<void> setPenDetected() => _write(_penDetected, true);

  /// Whether the user has been asked for what the app uses on their device.
  Future<bool> askedForPermissions() async =>
      (await _read(_askedForPermissions)) as bool? ?? false;

  Future<void> setAskedForPermissions() => _write(_askedForPermissions, true);

  /// Whether the user has been asked about backing up to Google Drive.
  Future<bool> askedAboutDrive() async =>
      (await _read(_askedAboutDrive)) as bool? ?? false;

  Future<void> setAskedAboutDrive() => _write(_askedAboutDrive, true);

  /// The picked tool and the size and color of each tool.
  Future<ToolPreferences> toolPreferences() async =>
      ToolPreferences.fromJson(await _read(_tools));

  Future<void> setToolPreferences(ToolPreferences value) =>
      _write(_tools, value.toJson());

  /// Recent and favorite colors.
  Future<ColorPreferences> colorPreferences() async =>
      ColorPreferences.fromJson(await _read(_colors));

  Future<void> setColorPreferences(ColorPreferences value) =>
      _write(_colors, value.toJson());

  /// The language handwriting is read in, and the font new text gets.
  Future<TextPreferences> textPreferences() async =>
      TextPreferences.fromJson(await _read(_text));

  Future<void> setTextPreferences(TextPreferences value) =>
      _write(_text, value.toJson());

  /// Where the tool bar is.
  Future<ToolBarPreferences> toolBarPreferences() async =>
      ToolBarPreferences.fromJson(await _read(_toolBar));

  Future<void> setToolBarPreferences(ToolBarPreferences value) =>
      _write(_toolBar, value.toJson());

  /// The website web search searches with.
  Future<SearchEngine> searchEngine() async =>
      SearchEngine.named(await _read(_searchEngine));

  Future<void> setSearchEngine(SearchEngine value) =>
      _write(_searchEngine, value.name);

  /// How much the study tools have used the AI on this phone.
  Future<AiUsage> aiUsage() async => AiUsage.fromJson(await _read(_aiUsage));

  Future<void> setAiUsage(AiUsage usage) => _write(_aiUsage, usage.toJson());

  /// The folders and how notebooks are kept in them.
  Future<Library> library() async => Library.fromJson(await _read(_library));

  /// The same, emitted again after each change.
  Stream<Library> watchLibrary() =>
      (_db.select(
        _db.settings,
      )..where((s) => s.key.equals(_library))).watchSingleOrNull().map(
        (row) => Library.fromJson(row == null ? null : jsonDecode(row.value)),
      );

  Future<void> setLibrary(Library value) => _write(_library, value.toJson());

  /// The study timer, emitted again after each change.
  Stream<StudyTimer> watchStudyTimer() =>
      (_db.select(
        _db.settings,
      )..where((s) => s.key.equals(_studyTimer))).watchSingleOrNull().map(
        (row) =>
            StudyTimer.fromJson(row == null ? null : jsonDecode(row.value)),
      );

  /// Changes the study timer as [change] says, one change at a time, and
  /// returns the timer before and after.
  Future<({StudyTimer before, StudyTimer after})> changeStudyTimer(
    StudyTimer Function(StudyTimer timer) change,
  ) => _db.transaction(() async {
    final before = StudyTimer.fromJson(await _read(_studyTimer));
    final after = change(before);
    await _write(_studyTimer, after.toJson());
    return (before: before, after: after);
  });

  /// The settings that belong to the user rather than to this device, for
  /// backups: the tools, colors, language and font, the website web search
  /// uses, and the folders. Finger drawing and where the tool bar is depend
  /// on the device.
  Future<Map<String, Object?>> userSettings() async => {
    _tools: (await toolPreferences()).toJson(),
    _colors: (await colorPreferences()).toJson(),
    _text: (await textPreferences()).toJson(),
    _searchEngine: (await searchEngine()).name,
    _library: (await library()).toJson(),
  };

  /// Restores [settings] from [userSettings] in a backup. Leaves out
  /// anything else, and keeps what's usable of damaged values.
  Future<void> restoreUserSettings(Map<String, Object?> settings) async {
    if (settings.containsKey(_tools)) {
      await setToolPreferences(ToolPreferences.fromJson(settings[_tools]));
    }
    if (settings.containsKey(_colors)) {
      await setColorPreferences(ColorPreferences.fromJson(settings[_colors]));
    }
    if (settings.containsKey(_text)) {
      await setTextPreferences(TextPreferences.fromJson(settings[_text]));
    }
    if (settings.containsKey(_searchEngine)) {
      await setSearchEngine(SearchEngine.named(settings[_searchEngine]));
    }
    // Folders made here since stay, beside those from the backup.
    if (settings.containsKey(_library)) {
      await setLibrary(
        (await library()).mergedWith(Library.fromJson(settings[_library])),
      );
    }
  }

  Future<Object?> _read(String key) async {
    final row = await (_db.select(
      _db.settings,
    )..where((s) => s.key.equals(key))).getSingleOrNull();
    return row == null ? null : jsonDecode(row.value);
  }

  Future<void> _write(String key, Object? value) => _db
      .into(_db.settings)
      .insertOnConflictUpdate(SettingRow(key: key, value: jsonEncode(value)));
}
