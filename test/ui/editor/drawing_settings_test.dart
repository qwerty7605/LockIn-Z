import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/database.dart';
import '../../helpers/editor.dart';

void main() {
  testWidgetsWithDatabase('sets how long to hold, and straight highlights', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Drawing settings'));
    await tester.pumpAndSettle();
    expect(find.text('0.6 seconds'), findsOne);

    await tester.drag(find.byType(Slider), const Offset(400, 0));
    await tester.tap(find.widgetWithText(FilterChip, 'Highlighter'));
    await tester.pumpAndSettle();

    expect(find.text('2.0 seconds'), findsOne);
    final saved = await SettingsRepository(db).toolPreferences();
    expect(saved.holdTime, ToolPreferences.maxHoldTime);
    expect(saved.straight, {EditorTool.tape, EditorTool.highlighter});

    await tester.tap(
      find.widgetWithText(SwitchListTile, 'Hold for a perfect shape'),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(find.byType(Slider)).onChanged, isNull);
  });

  testWidgetsWithDatabase('picks what quick touches do', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Drawing settings'));
    await tester.pumpAndSettle();

    Future<void> pick(String touch, String action) async {
      final tile = find.widgetWithText(ListTile, touch);
      await tester.ensureVisible(tile);
      await tester.pumpAndSettle();
      await tester.tap(tile);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(MenuItemButton, action));
      await tester.pumpAndSettle();
      expect(find.descendant(of: tile, matching: find.text(action)), findsOne);
    }

    await pick('Tap with two fingers', 'Nothing');
    await pick('Hold one finger still', 'Eraser and back');

    final saved = await SettingsRepository(db).toolPreferences();
    expect(saved.quickTouches.used, {
      QuickTouch.threeFingerTap,
      QuickTouch.fingerHold,
    });
    expect(saved.quickTouches[QuickTouch.fingerHold], QuickTouchAction.eraser);
  });

  testWidgetsWithDatabase('turns on the writing sound, and sets how loud', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Drawing settings'));
    await tester.pumpAndSettle();
    final volume = find.descendant(
      of: find.ancestor(of: find.text('Volume'), matching: find.byType(Row)),
      matching: find.byType(Slider),
    );
    expect(volume, findsNothing);

    await tester.tap(find.widgetWithText(SwitchListTile, 'Writing sound'));
    await tester.pumpAndSettle();
    expect(volume, findsOne);
    await tester.drag(volume, const Offset(-1000, 0));
    await tester.pumpAndSettle();

    final saved = await SettingsRepository(db).toolPreferences();
    expect(saved.writingSound, isTrue);
    expect(saved.writingSoundVolume, 0);
  });

  testWidgetsWithDatabase("each tool's options can keep it straight", (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: const Size(1280, 800));

    await openToolOptions(tester, 'Pen');
    await tester.tap(find.text('Straight lines'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Pen'));
    await tester.pumpAndSettle();
    final at =
        tester.getTopLeft(find.byType(PageCanvas).first) +
        const Offset(150, 150);
    await tester.dragFrom(at, const Offset(200, 5));
    await tester.pumpAndSettle();

    final stroke = (await db.select(db.strokes).get()).single;
    expect(stroke.tool, StrokeTool.line);
    expect(stroke.points, hasLength(2));
    expect(stroke.points.first.y, stroke.points.last.y);
  });
}
