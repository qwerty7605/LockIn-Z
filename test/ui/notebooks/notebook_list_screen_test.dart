import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/notebooks/view_models/notebook_list_view_model.dart';
import 'package:lockin_z/ui/notebooks/widgets/notebook_list_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/database.dart';

/// Pixel 9 and Pixel Tablet (landscape) screen sizes, in logical pixels.
const _phone = Size(412, 915);
const _tablet = Size(1280, 800);

Future<void> _pumpScreen(
  WidgetTester tester,
  NotebookRepository repository, {
  Size size = _phone,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final router = GoRouter(
    routes: [
      GoRoute(
        path: Routes.notebooks,
        builder: (context, state) => ChangeNotifierProvider(
          create: (_) => NotebookListViewModel(repository),
          child: const NotebookListScreen(),
        ),
        routes: [
          // Stands in for the editor, which has its own tests.
          GoRoute(
            path: Routes.editor,
            builder: (context, state) =>
                Text('Editor for ${state.pathParameters['id']}'),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(MaterialApp.router(routerConfig: router));
  await tester.pumpAndSettle();
}

Future<void> _chooseFromMenu(WidgetTester tester, String item) async {
  await tester.tap(find.byTooltip('More options'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(item));
  await tester.pumpAndSettle();
}

void main() {
  testWidgetsWithDatabase('shows a message when there are no notebooks', (
    tester,
    db,
  ) async {
    await _pumpScreen(tester, NotebookRepository(db));

    expect(find.text('No notebooks yet'), findsOneWidget);
  });

  testWidgetsWithDatabase('creates a notebook and opens it', (
    tester,
    db,
  ) async {
    final repository = NotebookRepository(db);
    await _pumpScreen(tester, repository);

    await tester.tap(find.byTooltip('New notebook'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Biology');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    // A one-off query: listening to a stream here would wait on a timer
    // that the test's fake clock never runs.
    final notebook = (await db.select(db.notebooks).get()).single;
    expect(notebook.title, 'Biology');
    expect(find.text('Editor for ${notebook.id}'), findsOneWidget);
  });

  testWidgetsWithDatabase('opens a notebook when tapped', (tester, db) async {
    final repository = NotebookRepository(db);
    final notebook = await repository.createNotebook('Biology');
    await _pumpScreen(tester, repository);

    await tester.tap(find.text('Biology'));
    await tester.pumpAndSettle();

    expect(find.text('Editor for ${notebook.id}'), findsOneWidget);
  });

  testWidgetsWithDatabase('renames a notebook', (tester, db) async {
    final repository = NotebookRepository(db);
    await repository.createNotebook('Biology');
    await _pumpScreen(tester, repository);

    await _chooseFromMenu(tester, 'Rename');
    await tester.enterText(find.byType(TextField), 'Biology 101');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('Biology 101'), findsOneWidget);
  });

  testWidgetsWithDatabase('deletes a notebook after asking', (
    tester,
    db,
  ) async {
    final repository = NotebookRepository(db);
    await repository.createNotebook('Biology');
    await _pumpScreen(tester, repository);

    await _chooseFromMenu(tester, 'Delete');
    expect(find.text('Delete notebook?'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Biology'), findsNothing);
    expect(find.text('No notebooks yet'), findsOneWidget);
  });

  testWidgetsWithDatabase('cancelling the delete keeps the notebook', (
    tester,
    db,
  ) async {
    final repository = NotebookRepository(db);
    await repository.createNotebook('Biology');
    await _pumpScreen(tester, repository);

    await _chooseFromMenu(tester, 'Delete');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Biology'), findsOneWidget);
  });

  testWidgetsWithDatabase('phones show an icon button, tablets a labeled one', (
    tester,
    db,
  ) async {
    await _pumpScreen(tester, NotebookRepository(db));
    expect(find.byTooltip('New notebook'), findsOneWidget);
    expect(find.text('New notebook'), findsNothing);

    tester.view.physicalSize = _tablet;
    await tester.pumpAndSettle();
    expect(find.text('New notebook'), findsOneWidget);
  });
}
