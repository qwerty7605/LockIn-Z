import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/editor/widgets/editor_screen.dart';
import 'package:lockin_z/ui/editor/widgets/find_bar.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:lockin_z/ui/editor/widgets/tool_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/app.dart';
import '../../helpers/database.dart';
import '../../helpers/drawing_tools.dart';
import '../../helpers/editor.dart';

/// The phone's Back closes what's open in a notebook before it leaves it.
void main() {
  Future<void> openNotebook(WidgetTester tester, AppDatabase db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester, db);
    GoRouter.of(tester.element(find.byType(Scaffold).first))
        .push(Routes.notebook(notebook.id));
    await tester.pumpAndSettle();
    expect(find.byType(EditorScreen), findsOneWidget);
  }

  Future<void> goBack(WidgetTester tester) async {
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  }

  /// Checks that the notebook was left, and lets it save, as it does when it
  /// closes.
  Future<void> expectLeft(WidgetTester tester) async {
    expect(find.byType(EditorScreen), findsNothing);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  }

  /// Draws a line, and puts the lasso around it.
  Future<void> select(WidgetTester tester) async {
    final page = tester.getRect(find.byType(PageCanvas).first);
    Offset on(double x, double y) =>
        page.topLeft + Offset(page.width * x, page.height * y);
    if (editorOf(tester).pages.single.strokes.value.isEmpty) {
      await drawThrough(tester, [on(0.4, 0.4), on(0.5, 0.45), on(0.6, 0.4)]);
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Lasso'));
      await tester.pumpAndSettle();
    }
    await drawThrough(tester, [
      on(0.3, 0.3),
      on(0.7, 0.3),
      on(0.7, 0.55),
      on(0.3, 0.55),
      on(0.3, 0.3),
    ]);
    await tester.pumpAndSettle();
    expect(editorOf(tester).hasSelection, isTrue);
  }

  testWidgetsWithDatabase("a tool's options", (tester, db) async {
    await openNotebook(tester, db);
    await openToolOptions(tester, 'Pen');
    await goBack(tester);
    expect(find.byType(ToolOptionsPanel), findsNothing);
    expect(find.byType(EditorScreen), findsOneWidget);
    await goBack(tester);
    await expectLeft(tester);
  });

  testWidgetsWithDatabase('the find bar', (tester, db) async {
    await openNotebook(tester, db);
    await pickInMenu(tester, 'Find in notebook');
    expect(find.byType(FindBar), findsOneWidget);
    await goBack(tester);
    expect(find.byType(FindBar), findsNothing);
    expect(find.byType(EditorScreen), findsOneWidget);
    await goBack(tester);
    await expectLeft(tester);
  });

  testWidgetsWithDatabase('what is selected', (tester, db) async {
    await openNotebook(tester, db);
    await select(tester);
    await goBack(tester);
    expect(editorOf(tester).hasSelection, isFalse);
    expect(editorOf(tester).pages.single.strokes.value, hasLength(1));
    expect(find.byType(EditorScreen), findsOneWidget);
    await goBack(tester);
    await expectLeft(tester);
  });

  testWidgetsWithDatabase('one after the other, and the arrow leaves at once', (
    tester,
    db,
  ) async {
    await openNotebook(tester, db);
    await pickInMenu(tester, 'Find in notebook');
    await select(tester);
    await goBack(tester);
    expect(editorOf(tester).hasSelection, isFalse);
    expect(find.byType(FindBar), findsOneWidget);

    await select(tester);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await expectLeft(tester);
  });

  testWidgetsWithDatabase('the arrow leaves with the options open too', (
    tester,
    db,
  ) async {
    await openNotebook(tester, db);
    await openToolOptions(tester, 'Pen');
    // A touch elsewhere closes them, and still works there.
    await tester.tap(find.byType(BackButton), kind: PointerDeviceKind.touch);
    await tester.pumpAndSettle();
    expect(find.byType(ToolOptionsPanel), findsNothing);
    await expectLeft(tester);
  });
}
