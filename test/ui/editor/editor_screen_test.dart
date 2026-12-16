import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/ui/editor/view_models/editor_view_model.dart';
import 'package:lockin_z/ui/editor/widgets/editor_screen.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/database.dart';

Future<void> _pumpEditor(
  WidgetTester tester,
  NotebookRepository repository,
  String notebookId, {
  Size size = const Size(412, 915),
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    MaterialApp(
      home: ChangeNotifierProvider(
        create: (_) => EditorViewModel(repository, notebookId),
        child: const EditorScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgetsWithDatabase('shows the notebook name and a blank page', (
    tester,
    db,
  ) async {
    final repository = NotebookRepository(db);
    final notebook = await repository.createNotebook('Biology');

    await _pumpEditor(tester, repository, notebook.id);

    expect(find.text('Biology'), findsOneWidget);
    expect(find.byType(PageCanvas), findsOneWidget);
  });

  testWidgetsWithDatabase('says so when the notebook no longer exists', (
    tester,
    db,
  ) async {
    await _pumpEditor(tester, NotebookRepository(db), 'deleted-id');

    expect(find.text('This notebook no longer exists.'), findsOneWidget);
    expect(find.byType(PageCanvas), findsNothing);
  });

  testWidgetsWithDatabase('keeps A4 proportions on phones and tablets', (
    tester,
    db,
  ) async {
    final repository = NotebookRepository(db);
    final notebook = await repository.createNotebook('Biology');
    final page = find.descendant(
      of: find.byType(PageCanvas),
      matching: find.byType(Material),
    );

    for (final size in const [Size(412, 915), Size(1280, 800)]) {
      await _pumpEditor(tester, repository, notebook.id, size: size);
      final pageSize = tester.getSize(page);
      expect(pageSize.width / pageSize.height, closeTo(210 / 297, 0.001));
    }
  });
}
