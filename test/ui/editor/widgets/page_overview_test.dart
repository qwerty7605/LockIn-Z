import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/ui/editor/widgets/page_overview.dart';
import 'package:material_ui/material_ui.dart';

import '../../../helpers/database.dart';
import '../../../helpers/editor.dart';

void main() {
  testWidgetsWithDatabase('all pages: go to one, move one, delete some', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final pages = PageRepository(db);
    final first = (await pages.getPages(notebook.id)).single;
    for (final (position, id) in [(1, 'b'), (2, 'c')]) {
      await pages.insertPage(
        NotebookPage(id: id, notebookId: notebook.id, position: position),
      );
    }
    Future<List<String>> order() async => [
      for (final page in await pages.getPages(notebook.id)) page.id,
    ];
    await pumpEditor(tester, db, notebook.id, size: const Size(1280, 800));

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All pages'));
    await tester.pumpAndSettle();
    expect(find.text('3 pages'), findsOneWidget);
    expect(find.byType(PageThumbnail), findsNWidgets(3));

    // Tapping a page goes there.
    Finder tile(String id) => find.byKey(ValueKey(id));
    await tester.tap(tile('c'));
    await tester.pumpAndSettle();
    expect(find.byType(PageOverview), findsNothing);
    expect(find.text('3 / 3'), findsOneWidget);

    // Holding page 1 and dropping it on page 3 moves it to the end.
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('All pages'));
    await tester.pumpAndSettle();
    final drag = await tester.startGesture(tester.getCenter(tile(first.id)));
    await tester.pump(const Duration(seconds: 1));
    await drag.moveTo(tester.getCenter(tile('c')));
    await tester.pump();
    await drag.up();
    await tester.pumpAndSettle();
    expect(await order(), ['b', 'c', first.id]);

    // Picking two pages and deleting them.
    await tester.tap(find.text('Pick pages'));
    await tester.pumpAndSettle();
    await tester.tap(tile('b'));
    await tester.tap(tile('c'));
    await tester.pumpAndSettle();
    expect(find.text('2 picked'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete picked pages'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('1 page'), findsOneWidget);
    expect(await order(), [first.id]);
  });
}
