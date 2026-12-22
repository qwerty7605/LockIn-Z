import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/database.dart';
import '../../helpers/editor.dart';

const _phone = Size(375, 800);
const _tablet = Size(1280, 800);

Finder _tooltipStarting(String start) => find.byWidgetPredicate(
  (widget) => widget is Tooltip && (widget.message?.startsWith(start) ?? false),
);

Future<ToolPreferences> _savedTools(WidgetTester tester, AppDatabase db) async {
  await tester.runAsync(
    () => Future<void>.delayed(const Duration(milliseconds: 100)),
  );
  return SettingsRepository(db).toolPreferences();
}

void main() {
  testWidgetsWithDatabase('a pen saved as a favorite is a tap away', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: _tablet);

    await openToolOptions(tester, 'Pen');
    await tester.tap(find.byTooltip('Save as a favorite pen'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Saved as a favorite pen'), findsOneWidget);
    await tester.tapAt(const Offset(640, 600));
    await tester.pumpAndSettle();
    final favorite = _tooltipStarting('Favorite: Pen');
    expect(favorite, findsOneWidget);

    // The bar's colors change the pen; the favorite sets it back.
    await tester.tap(find.byTooltip('Red').first);
    await tester.pumpAndSettle();
    expect((await _savedTools(tester, db)).colorOf(EditorTool.pen), 0xFFD32F2F);
    await tester.tap(favorite);
    await tester.pumpAndSettle();
    expect(
      (await _savedTools(tester, db)).colorOf(EditorTool.pen),
      EditorTool.pen.defaultColor,
    );

    // Deleted from the Toolbar sheet.
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Toolbar'));
    await tester.pumpAndSettle();
    final delete = _tooltipStarting('Delete Pen');
    await tester.ensureVisible(delete);
    await tester.pumpAndSettle();
    await tester.tap(delete);
    await tester.pumpAndSettle();
    Navigator.of(tester.element(find.text('Buttons'))).pop();
    await tester.pumpAndSettle();
    expect(favorite, findsNothing);
    expect((await _savedTools(tester, db)).favorites, isEmpty);
  });

  for (final (name, size, shown) in const [
    ('tablets', _tablet, true),
    ('phones', _phone, false),
  ]) {
    testWidgetsWithDatabase(
      'colors and sizes on the bar on $name start ${shown ? 'on' : 'off'}',
      (tester, db) async {
        final notebook = await NotebookRepository(db).createNotebook('Biology');
        await pumpEditor(tester, db, notebook.id, size: size);
        final sizes = _tooltipStarting('Size ');
        expect(sizes, shown ? findsWidgets : findsNothing);

        await tester.tap(find.byTooltip('More options'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Toolbar'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Colors and sizes on the toolbar'));
        await tester.pumpAndSettle();
        Navigator.of(tester.element(find.text('Buttons'))).pop();
        await tester.pumpAndSettle();

        expect(sizes, shown ? findsNothing : findsWidgets);
      },
    );
  }
}
