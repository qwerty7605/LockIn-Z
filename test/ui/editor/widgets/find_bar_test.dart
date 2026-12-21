import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/ui/editor/view_models/find_view_model.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/database.dart';
import '../../../helpers/editor.dart';
import '../../../helpers/files.dart';

void main() {
  testWidgetsWithDatabase('finds words in a notebook and steps between '
      'pages', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final pages = PageRepository(db);
    final first = (await pages.getPages(notebook.id)).single;
    for (final (position, id) in [(1, 'b'), (2, 'c')]) {
      await pages.insertPage(
        NotebookPage(id: id, notebookId: notebook.id, position: position),
      );
    }
    PageText typed(String pageId, String content) => PageText(
      id: 'text $pageId',
      pageId: pageId,
      content: content,
      fontSize: 12,
      color: 0xFF000000,
      x: 40,
      y: 40,
      width: 200,
      height: 20,
      addedAt: DateTime.utc(2026, 12, 20),
    );
    await pages.applyChange(
      PageChange(
        addedTexts: [
          typed(first.id, 'Plant cells have walls.'),
          typed('b', 'Nothing here'),
          typed('c', 'Animal cells do not.'),
        ],
      ),
    );
    await pumpEditor(tester, db, notebook.id, size: const Size(1280, 800));

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Find in notebook'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'cells');
    await tester.pump(FindViewModel.delay);
    await readFilesUntil(tester, () async {
      await tester.pump(const Duration(milliseconds: 50));
      return find.text('1 of 2').evaluate().isNotEmpty;
    });
    await tester.pumpAndSettle();

    expect(find.text('1 of 2'), findsOneWidget);
    expect(find.text('1 / 3'), findsOneWidget);

    await tester.tap(find.byTooltip('Next match'));
    await tester.pumpAndSettle();
    expect(find.text('2 of 2'), findsOneWidget);
    expect(find.text('3 / 3'), findsOneWidget);

    await tester.tap(find.byTooltip('Close find'));
    await tester.pumpAndSettle();
    expect(find.text('2 of 2'), findsNothing);
  });
}
