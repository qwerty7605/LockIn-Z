import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/notebooks/view_models/notebook_list_view_model.dart';
import 'package:lockin_z/ui/notebooks/widgets/notebook_list_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/database.dart';
import '../../helpers/pdf.dart';
import '../../helpers/recording.dart';

/// Pixel 9 and Pixel Tablet (landscape) screen sizes, in logical pixels.
const _phone = Size(412, 915);
const _tablet = Size(1280, 800);

Future<void> _pumpScreen(
  WidgetTester tester,
  AppDatabase db, {
  Size size = _phone,
  FakePdfReader? pdfReader,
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
          create: (_) => NotebookListViewModel(
            notebookRepository: NotebookRepository(db),
            pdfRepository: PdfRepository(
              db,
              MemoryPdfStore(),
              reader: pdfReader ?? FakePdfReader(),
            ),
            recordingRepository: FakeRecordingParts().repository(db),
          ),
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

/// Stands in for the system's file picker, which tests can't open.
class _FakeFileSelector extends FileSelectorPlatform {
  _FakeFileSelector(this.file);

  /// What the user picks; null when they cancel.
  final XFile? file;

  List<XTypeGroup>? acceptedTypeGroups;

  @override
  Future<XFile?> openFile({
    List<XTypeGroup>? acceptedTypeGroups,
    String? initialDirectory,
    String? confirmButtonText,
  }) async {
    this.acceptedTypeGroups = acceptedTypeGroups;
    return file;
  }
}

_FakeFileSelector _pickFile(XFile? file) {
  final previous = FileSelectorPlatform.instance;
  addTearDown(() => FileSelectorPlatform.instance = previous);
  return FileSelectorPlatform.instance = _FakeFileSelector(file);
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
    await _pumpScreen(tester, db);

    expect(find.text('No notebooks yet'), findsOneWidget);
  });

  testWidgetsWithDatabase('creates a notebook and opens it', (
    tester,
    db,
  ) async {
    await _pumpScreen(tester, db);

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
    await _pumpScreen(tester, db);

    await tester.tap(find.text('Biology'));
    await tester.pumpAndSettle();

    expect(find.text('Editor for ${notebook.id}'), findsOneWidget);
  });

  testWidgetsWithDatabase('renames a notebook', (tester, db) async {
    final repository = NotebookRepository(db);
    await repository.createNotebook('Biology');
    await _pumpScreen(tester, db);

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
    await _pumpScreen(tester, db);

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
    await _pumpScreen(tester, db);

    await _chooseFromMenu(tester, 'Delete');
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    expect(find.text('Biology'), findsOneWidget);
  });

  testWidgetsWithDatabase('phones show an icon button, tablets a labeled one', (
    tester,
    db,
  ) async {
    await _pumpScreen(tester, db);
    expect(find.byTooltip('New notebook'), findsOneWidget);
    expect(find.text('New notebook'), findsNothing);

    tester.view.physicalSize = _tablet;
    await tester.pumpAndSettle();
    expect(find.text('New notebook'), findsOneWidget);
  });

  testWidgetsWithDatabase('imports a PDF and opens it', (tester, db) async {
    final picker = _pickFile(XFile('/Download/Week 1.pdf', name: 'Week 1.pdf'));
    await _pumpScreen(tester, db);

    await tester.tap(find.byTooltip('Import PDF'));
    await tester.pumpAndSettle();

    expect(picker.acceptedTypeGroups!.single.extensions, ['pdf']);
    final notebook = (await db.select(db.notebooks).get()).single;
    expect(notebook.title, 'Week 1');
    expect(find.text('Editor for ${notebook.id}'), findsOneWidget);
  });

  testWidgetsWithDatabase('says so when a file is not a PDF it can read', (
    tester,
    db,
  ) async {
    _pickFile(XFile('/Download/notes.pdf', name: 'notes.pdf'));
    await _pumpScreen(tester, db, pdfReader: FakePdfReader(null));

    await tester.tap(find.byTooltip('Import PDF'));
    await tester.pumpAndSettle();

    expect(find.textContaining("notes.pdf couldn't be opened"), findsOneWidget);
    expect(await db.select(db.notebooks).get(), isEmpty);
  });

  testWidgetsWithDatabase('does nothing when no file is picked', (
    tester,
    db,
  ) async {
    _pickFile(null);
    await _pumpScreen(tester, db);

    await tester.tap(find.byTooltip('Import PDF'));
    await tester.pumpAndSettle();

    expect(find.text('No notebooks yet'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  testWidgetsWithDatabase('tablets label the import button', (
    tester,
    db,
  ) async {
    await _pumpScreen(tester, db, size: _tablet);

    expect(find.widgetWithText(TextButton, 'Import PDF'), findsOneWidget);
  });
}
