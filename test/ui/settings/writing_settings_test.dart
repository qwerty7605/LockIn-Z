import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/handwriting_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/ui/settings/widgets/writing_settings_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/database.dart';
import '../../helpers/editor.dart';
import '../../helpers/fonts.dart';
import '../../helpers/handwriting.dart';

void main() {
  /// Opens the settings for writing, with no notebook open.
  Future<void> open(
    WidgetTester tester,
    AppDatabase db, {
    SettingsRepository? settings,
    FakeHandwritingReader? reader,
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

  testWidgetsWithDatabase('writing can be turned into text from here, once '
      'its language is there', (tester, db) async {
    final reader = FakeHandwritingReader()..ready.clear();
    await open(tester, db, reader: reader);
    await tapRow(tester, find.widgetWithText(ListTile, 'Handwriting to text'));
    await tester.tap(find.text('Turn my writing into text'));
    await tester.pumpAndSettle();
    expect((await SettingsRepository(db).textPreferences()).auto, isTrue);

    await tester.tap(find.text('Download English'));
    await tester.pumpAndSettle();
    expect(reader.ready, {'en'});
    expect(find.text('Download English'), findsNothing);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.textContaining('On: what you write'), findsOneWidget);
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
