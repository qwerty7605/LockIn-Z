import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/ui/editor/view_models/editor_view_model.dart';
import 'package:lockin_z/ui/editor/widgets/page_scroller.dart';
import 'package:provider/provider.dart';

import '../../../helpers/database.dart';
import '../../../helpers/editor.dart';

void main() {
  const message = "Couldn't read what's on this page.";

  testWidgetsWithDatabase("says so on a page that can't be read", (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    expect(await PageRepository(db).getPages(notebook.id), hasLength(1));
    await pumpEditor(tester, db, notebook.id);
    final page = tester
        .element(find.byType(PageScroller))
        .read<EditorViewModel>()
        .pages
        .single;
    expect(find.text(message), findsNothing);

    page.unreadable.value = true;
    await tester.pump();
    expect(find.text(message), findsOneWidget);

    // It's tried again each time the page comes into view.
    page.load();
    await tester.pump();
    expect(find.text(message), findsNothing);
  });
}
