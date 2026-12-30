import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/tool_bar_preferences.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/ui/editor/ink/laser_marks.dart';
import 'package:lockin_z/ui/editor/view_models/editor_view_model.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:lockin_z/ui/editor/widgets/tool_bar.dart';
import 'package:provider/provider.dart';

import '../../helpers/database.dart';
import '../../helpers/editor.dart';

Future<void> _toggle(WidgetTester tester) => tapTool(tester, 'Laser pointer');

Future<void> _line(WidgetTester tester, Offset from, Offset by) async {
  final finger = await tester.startGesture(from);
  for (var i = 0; i < 5; i++) {
    await finger.moveBy(by / 5);
  }
  await finger.up();
  await tester.pump();
}

LaserMarks _marks(WidgetTester tester) =>
    tester.widget<LaserLayer>(find.byType(LaserLayer).first).marks.value;

void main() {
  final button = find.widgetWithIcon(ToolButton, EditorTool.laser.icon);

  testWidgetsWithDatabase('lines stay while there are new ones, then fade, and '
      'are never saved', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    final viewModel = tester
        .element(find.byType(PageCanvas))
        .read<EditorViewModel>();
    expect(button, findsNothing);
    await _toggle(tester);
    expect(button, findsOne);

    final at = tester.getCenter(find.byType(PageCanvas));
    await _line(tester, at, const Offset(80, 0));
    await tester.pump(const Duration(milliseconds: 900));
    await _line(tester, at + const Offset(0, 40), const Offset(80, 0));
    await tester.pump(const Duration(milliseconds: 900));
    expect(_marks(tester).lines, hasLength(2));
    expect(_marks(tester).isFading, isFalse);

    await tester.pump(const Duration(milliseconds: 400));
    expect(_marks(tester).isFading, isTrue);
    await tester.pumpAndSettle();
    await tester.pump(const Duration(milliseconds: 600));
    expect(_marks(tester).lines, isEmpty);

    expect(viewModel.canUndo, isFalse);
    final page = (await PageRepository(db).getPages(notebook.id)).single;
    expect(await PageRepository(db).getStrokes(page.id), isEmpty);

    // Its button stays when there's another tool to go on with.
    await tester.tap(find.byTooltip('Pen'));
    await tester.pumpAndSettle();
    expect(viewModel.tool, EditorTool.pen);
    expect(button, findsOne);
  });

  testWidgetsWithDatabase('without a button it has one while it is used, as '
      "with the pen's own button", (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    final viewModel = tester
        .element(find.byType(PageCanvas))
        .read<EditorViewModel>();
    expect(button, findsNothing);
    viewModel.switchTool(EditorTool.laser);
    await tester.pumpAndSettle();
    expect(button, findsOne);
    viewModel.switchTool(EditorTool.laser);
    await tester.pumpAndSettle();
    expect(viewModel.tool, EditorTool.pen);
    expect(button, findsNothing);
  });

  testWidgetsWithDatabase('a new line drops those that are fading', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await _toggle(tester);
    final at = tester.getCenter(find.byType(PageCanvas));
    await _line(tester, at, const Offset(80, 0));
    await tester.pump(const Duration(milliseconds: 1300));
    expect(_marks(tester).isFading, isTrue);
    await _line(tester, at, const Offset(0, 80));
    expect(_marks(tester).lines, hasLength(1));
    expect(_marks(tester).isFading, isFalse);
    await tester.pump(const Duration(seconds: 2));
    await tester.pump(const Duration(seconds: 1));
  });

  test(
    "the app doesn't open with it, and it's on the bar only if put there",
    () {
      final picked = const ToolPreferences().withTool(EditorTool.laser);
      expect(ToolPreferences.fromJson(picked.toJson()).tool, EditorTool.pen);

      const laser = ToolBarButton.tool(EditorTool.laser);
      // As saved before there was one.
      final older = ToolBarPreferences.fromJson(const {
        'buttons': ['pen', 'eraser'],
        'hiddenTools': ['tape'],
      });
      expect(older.buttons, isNot(contains(laser)));
      final withIt = const ToolBarPreferences().copyWith(
        buttons: [...ToolBarPreferences.standardButtons, laser],
      );
      expect(ToolBarPreferences.fromJson(withIt.toJson()).buttons.last, laser);
    },
  );

  testWidgetsWithDatabase('its color is remembered', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await _toggle(tester);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.byType(ToolSizeSlider), findsNothing);
    final viewModel = tester
        .element(find.byType(PageCanvas))
        .read<EditorViewModel>();
    viewModel.setColorOf(EditorTool.laser, 0xFF1E5BD8);
    await tester.pumpAndSettle();
    final saved = await SettingsRepository(db).toolPreferences();
    expect(saved.colorOf(EditorTool.laser), 0xFF1E5BD8);
  });
}
