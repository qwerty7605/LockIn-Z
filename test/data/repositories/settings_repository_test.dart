import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/color_preferences.dart';
import 'package:lockin_z/domain/models/search_engine.dart';
import 'package:lockin_z/domain/models/tool_bar_preferences.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';

void main() {
  late AppDatabase db;
  late SettingsRepository settings;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    settings = SettingsRepository(db);
  });

  tearDown(() => db.close());

  test('fingers draw and no pen is known at first', () async {
    expect(await settings.drawWithFinger(), isTrue);
    expect(await settings.penDetected(), isFalse);
    expect(await settings.askedForPermissions(), isFalse);
    expect(await settings.askedAboutDrive(), isFalse);
  });

  test('remembers changes', () async {
    await settings.setDrawWithFinger(false);
    await settings.setPenDetected();
    await settings.setAskedForPermissions();
    await settings.setAskedAboutDrive();

    final reopened = SettingsRepository(db);
    expect(await reopened.drawWithFinger(), isFalse);
    expect(await reopened.penDetected(), isTrue);
    expect(await reopened.askedForPermissions(), isTrue);
    expect(await reopened.askedAboutDrive(), isTrue);
  });

  test('remembers tool preferences', () async {
    expect((await settings.toolPreferences()).tool, EditorTool.pen);

    await settings.setToolPreferences(
      const ToolPreferences()
          .withTool(EditorTool.highlighter)
          .withSize(EditorTool.highlighter, 20),
    );

    final restored = await SettingsRepository(db).toolPreferences();
    expect(restored.tool, EditorTool.highlighter);
    expect(restored.sizeOf(EditorTool.highlighter), 20);
  });

  test('remembers recent and favorite colors', () async {
    expect((await settings.colorPreferences()).recents, isEmpty);

    await settings.setColorPreferences(
      const ColorPreferences().withRecent(0xFF112233).withFavorite(0xFF445566),
    );

    final colors = await settings.colorPreferences();
    expect(colors.recents, [0xFF112233]);
    expect(colors.favorites, [0xFF445566]);
  });

  test('searches with Google until another website is picked', () async {
    expect(await settings.searchEngine(), SearchEngine.google);

    await settings.setSearchEngine(SearchEngine.duckDuckGo);

    expect(
      await SettingsRepository(db).searchEngine(),
      SearchEngine.duckDuckGo,
    );
  });

  test('backs up the tools and colors, but not finger drawing', () async {
    await settings.setToolPreferences(
      const ToolPreferences(tool: EditorTool.pencil),
    );
    await settings.setSearchEngine(SearchEngine.wikipedia);
    await settings.setColorPreferences(
      const ColorPreferences().withFavorite(0xFF445566),
    );
    await settings.setDrawWithFinger(false);
    final backup = jsonDecode(
      jsonEncode(await settings.userSettings()),
    ) as Map<String, Object?>;
    final otherDb = AppDatabase(NativeDatabase.memory());
    addTearDown(otherDb.close);
    final other = SettingsRepository(otherDb);

    await other.restoreUserSettings(backup);

    expect((await other.toolPreferences()).tool, EditorTool.pencil);
    expect((await other.colorPreferences()).favorites, [0xFF445566]);
    expect(await other.searchEngine(), SearchEngine.wikipedia);
    expect(await other.drawWithFinger(), isTrue);
  });

  test('restores what it can of damaged settings', () async {
    await settings.setColorPreferences(
      const ColorPreferences().withFavorite(0xFF445566),
    );
    await settings.setToolPreferences(
      const ToolPreferences(tool: EditorTool.pencil),
    );

    await settings.restoreUserSettings({'tools': 'pencil', 'unknown': 1});

    expect((await settings.toolPreferences()).tool, EditorTool.pen);
    expect((await settings.colorPreferences()).favorites, [0xFF445566]);
  });

  test('remembers where the tool bar is, on this device only', () async {
    expect((await settings.toolBarPreferences()).place, isNull);

    await settings.setToolBarPreferences(
      const ToolBarPreferences(
        place: ToolBarPlace.floating,
        x: 0.25,
        y: 0.75,
        vertical: false,
      ),
    );

    final saved = await SettingsRepository(db).toolBarPreferences();
    expect(saved.place, ToolBarPlace.floating);
    expect((saved.x, saved.y, saved.vertical), (0.25, 0.75, false));
    expect((await settings.userSettings()).keys, isNot(contains('tool_bar')));
  });

  test('a damaged tool bar place falls back to the default', () {
    final read = ToolBarPreferences.fromJson(const {
      'place': 'ceiling',
      'x': 7,
      'y': 'high',
      'vertical': 'yes',
    });

    expect(read.place, isNull);
    expect((read.x, read.y, read.vertical), (1, 0.5, true));
  });

  test('remembers straight lines and how long to hold for shapes', () async {
    const defaults = ToolPreferences();
    expect(defaults.holdForShapes, isTrue);
    expect(defaults.straight, {EditorTool.tape});

    await settings.setToolPreferences(
      defaults
          .withStraight(EditorTool.highlighter, true)
          .withHoldForShapes(false)
          .withHoldTime(const Duration(milliseconds: 900)),
    );

    final saved = await settings.toolPreferences();
    expect(saved.straight, {EditorTool.tape, EditorTool.highlighter});
    expect(saved.holdForShapes, isFalse);
    expect(saved.holdTime, const Duration(milliseconds: 900));
    expect(
      saved.withHoldTime(Duration.zero).holdTime,
      ToolPreferences.minHoldTime,
    );
  });
}
