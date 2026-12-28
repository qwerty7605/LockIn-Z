import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/editor/view_models/editor_view_model.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/app.dart';
import '../../helpers/database.dart';
import '../../helpers/files.dart';

void main() {
  Future<void> settle(WidgetTester tester) async {
    await tester.pumpAndSettle();
    await readFiles(tester);
    await tester.pumpAndSettle();
  }

  EditorViewModel editor(WidgetTester tester) => tester
      .element(find.byType(PageCanvas, skipOffstage: false).first)
      .read<EditorViewModel>();

  Future<void> tap(WidgetTester tester, Finder what) async {
    await tester.ensureVisible(what);
    await tester.pumpAndSettle();
    await tester.tap(what);
    await settle(tester);
  }

  /// Opens a new notebook and the screen that makes a table.
  Future<String> start(WidgetTester tester, AppDatabase db) async {
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpApp(tester, db);
    GoRouter.of(tester.element(find.byType(Scaffold).first))
        .go(Routes.notebook(notebook.id));
    await settle(tester);
    await tap(tester, find.byTooltip('More options'));
    await tap(tester, find.text('Add a table'));
    return notebook.id;
  }

  testWidgetsWithDatabase('a table is added, changed, undone and kept', (
    tester,
    db,
  ) async {
    final notebookId = await start(tester, db);
    await tester.enterText(find.byType(TextField).at(0), 'Acid');
    await tester.enterText(find.byType(TextField).at(1), 'Base');
    await tap(tester, find.text('Column'));
    await tap(tester, find.text('Row'));
    await tap(tester, find.text('Add'));

    final viewModel = editor(tester);
    final made = viewModel.selectedText!;
    expect(made.content.split('\n'), hasLength(5));
    expect(made.content, startsWith('Acid\tBase\t\t\n'));
    expect(made.table!.columns, hasLength(4));
    expect(tester.takeException(), isNull);

    await tap(tester, find.byTooltip('Edit table'));
    await tap(tester, find.byTooltip('Column 2 options'));
    await tap(tester, find.text('Delete column'));
    await tap(tester, find.byTooltip('Delete row 5'));
    await tap(tester, find.text('Save'));
    expect(viewModel.selectedText!.content.split('\n'), hasLength(4));
    expect(viewModel.selectedText!.content, startsWith('Acid\t\t\n'));

    viewModel.undo();
    await settle(tester);
    expect(viewModel.pages.first.texts.value.single.content, made.content);

    await tester.pumpWidget(const SizedBox());
    await settle(tester);
    final kept = await whileAppRuns(tester, () async {
      final page = (await PageRepository(db).getPages(notebookId)).first;
      return (await PageRepository(db).getTexts(page.id)).single;
    });
    expect(kept.content, made.content);
    expect('${kept.table}', '${made.table}');
  });

  testWidgetsWithDatabase('one left empty is a grid that stays', (
    tester,
    db,
  ) async {
    await start(tester, db);
    await tap(tester, find.text('Add'));
    final viewModel = editor(tester);
    expect(viewModel.selectedText!.content.trim(), isEmpty);
    // Changing it as text doesn't take it away.
    await tap(tester, find.byTooltip('Edit table'));
    await tap(tester, find.text('High, to write by hand'));
    await tap(tester, find.text('Save'));
    expect(viewModel.selectedText!.table!.rowHeight, 60);
    expect(viewModel.selectedText!.height, 240);
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });

  testWidgetsWithDatabase('nothing is added when the user cancels', (
    tester,
    db,
  ) async {
    await start(tester, db);
    await tester.enterText(find.byType(TextField).first, 'Acid');
    await tap(tester, find.text('Cancel'));
    expect(editor(tester).pages.first.texts.value, isEmpty);
    await tester.pumpWidget(const SizedBox());
    await settle(tester);
  });
}
