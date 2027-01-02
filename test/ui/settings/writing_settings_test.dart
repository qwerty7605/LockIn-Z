import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/handwriting_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/repositories/writing_sound_repository.dart';
import 'package:lockin_z/domain/models/text_preferences.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/ui/settings/widgets/writing_settings_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/database.dart';
import '../../helpers/editor.dart';
import '../../helpers/fonts.dart';
import '../../helpers/handwriting.dart';
import '../../helpers/writing_sound.dart';

void main() {
  /// Opens the settings for writing, with no notebook open.
  Future<void> open(
    WidgetTester tester,
    AppDatabase db, {
    SettingsRepository? settings,
    FakeHandwritingReader? reader,
    FakeWritingSound? sound,
  }) async {
    tester.view
      ..physicalSize = const Size(360, 780)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: settings ?? SettingsRepository(db)),
          Provider.value(
            value: HandwritingRepository(
              reader: reader ?? FakeHandwritingReader(),
            ),
          ),
          Provider.value(value: fakeFonts()),
          Provider.value(
            value: WritingSoundRepository(sound ?? FakeWritingSound()),
          ),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showWritingSettingsSheet(context),
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  Future<void> tapRow(WidgetTester tester, Finder row) async {
    await tester.ensureVisible(row);
    await tester.pumpAndSettle();
    await tester.tap(row);
    await tester.pumpAndSettle();
  }

  final alert = find.text('Download a language first');
  final turnOn = find.widgetWithText(
    SwitchListTile,
    'Turn my writing into text',
  );
  final twoFingers = find.widgetWithText(ListTile, 'Tap with two fingers');
  Finder says(Finder row, String words) =>
      find.descendant(of: row, matching: find.text(words));

  testWidgetsWithDatabase('what is picked here is so in every notebook', (
    tester,
    db,
  ) async {
    await open(tester, db);
    expect(find.text('Writing and gestures'), findsOneWidget);
    await tapRow(tester, find.widgetWithText(SwitchListTile, 'Writing sound'));
    expect(find.text('Volume'), findsOneWidget);
    await tapRow(tester, find.widgetWithText(ChoiceChip, 'Lasso'));
    expect(says(twoFingers, 'Undo'), findsOneWidget);
    await tapRow(tester, twoFingers);
    await tester.tap(find.widgetWithText(MenuItemButton, 'Nothing'));
    await tester.pumpAndSettle();
    expect(says(twoFingers, 'Nothing'), findsOneWidget);

    final saved = await SettingsRepository(db).toolPreferences();
    expect(saved.writingSound, isTrue);
    expect(saved.penButton, EditorTool.lasso);
    expect(
      saved.quickTouches[QuickTouch.twoFingerTap],
      QuickTouchAction.nothing,
    );

    await tester.pumpWidget(const SizedBox());
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await openDrawingSettings(tester);
    expect(find.text('Volume'), findsOneWidget);
    expect(says(twoFingers, 'Nothing'), findsOneWidget);
  });

  testWidgetsWithDatabase('sounds can be heard from here as they are picked', (
    tester,
    db,
  ) async {
    final sound = FakeWritingSound();
    await open(tester, db, sound: sound);
    await tapRow(tester, find.widgetWithText(SwitchListTile, 'Writing sound'));
    // The phone's sound is taken only once something is to be heard.
    expect(sound.events, isEmpty);
    final volume = find.byWidgetPredicate(
      (widget) => widget is Slider && widget.value == 0.7,
    );
    await tester.tap(volume);
    await tester.pumpAndSettle();
    expect(sound.events, ['open', 'preview ballpoint 0.5']);

    await tapRow(tester, find.widgetWithText(ListTile, 'Sounds'));
    await tapRow(tester, find.widgetWithText(ListTile, 'Pencil'));
    for (final name in ['Charcoal', 'Charcoal', 'No sound']) {
      await tapRow(tester, find.widgetWithText(RadioListTile<String>, name));
    }
    expect(sound.events.skip(2), [
      ...['preview charcoal 0.5', 'preview charcoal 0.5', 'stop'],
    ]);

    await tester.pumpWidget(const SizedBox());
    expect(sound.events.last, 'close');
  });

  testWidgetsWithDatabase('writing can be turned into text from here, once '
      'its language is there', (tester, db) async {
    final reader = FakeHandwritingReader()..ready.clear();
    await open(tester, db, reader: reader);
    Future<bool> isOn() async =>
        (await SettingsRepository(db).textPreferences()).auto;
    await tapRow(tester, find.widgetWithText(ListTile, 'Handwriting to text'));
    await tester.tap(turnOn);
    await tester.pumpAndSettle();
    // Said at once, and off until it's there.
    expect(alert, findsOneWidget);
    expect(await isOn(), isFalse);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(tester.widget<SwitchListTile>(turnOn).value, isFalse);

    await tester.tap(turnOn);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Download'));
    await tester.pumpAndSettle();
    expect(reader.ready, {'en'});
    expect(alert, findsNothing);
    expect(tester.widget<SwitchListTile>(turnOn).value, isTrue);
    expect(await isOn(), isTrue);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.textContaining('On: what you write'), findsOneWidget);
  });

  testWidgetsWithDatabase('another language is read once it is there', (
    tester,
    db,
  ) async {
    await SettingsRepository(db)
        .setTextPreferences(const TextPreferences(auto: true));
    final reader = FakeHandwritingReader()..ready.add('fr');
    await open(tester, db, reader: reader);
    await tapRow(tester, find.widgetWithText(ListTile, 'Handwriting to text'));
    Future<void> pick(String name) async {
      await tester.tap(find.text('I write in').hitTestable());
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text(name).last,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text(name).last);
      await tester.pumpAndSettle();
    }

    Future<String> language() async =>
        (await SettingsRepository(db).textPreferences()).language;

    // One that's here already is taken without a question.
    await pick('French');
    expect(alert, findsNothing);
    expect(await language(), 'fr');

    // Another one is asked for at once. Until it's here, the one before is
    // read, and shown.
    await pick('German');
    expect(alert, findsOneWidget);
    expect(reader.ready, {'en', 'fr'});
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(await language(), 'fr');
    expect(find.text('French'), findsOneWidget);
    expect(find.text('German'), findsNothing);

    await pick('German');
    await tester.tap(find.widgetWithText(FilledButton, 'Download'));
    await tester.pumpAndSettle();
    expect(reader.ready, {'en', 'fr', 'de'});
    expect(await language(), 'de');
    expect(find.text('German'), findsOneWidget);
    final saved = await SettingsRepository(db).textPreferences();
    expect(saved.auto, isTrue);
  });

  testWidgetsWithDatabase('it is off when its language is not on this phone', (
    tester,
    db,
  ) async {
    await SettingsRepository(db)
        .setTextPreferences(const TextPreferences(language: 'de', auto: true));
    await open(tester, db);
    await tapRow(tester, find.widgetWithText(ListTile, 'Handwriting to text'));
    expect(tester.widget<SwitchListTile>(turnOn).value, isFalse);
    await tester.tap(turnOn);
    await tester.pumpAndSettle();
    expect(alert, findsOneWidget);
  });

  testWidgetsWithDatabase('a notebook that is open hears of it', (
    tester,
    db,
  ) async {
    final settings = SettingsRepository(db);
    final heard = <Object>[];
    final changes = settings.writingChanges.listen(
      (change) => heard.add(change.value),
    );
    await open(tester, db, settings: settings);
    await tapRow(
      tester,
      find.widgetWithText(SwitchListTile, 'Hold for a perfect shape'),
    );
    expect((heard.single as ToolPreferences).holdForShapes, isFalse);
    expect((await settings.toolPreferences()).holdForShapes, isFalse);
    unawaited(changes.cancel());
  });
}
