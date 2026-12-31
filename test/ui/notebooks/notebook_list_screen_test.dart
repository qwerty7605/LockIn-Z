import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show Value;
import 'package:file_selector_platform_interface/file_selector_platform_interface.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/repositories/cover_repository.dart';
import 'package:lockin_z/data/repositories/drive_backup_repository.dart';
import 'package:lockin_z/data/repositories/handwriting_repository.dart';
import 'package:lockin_z/data/repositories/image_repository.dart';
import 'package:lockin_z/data/repositories/notebook_file_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/notebook_text_repository.dart';
import 'package:lockin_z/data/repositories/opened_file_repository.dart';
import 'package:lockin_z/data/repositories/page_design_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/data/repositories/phone_folder_repository.dart';
import 'package:lockin_z/data/repositories/plan_repository.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/recording_repository.dart';
import 'package:lockin_z/data/repositories/search_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/drive_backup.dart';
import 'package:lockin_z/domain/models/library.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/notebook_start.dart';
import 'package:lockin_z/domain/models/opened_file.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/domain/models/phone_backup.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/app_lock/view_models/app_lock_view_model.dart';
import 'package:lockin_z/ui/bin/view_models/bin_view_model.dart';
import 'package:lockin_z/ui/bin/widgets/bin_screen.dart';
import 'package:lockin_z/ui/calculator/view_models/calculator_view_model.dart';
import 'package:lockin_z/ui/calculator/widgets/calculator_window.dart';
import 'package:lockin_z/ui/core/color_labels.dart';
import 'package:lockin_z/ui/editor/notebook_pdf.dart';
import 'package:lockin_z/ui/notebooks/practice_notebook.dart';
import 'package:lockin_z/ui/notebooks/view_models/notebook_list_view_model.dart';
import 'package:lockin_z/ui/notebooks/widgets/drag_to_folder.dart';
import 'package:lockin_z/ui/notebooks/widgets/folder_widgets.dart';
import 'package:lockin_z/ui/notebooks/widgets/notebook_card.dart';
import 'package:lockin_z/ui/notebooks/widgets/select_mark.dart';
import 'package:lockin_z/ui/notebooks/widgets/notebook_list_screen.dart';
import 'package:lockin_z/ui/settings/view_models/settings_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus_platform_interface/share_plus_platform_interface.dart';

import '../../helpers/files.dart';
import '../../helpers/fonts.dart';
import '../../helpers/database.dart';
import '../../helpers/drive.dart';
import '../../helpers/handwriting.dart';
import '../../helpers/images.dart';
import '../../helpers/notebook_file.dart';
import '../../helpers/opened_files.dart';
import '../../helpers/pdf.dart';
import '../../helpers/phone_backups.dart';
import '../../helpers/phone_folder.dart';
import '../../helpers/phone_lock.dart';
import '../../helpers/recording.dart';
import '../../helpers/reminders.dart';
import '../../helpers/study.dart';

/// Pixel 9 and Pixel Tablet (landscape) screen sizes, in logical pixels.
const _phone = Size(412, 915);
const _tablet = Size(1280, 800);

/// Reads PDFs only once a test says so.
class _SlowPdfReader extends FakePdfReader {
  final isReady = Completer<void>();

  @override
  Future<List<Size>> pageSizes(String path) async {
    await isReady.future;
    return super.pageSizes(path);
  }
}

Future<void> _pumpScreen(
  WidgetTester tester,
  AppDatabase db, {
  Size size = _phone,
  FakePdfReader? pdfReader,
  FakeNotebookArchive? archive,
  FakeOpenedFiles? openedFiles,
  RecordingRepository? recordings,
  DriveBackupRepository? backups,
  MemoryPdfStore? pdfs,
  FakePhoneFolder? phoneFolder,
  bool isFirstTime = false,
  MemoryImageStore? coverStore,
  FakePhoneBackups? phoneBackups,
  DateTime Function()? clock,
  FakeScannedPdf? scannedPdf,
  FakeHandwritingReader? handwriting,
  FakePdfWriter? pdfWriter,
}) async {
  if (!isFirstTime) await SettingsRepository(db).setAskedForPermissions();
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final pdfStore = pdfs ?? MemoryPdfStore();
  final recordingParts = FakeRecordingParts();
  final router = GoRouter(
    routes: [
      GoRoute(
        path: Routes.notebooks,
        builder: (context, state) => ChangeNotifierProvider(
          create: (_) => NotebookListViewModel(
            notebookRepository: NotebookRepository(db),
            pdfRepository: PdfRepository(
              db,
              pdfStore,
              reader: pdfReader ?? FakePdfReader(),
            ),
            recordingRepository: recordings ?? recordingParts.repository(db),
            imageRepository: ImageRepository(
              db,
              MemoryImageStore(),
              decoder: FakePictureDecoder(),
            ),
            settingsRepository: SettingsRepository(db),
            plannerRepository: PlannerRepository(db),
            reminderRepository: ReminderRepository(FakeReminders()),
            driveBackupRepository:
                backups ??
                DriveBackupRepository(
                  db,
                  pdfStore,
                  recordingParts.store,
                  fontStore: MemoryFontStore(),
                  account: FakeGoogleAccount(isAvailable: false),
                  network: FakeNetworkStatus(),
                ),
            phoneFolderRepository: PhoneFolderRepository(
              db,
              pdfStore,
              recordingParts.store,
              MemoryImageStore(),
              folder: phoneFolder ?? FakePhoneFolder(),
            ),
            phoneBackupRepository: phoneBackups,
            notebookFileRepository: NotebookFileRepository(
              db,
              pdfStore,
              recordingParts.store,
              imageStore: MemoryImageStore(),
              fontStore: MemoryFontStore(),
              archive: archive ?? FakeNotebookArchive(),
            ),
            openedFileRepository: OpenedFileRepository(
              files: openedFiles ?? FakeOpenedFiles(),
            ),
            coverRepository: CoverRepository(coverStore ?? MemoryImageStore()),
            clock: clock,
            designRepository: PageDesignRepository(db),
            practiceNotebook: PracticeNotebook(
              NotebookRepository(db),
              SettingsRepository(db),
            ),
            notebookPdf: pdfWriter == null
                ? null
                : NotebookPdf(
                    PageRepository(db),
                    ImageRepository(db, MemoryImageStore()),
                    fakeFonts(),
                    PdfRepository(db, pdfStore, writer: pdfWriter),
                  ),
            searchRepository: scannedPdf != null
                ? searchRepository(db, scannedPdf)
                : SearchRepository(
                    db,
                    notebookRepository: NotebookRepository(db),
                    pageRepository: PageRepository(db),
                    notebookTextRepository: NotebookTextRepository(
                      pageRepository: PageRepository(db),
                      pdfRepository: PdfRepository(
                        db,
                        pdfStore,
                        reader: FakePdfReader(),
                      ),
                      handwritingRepository: HandwritingRepository(
                        reader: handwriting ?? FakeHandwritingReader(),
                      ),
                      settingsRepository: SettingsRepository(db),
                    ),
                  ),
          ),
          child: const NotebookListScreen(),
        ),
        routes: [
          // Stands in for the editor, which has its own tests.
          GoRoute(
            path: Routes.editor,
            builder: (context, state) => Scaffold(
              body: Text(
                'Editor for ${state.pathParameters['id']}'
                '${state.uri.queryParameters['page'] ?? ''}'
                '${state.uri.queryParameters['find'] ?? ''}',
              ),
            ),
          ),
          GoRoute(
            path: Routes.permissions,
            builder: (context, state) => TextButton(
              onPressed: context.pop,
              child: const Text('Permissions screen'),
            ),
          ),
          GoRoute(
            path: Routes.settings,
            builder: (context, state) => const Text('Settings screen'),
          ),
          GoRoute(
            path: '${Routes.settings}/${Routes.backup}',
            builder: (context, state) => const Text('Backup screen'),
            routes: [
              GoRoute(
                path: Routes.driveBackup,
                builder: (context, state) => TextButton(
                  onPressed: () => context.go(Routes.notebooks),
                  child: const Text('Drive backup screen'),
                ),
              ),
              GoRoute(
                path: Routes.phoneRestore,
                builder: (context, state) => Text(
                  'Bring back ${state.uri.queryParameters['pick'] ?? 'here'}',
                ),
              ),
            ],
          ),
          GoRoute(
            path: Routes.bin,
            builder: (context, state) => ChangeNotifierProvider(
              create: (_) => BinViewModel(
                notebookRepository: NotebookRepository(db),
                settingsRepository: SettingsRepository(db),
                pdfRepository: PdfRepository(
                  db,
                  pdfStore,
                  reader: FakePdfReader(),
                ),
                recordingRepository: recordingParts.repository(db),
                imageRepository: ImageRepository(
                  db,
                  MemoryImageStore(),
                  decoder: FakePictureDecoder(),
                ),
              ),
              child: const BinScreen(),
            ),
          ),
        ],
      ),
    ],
  );
  addTearDown(router.dispose);
  await tester.pumpWidget(
    MultiProvider(
      providers: [
        Provider(create: (_) => SettingsRepository(db)),
        Provider(create: (_) => ReminderRepository(FakeReminders())),
        Provider(
          create: (_) => HandwritingRepository(
            reader: handwriting ?? FakeHandwritingReader(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) =>
              CalculatorViewModel(settingsRepository: context.read()),
        ),
        ChangeNotifierProvider(
          create: (context) => PlanRepository(context.read()),
        ),
        ChangeNotifierProvider(
          create: (_) => SettingsViewModel(
            phoneBackupRepository: phoneBackups ?? FakePhoneBackups(),
          ),
        ),
        ChangeNotifierProvider(
          create: (context) => AppLockViewModel(
            settingsRepository: context.read(),
            phoneLock: FakePhoneLock(),
          ),
        ),
      ],
      child: MaterialApp.router(
        builder: (context, child) => CalculatorLayer(child: child!),
        routerConfig: router,
      ),
    ),
  );
  await tester.pumpAndSettle();
}

/// Waits until the notes are read for searching, and searched.
Future<void> _waitForNoteSearch(
  WidgetTester tester, {
  bool settles = true,
}) async {
  final viewModel = Provider.of<NotebookListViewModel>(
    tester.element(find.byType(NotebookListScreen)),
    listen: false,
  );
  await tester.pump(NotebookListViewModel.noteSearchDelay);
  await readFilesUntil(tester, () async {
    await tester.pump(NotebookListViewModel.noteSearchDelay);
    return viewModel.readingNotes == null;
  });
  if (settles) await tester.pumpAndSettle();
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

/// Stands in for the system's share sheet.
class _FakeShare extends SharePlatform {
  final shared = <ShareParams>[];

  @override
  Future<ShareResult> share(ShareParams params) async {
    shared.add(params);
    return const ShareResult('', ShareResultStatus.success);
  }
}

// The share plugin takes its platform once, so every test shares one.
final _share = _FakeShare();

/// Writes notebook [id] to a notebook file in [archive], and returns its
/// path.
Future<String> _notebookFile(
  AppDatabase db,
  FakeNotebookArchive archive,
  String id, {
  MemoryPdfStore? pdfs,
}) => NotebookFileRepository(
  db,
  pdfs ?? MemoryPdfStore(),
  MemoryRecordingStore(),
  fontStore: MemoryFontStore(),
  archive: archive,
).exportNotebook(id);

Future<void> _chooseFromMenu(
  WidgetTester tester,
  String item, {
  String menu = 'More options',
}) async {
  await tester.tap(find.byTooltip(menu));
  await tester.pumpAndSettle();
  await tester.tap(find.text(item));
  await tester.pumpAndSettle();
}

/// Taps the + button, then [item] in what it offers.
Future<void> _create(WidgetTester tester, String item) async {
  await tester.tap(find.byTooltip('Create'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(item));
  await tester.pumpAndSettle();
}

void main() {
  setUpAll(() => SharePlatform.instance = _share);
  setUp(_share.shared.clear);

  testWidgetsWithDatabase('the menu at the top left lists the app', (
    tester,
    db,
  ) async {
    await _pumpScreen(tester, db);
    // A phone keeps the parts of the app in the menu.
    expect(find.text('Statistics'), findsNothing);

    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    for (final item in [
      'Notebooks',
      'Calendar',
      'Study timer',
      'Calculator',
      'Statistics',
      'Study with friends',
      'Recently deleted',
      'Settings',
      'Help and feedback',
    ]) {
      // The last ones may be further down.
      await tester.scrollUntilVisible(
        find.text(item),
        100,
        scrollable: find.descendant(
          of: find.byType(Drawer),
          matching: find.byType(Scrollable),
        ),
      );
      expect(find.text(item), findsOneWidget, reason: item);
    }
    await tester.ensureVisible(find.text('Calculator'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Calculator'));
    await tester.pumpAndSettle();
    expect(find.byType(Drawer), findsNothing);
    expect(find.byTooltip('Close the calculator'), findsOneWidget);
    // It isn't in the way of the button at the right.
    expect(find.byTooltip('Create').hitTestable(), findsOneWidget);
  });

  testWidgetsWithDatabase('a phone on its side shows parts of the app by '
      'name', (tester, db) async {
    await _pumpScreen(tester, db, size: _phone.flipped);

    expect(find.widgetWithText(TextButton, 'Calendar'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Statistics'), findsOneWidget);
    expect(find.widgetWithText(TextButton, 'Friends'), findsOneWidget);
    expect(find.byTooltip('Menu'), findsOneWidget);
  });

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

    await _create(tester, 'New notebook');
    await tester.enterText(find.byType(TextField), 'Biology');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    // A one-off query: listening to a stream here would wait on a timer
    // that the test's fake clock never runs.
    final notebook = (await db.select(db.notebooks).get()).single;
    expect(notebook.title, 'Biology');
    expect(find.text('Editor for ${notebook.id}'), findsOneWidget);
  });

  testWidgetsWithDatabase('a new notebook starts with the paper and size '
      'picked, and the next one starts the same', (tester, db) async {
    await _pumpScreen(tester, db);

    await _create(tester, 'New notebook');
    await tester.enterText(find.byType(TextField), 'Physics');
    await tester.tap(find.widgetWithText(ChoiceChip, 'Letter'));
    await tester.pumpAndSettle();
    expect(find.textContaining('the usual size in the US'), findsOne);
    await tester.tap(find.widgetWithText(SwitchListTile, 'Landscape'));
    final grid = find.widgetWithText(ChoiceChip, 'Bold grid');
    await tester.ensureVisible(grid);
    await tester.pumpAndSettle();
    await tester.tap(grid);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    final page = (await db.select(db.pages).get()).single;
    expect(page.paper, PaperStyle.boldGrid);
    expect((page.width, page.height), (792, 612));
    expect(
      await SettingsRepository(db).notebookStart(),
      const NotebookStart(
        paper: PagePaper(style: PaperStyle.boldGrid),
        size: PageSize.letter,
        sideways: true,
      ),
    );
  });

  testWidgetsWithDatabase('the New notebook sheet starts as the last one '
      'made', (tester, db) async {
    await SettingsRepository(db).setNotebookStart(
      const NotebookStart(
        paper: PagePaper(style: PaperStyle.handwriting),
        size: PageSize.long,
      ),
    );
    await _pumpScreen(tester, db);

    await _create(tester, 'New notebook');
    bool picked(String label) => tester
        .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label))
        .selected;
    expect(picked('Folio'), isTrue);
    expect(picked('Handwriting'), isTrue);
    expect(picked('A4'), isFalse);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(await db.select(db.notebooks).get(), isEmpty);
  });

  testWidgetsWithDatabase('a new notebook can start from a page design', (
    tester,
    db,
  ) async {
    final design = (await PageDesignRepository(db).save(
      name: 'Lecture layout',
      paper: const PagePaper(style: PaperStyle.lined),
      width: 612,
      height: 936,
      strokes: [
        Stroke(
          id: 'line',
          pageId: 'saved page',
          tool: StrokeTool.pen,
          color: 0xFF000000,
          width: 2,
          points: const [
            StrokePoint(x: 10, y: 10, pressure: 0.5),
            StrokePoint(x: 200, y: 10, pressure: 0.5, time: 8),
          ],
          startedAt: DateTime.utc(2026, 12, 20),
        ),
      ],
    ))!;
    await _pumpScreen(tester, db);

    await _create(tester, 'New notebook');
    expect(
      tester
          .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, 'A plain page'))
          .selected,
      isTrue,
    );
    await tester.tap(find.widgetWithText(ChoiceChip, 'Lecture layout'));
    await tester.pumpAndSettle();
    expect(find.textContaining('a copy of "Lecture layout"'), findsOne);
    expect(find.text('Page size'), findsNothing);
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    final page = (await db.select(db.pages).get()).single;
    expect(page.paper, PaperStyle.lined);
    expect((page.width, page.height), (612, 936));
    final line = (await db.select(db.strokes).get()).single;
    expect(line.pageId, page.id);
    expect((await SettingsRepository(db).notebookStart()).design, design.id);
  });

  testWidgetsWithDatabase('the New notebook sheet starts with the last '
      'design, unless it was deleted', (tester, db) async {
    final designs = PageDesignRepository(db);
    final design = (await designs.save(
      name: 'Lecture layout',
      paper: const PagePaper(),
      width: 612,
      height: 936,
    ))!;
    await SettingsRepository(db)
        .setNotebookStart(NotebookStart(design: design.id));
    await _pumpScreen(tester, db);

    await _create(tester, 'New notebook');
    bool picked(String label) => tester
        .widget<ChoiceChip>(find.widgetWithText(ChoiceChip, label))
        .selected;
    expect(picked('Lecture layout'), isTrue);
    expect(picked('A plain page'), isFalse);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();

    await designs.delete(design.id);
    await designs.save(
      name: 'Lab report',
      paper: const PagePaper(),
      width: 612,
      height: 936,
    );
    await _create(tester, 'New notebook');
    expect(picked('A plain page'), isTrue);
    expect(find.text('Page size'), findsOneWidget);
  });

  testWidgetsWithDatabase('opens a notebook when tapped', (tester, db) async {
    final repository = NotebookRepository(db);
    final notebook = await repository.createNotebook('Biology');
    await _pumpScreen(tester, db);

    await tester.tap(find.text('Biology'));
    await tester.pumpAndSettle();

    expect(find.text('Editor for ${notebook.id}'), findsOneWidget);
  });

  testWidgetsWithDatabase('shares a notebook as a file', (tester, db) async {
    await NotebookRepository(db).createNotebook('Biology');
    final archive = FakeNotebookArchive();
    await _pumpScreen(tester, db, archive: archive);

    // Closing the question shares nothing.
    await _chooseFromMenu(tester, 'Share');
    expect(find.text('Share this notebook'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(_share.shared, isEmpty);

    await _chooseFromMenu(tester, 'Share');
    await tester.tap(find.text('As a notebook'));
    await tester.pumpAndSettle();

    final params = _share.shared.single;
    final file = params.files!.single;
    expect(
      (file.path, file.mimeType),
      ('/exports/Biology.lockinz', 'application/zip'),
    );
    expect(params.subject, 'Biology');
    expect(params.sharePositionOrigin, isNotNull);
    expect(archive.written.keys, ['/exports/Biology.lockinz']);
  });

  testWidgetsWithDatabase('shares a notebook as a PDF anyone can open', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final archive = FakeNotebookArchive();
    final writer = FakePdfWriter();
    await _pumpScreen(tester, db, archive: archive, pdfWriter: writer);

    await _chooseFromMenu(tester, 'Share');
    await tester.tap(find.text('As a PDF'));
    await tester.pumpAndSettle();

    final file = _share.shared.single.files!.single;
    expect(file.mimeType, 'application/pdf');
    expect(file.path, writer.writes.single.path);
    expect(file.path, endsWith('Biology.pdf'));
    expect(writer.writes.single.pages, hasLength(1));
    expect(archive.written, isEmpty);
    expect(await NotebookRepository(db).hasNotebook(notebook.id), isTrue);
  });

  testWidgetsWithDatabase("says so when the PDF can't be made", (
    tester,
    db,
  ) async {
    await NotebookRepository(db).createNotebook('Biology');
    await _pumpScreen(tester, db);

    await _chooseFromMenu(tester, 'Share');
    await tester.tap(find.text('As a PDF'));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't make the PDF."), findsOneWidget);
    expect(_share.shared, isEmpty);
    expect(tester.takeException(), isStateError);
  });

  testWidgetsWithDatabase('says so when the notebook file can\'t be made', (
    tester,
    db,
  ) async {
    await NotebookRepository(db).createNotebook('Biology');
    final archive = FakeNotebookArchive()..writeError = Exception('Disk full');
    await _pumpScreen(tester, db, archive: archive);

    await _chooseFromMenu(tester, 'Share');
    await tester.tap(find.text('As a notebook'));
    await tester.pumpAndSettle();

    expect(find.text("Couldn't make the notebook file."), findsOneWidget);
    expect(_share.shared, isEmpty);
    // The app reports the error too.
    expect(tester.takeException(), isException);
  });

  testWidgetsWithDatabase('opens a notebook file, then its notebook', (
    tester,
    db,
  ) async {
    final notebooks = NotebookRepository(db);
    final notebook = await notebooks.createNotebook('Biology');
    final archive = FakeNotebookArchive();
    final path = await _notebookFile(db, archive, notebook.id);
    await notebooks.deleteNotebook(notebook.id);
    final picker = _pickFile(XFile(path, name: 'Biology.lockinz'));
    await _pumpScreen(tester, db, archive: archive);

    await _create(tester, 'Open notebook file');

    expect(picker.acceptedTypeGroups!.single.extensions, ['lockinz']);
    expect(find.text('Editor for ${notebook.id}'), findsOneWidget);
  });

  testWidgetsWithDatabase('asks before replacing a notebook, or keeps both', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final archive = FakeNotebookArchive();
    final path = await _notebookFile(db, archive, notebook.id);
    _pickFile(XFile(path, name: 'Biology.lockinz'));
    await _pumpScreen(tester, db, archive: archive);

    await _create(tester, 'Open notebook file');

    expect(find.text('Replace "Biology"?'), findsOneWidget);
    expect(
      find.textContaining('Both were last changed at the same time.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Keep both'));
    await tester.pumpAndSettle();

    final copy = (await db.select(db.notebooks).get()).singleWhere(
      (row) => row.title == 'Biology (2)',
    );
    expect(find.text('Editor for ${copy.id}'), findsOneWidget);
  });

  testWidgetsWithDatabase('says what\'s wrong with files it can\'t open', (
    tester,
    db,
  ) async {
    final archive = FakeNotebookArchive();
    archive.written['/Download/new.lockinz'] = (
      entries: {
        'manifest.json': utf8.encode(
          jsonEncode({
            'type': 'lockinz',
            'version': 99,
            'minReaderVersion': 99,
            'notebooks': <Object>[],
          }),
        ),
      },
      files: {},
    );
    _pickFile(XFile('/Download/new.lockinz', name: 'new.lockinz'));
    await _pumpScreen(tester, db, archive: archive);

    await _create(tester, 'Open notebook file');
    expect(
      find.text(
        'new.lockinz was made with a newer version of LockIn Z. Update the '
        'app to open it.',
      ),
      findsOneWidget,
    );

    // Messages wait their turn.
    await tester.pump(const Duration(seconds: 10));
    await tester.pumpAndSettle();
    _pickFile(XFile('/Download/photo.jpg', name: 'photo.jpg'));
    await _create(tester, 'Open notebook file');
    expect(
      find.text(
        "photo.jpg couldn't be opened. It may be damaged, or not a LockIn Z "
        'notebook file.',
      ),
      findsOneWidget,
    );
  });

  testWidgetsWithDatabase('imports files other apps open with it', (
    tester,
    db,
  ) async {
    final notebooks = NotebookRepository(db);
    final biology = await notebooks.createNotebook('Biology');
    final chemistry = await notebooks.createNotebook('Chemistry');
    final archive = FakeNotebookArchive();
    final biologyFile = await _notebookFile(db, archive, biology.id);
    final chemistryFile = await _notebookFile(db, archive, chemistry.id);
    await notebooks.deleteNotebook(biology.id);
    await notebooks.deleteNotebook(chemistry.id);
    final opened = FakeOpenedFiles()
      ..waiting.add(
        sentFile(biologyFile, FileKind.notebook, name: 'Biology.lockinz'),
      );

    // Opened with a file.
    await _pumpScreen(tester, db, archive: archive, openedFiles: opened);
    expect(find.text('Editor for ${biology.id}'), findsOneWidget);

    // A file opened while a notebook is open.
    opened.open(
      sentFile(chemistryFile, FileKind.notebook, name: 'Chemistry.lockinz'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Editor for ${chemistry.id}'), findsOneWidget);
  });

  group('a PDF another app sends', () {
    Finder editorFor(String id) => find.text('Editor for $id');

    /// The IDs of the notebooks, the newest first.
    Future<List<String>> ids(AppDatabase db) async =>
        [for (final row in await db.select(db.notebooks).get()) row.id]
          ..sort((a, b) => b.compareTo(a));

    testWidgetsWithDatabase('opens as a new notebook', (tester, db) async {
      final opened = FakeOpenedFiles()
        ..waiting.add(sentFile('/cache/Lesson 3.pdf', FileKind.pdf));

      await _pumpScreen(tester, db, openedFiles: opened);
      final [first] = await ids(db);
      expect(editorFor(first), findsOneWidget);
      expect(opened.timesDone, 1);

      // While a notebook is open.
      opened.open(sentFile('/cache/Lesson 4.pdf', FileKind.pdf));
      await tester.pumpAndSettle();
      final [second, _] = await ids(db);
      expect(editorFor(second), findsOneWidget);
      expect(opened.timesDone, 2);
    });

    testWidgetsWithDatabase('puts away the keyboard of a search', (
      tester,
      db,
    ) async {
      final opened = FakeOpenedFiles();
      final reader = _SlowPdfReader();
      await _pumpScreen(tester, db, openedFiles: opened, pdfReader: reader);
      await tester.tap(find.byTooltip('Search'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField), 'lesson');
      await _waitForNoteSearch(tester);
      expect(tester.testTextInput.isVisible, isTrue);
      final box = tester.state(find.byType(EditableText));

      // A bar shows meanwhile. It mustn't bring a new search box, which would
      // take the keyboard, also from under the notebook.
      opened.open(sentFile('/cache/Lesson 3.pdf', FileKind.pdf));
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(tester.state(find.byType(EditableText)), same(box));

      reader.isReady.complete();
      await tester.pumpAndSettle();
      final [id] = await ids(db);
      expect(editorFor(id), findsOneWidget);
      expect(tester.testTextInput.isVisible, isFalse);

      GoRouter.of(tester.element(editorFor(id))).pop();
      await tester.pumpAndSettle();
      expect(find.widgetWithText(TextField, 'lesson'), findsOneWidget);
    });

    testWidgetsWithDatabase('opens the notebook that has it already', (
      tester,
      db,
    ) async {
      final opened = FakeOpenedFiles()
        ..waiting.add(sentFile('/cache/Lesson 3.pdf', FileKind.pdf));
      await _pumpScreen(tester, db, openedFiles: opened);
      final [first] = await ids(db);

      opened.open(sentFile('/cache/Lesson 3.pdf', FileKind.pdf));
      await tester.pumpAndSettle();
      expect(await ids(db), [first]);
      expect(editorFor(first), findsOneWidget);
      expect(
        find.text('You opened this PDF before. Here are your notes on it.'),
        findsOneWidget,
      );

      // Unless the user wants another, without notes.
      await tester.tap(find.text('Import again'));
      await tester.pumpAndSettle();
      final [second, _] = await ids(db);
      expect(second, isNot(first));
      expect(editorFor(second), findsOneWidget);
    });

    testWidgetsWithDatabase('is added with the others, in the open folder', (
      tester,
      db,
    ) async {
      final opened = FakeOpenedFiles();
      await _pumpScreen(tester, db, openedFiles: opened);
      final viewModel = Provider.of<NotebookListViewModel>(
        tester.element(find.byType(NotebookListScreen)),
        listen: false,
      );
      await viewModel.importPdf('/cache/One.pdf', fileName: 'One.pdf');
      viewModel.openFolder((await viewModel.createFolder('School')).id);

      opened.open(
        SentFiles([
          for (final name in ['One', 'Two', 'Three'])
            OpenedFile(
              path: '/cache/$name.pdf',
              name: '$name.pdf',
              kind: FileKind.pdf,
            ),
        ]),
      );
      await tester.pumpAndSettle();

      expect(
        find.text(
          'Imported 2 PDFs into School. 1 was in your notebooks already.',
        ),
        findsOneWidget,
      );
      expect(find.text('Two'), findsOneWidget);
      expect(find.text('Three'), findsOneWidget);
      expect(find.text('One'), findsNothing);
      expect(await ids(db), hasLength(3));
    });

    testWidgetsWithDatabase("doesn't end a recording by itself", (
      tester,
      db,
    ) async {
      final parts = FakeRecordingParts();
      final recordings = parts.repository(db);
      final biology = await NotebookRepository(db).createNotebook('Biology');
      final opened = FakeOpenedFiles();
      await _pumpScreen(
        tester,
        db,
        openedFiles: opened,
        recordings: recordings,
      );
      await tester.tap(find.text('Biology'));
      await tester.pumpAndSettle();
      final recording = await recordings.startRecording(biology.id);

      opened.open(sentFile('/cache/Lesson 3.pdf', FileKind.pdf));
      await tester.pumpAndSettle();
      expect(editorFor(biology.id), findsOneWidget);
      expect(
        find.text(
          '"Lesson 3" is in your notebooks. Opening it now would end your '
          'recording.',
        ),
        findsOneWidget,
      );
      final [lesson, _] = await ids(db);
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();
      expect(editorFor(lesson), findsOneWidget);
      await recording.stop();
    });

    testWidgetsWithDatabase('that cannot be read leaves what is open', (
      tester,
      db,
    ) async {
      final biology = await NotebookRepository(db).createNotebook('Biology');
      final opened = FakeOpenedFiles();
      await _pumpScreen(
        tester,
        db,
        openedFiles: opened,
        pdfReader: FakePdfReader(null),
      );
      await tester.tap(find.text('Biology'));
      await tester.pumpAndSettle();

      opened.open(sentFile('/cache/Locked.pdf', FileKind.pdf));
      await tester.pumpAndSettle();
      expect(editorFor(biology.id), findsOneWidget);
      expect(
        find.text(
          "Locked.pdf couldn't be opened. It may be damaged or locked with a "
          'password.',
        ),
        findsOneWidget,
      );
    });

    testWidgetsWithDatabase('can take a while, or be given up', (
      tester,
      db,
    ) async {
      final opened = FakeOpenedFiles();
      await _pumpScreen(tester, db, openedFiles: opened);

      opened.openSlowly();
      await tester.pump(const Duration(milliseconds: 100));
      expect(find.text('Getting the file…'), findsNothing);
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      expect(find.text('Getting the file…'), findsOneWidget);
      opened.copying!.complete(sentFile('/cache/Big.pdf', FileKind.pdf));
      opened.copying = null;
      await tester.pumpAndSettle();
      expect(find.text('Getting the file…'), findsNothing);
      final [big] = await ids(db);
      expect(editorFor(big), findsOneWidget);

      opened.openSlowly();
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(find.text('Getting the file…'), findsNothing);
      expect(opened.copying, isNull);

      // The next one comes as usual.
      opened.open(sentFile('/cache/Small.pdf', FileKind.pdf));
      await tester.pumpAndSettle();
      expect(await ids(db), hasLength(2));
    });
  });

  testWidgetsWithDatabase("says what it can't open", (tester, db) async {
    final opened = FakeOpenedFiles();
    await _pumpScreen(tester, db, openedFiles: opened);

    OpenedFile file(String name, FileKind kind) =>
        OpenedFile(path: '/cache/$name', name: name, kind: kind);
    for (final (sent, message) in [
      (
        SentFiles([file('Report.docx', FileKind.office)]),
        "LockIn Z can't open Word, PowerPoint or Excel files. Save "
            'Report.docx as a PDF, then open that.',
      ),
      (
        SentFiles([file('song.mp3', FileKind.unknown)]),
        "LockIn Z can't open song.mp3. It opens PDFs, pictures and notebook "
            'files.',
      ),
      (
        SentFiles([file('Lesson.PDF', FileKind.unknown)]),
        "Lesson.PDF couldn't be opened. It may be damaged.",
      ),
      (const SentFiles([], failed: 1), "Couldn't open the file."),
      (const SentFiles([], failed: 3), "Couldn't open the files."),
      (
        SentFiles([
          file('a.mp3', FileKind.unknown),
          file('b.mp3', FileKind.unknown),
        ], failed: 1),
        "Couldn't open the files.",
      ),
      (
        const SentFiles([], failed: 1, noRoom: true),
        "There isn't enough room on your phone. Free some up, then try again.",
      ),
    ]) {
      opened.open(sent);
      await tester.pumpAndSettle();
      expect(find.text(message), findsOneWidget);
      await tester.pump(const Duration(seconds: 10));
      await tester.pumpAndSettle();
    }
    expect(opened.timesDone, 7);
    expect(find.text('No notebooks yet'), findsOneWidget);
  });

  testWidgetsWithDatabase('restores a backup', (tester, db) async {
    final notebooks = NotebookRepository(db);
    final biology = await notebooks.createNotebook('Biology');
    final chemistry = await notebooks.createNotebook('Chemistry');
    final archive = FakeNotebookArchive();
    final path = await NotebookFileRepository(
      db,
      MemoryPdfStore(),
      MemoryRecordingStore(),
      fontStore: MemoryFontStore(),
      archive: archive,
    ).exportEverything(settings: const {});
    await notebooks.deleteNotebook(biology.id);
    await notebooks.deleteNotebook(chemistry.id);
    _pickFile(XFile(path, name: 'LockIn Z backup.lockinz'));
    await _pumpScreen(tester, db, archive: archive);

    await _create(tester, 'Open notebook file');

    expect(
      find.text(
        'Restored 2 notebooks and your calendar, folders and settings.',
      ),
      findsOneWidget,
    );
    expect(find.text('Biology'), findsOneWidget);
    expect(find.text('Chemistry'), findsOneWidget);
  });

  testWidgetsWithDatabase('opens Settings from the menu, which says when '
      'backing up fails', (tester, db) async {
    final phoneBackups = FakePhoneBackups();
    await _pumpScreen(tester, db, phoneBackups: phoneBackups);
    final mark = find.bySemanticsLabel(RegExp("The last backup didn't work"));
    await tester.tap(find.byTooltip('Menu'));
    await tester.pumpAndSettle();
    expect(mark, findsNothing);

    phoneBackups.current = const PhoneBackupStatus(
      isOn: true,
      problem: PhoneBackupProblem.full,
    );
    await tester.pumpAndSettle();
    expect(mark, findsOneWidget);
    // Nothing to worry about once the user turned it off.
    phoneBackups.current = const PhoneBackupStatus(
      isOn: false,
      problem: PhoneBackupProblem.full,
    );
    await tester.pumpAndSettle();
    expect(mark, findsNothing);

    await tester.tap(find.text('Settings'));
    await tester.pumpAndSettle();
    expect(find.text('Settings screen'), findsOneWidget);
  });

  testWidgetsWithDatabase('backs up on this device a while after a change, '
      'but not too often', (tester, db) async {
    var now = DateTime(2026, 12, 25, 9);
    final phoneBackups = FakePhoneBackups();
    await _pumpScreen(tester, db, phoneBackups: phoneBackups, clock: () => now);
    final notebooks = NotebookRepository(db);
    Future<void> change() async {
      await notebooks.createNotebook('Biology');
      await tester.pumpAndSettle();
    }

    Future<void> wait(Duration time) async {
      now = now.add(time);
      await tester.pump(time);
      await tester.pumpAndSettle();
    }

    // The first one is for what changed right before the app closed.
    expect(phoneBackups.made, isEmpty);
    await wait(const Duration(seconds: 21));
    expect(phoneBackups.made, [false]);

    await change();
    await wait(const Duration(minutes: 2));
    expect(phoneBackups.made, hasLength(1));
    await wait(const Duration(minutes: 3));
    expect(phoneBackups.made, hasLength(2));

    await wait(const Duration(hours: 1));
    expect(phoneBackups.made, hasLength(2));
    await change();
    await wait(const Duration(seconds: 61));
    expect(phoneBackups.made, hasLength(3));

    // The clock was set back.
    now = now.subtract(const Duration(days: 40));
    await change();
    await wait(const Duration(seconds: 61));
    expect(phoneBackups.made, hasLength(4));
  });

  group('a backup from before the app was installed', () {
    testWidgetsWithDatabase('is brought back if the user wants to', (
      tester,
      db,
    ) async {
      final phoneBackups = FakePhoneBackups()
        ..earlier = EarlierBackup(savedAt: DateTime.now(), canRead: true);
      await _pumpScreen(tester, db, phoneBackups: phoneBackups);

      expect(find.text('Restore your notebooks?'), findsOneWidget);
      expect(
        find.textContaining('still has your backup from today, '),
        findsOneWidget,
      );
      expect(find.textContaining('Use this folder'), findsNothing);
      await tester.tap(find.text('Restore'));
      await tester.pumpAndSettle();

      expect(find.text('Bring back here'), findsOneWidget);
    });

    testWidgetsWithDatabase('needs its folder if Android hides it', (
      tester,
      db,
    ) async {
      final phoneBackups = FakePhoneBackups()
        ..earlier = EarlierBackup(
          savedAt: DateTime(2025, 3, 5),
          canRead: false,
        );
      await _pumpScreen(tester, db, phoneBackups: phoneBackups);

      expect(
        find.textContaining('still has your backup from Wed, Mar 5, 2025.'),
        findsOneWidget,
      );
      expect(find.textContaining('tap "Use this folder"'), findsOneWidget);
      await tester.tap(find.text('Restore'));
      await tester.pumpAndSettle();

      expect(find.text('Bring back 1'), findsOneWidget);
    });

    testWidgetsWithDatabase('can wait, and then Google Drive is next', (
      tester,
      db,
    ) async {
      final phoneBackups = FakePhoneBackups()
        ..earlier = EarlierBackup(savedAt: DateTime.now(), canRead: true);
      await _pumpScreen(
        tester,
        db,
        phoneBackups: phoneBackups,
        backups: DriveBackupRepository(
          db,
          MemoryPdfStore(),
          MemoryRecordingStore(),
          fontStore: MemoryFontStore(),
          account: FakeGoogleAccount(),
          network: FakeNetworkStatus(),
        ),
      );
      expect(find.text('Drive backup screen'), findsNothing);

      await tester.tap(find.text('Not now'));
      await tester.pumpAndSettle();

      expect(find.text('Drive backup screen'), findsOneWidget);
    });
  });

  testWidgetsWithDatabase('says when the files of a backup are elsewhere', (
    tester,
    db,
  ) async {
    final pdfs = MemoryPdfStore();
    final notebooks = NotebookRepository(db);
    final notebook = await PdfRepository(
      db,
      pdfs,
      reader: FakePdfReader(),
    ).importPdf('/Download/Week 1.pdf', fileName: 'Week 1.pdf');
    final archive = FakeNotebookArchive();
    final path = await _notebookFile(db, archive, notebook.id, pdfs: pdfs);
    // As the app's own backups are: they only say where the files are.
    archive.written[path] = (
      entries: {
        ...archive.written[path]!.entries,
        'copies.json': utf8.encode(
          jsonEncode({pdfs.files.keys.single: 'Week 1/Week 1.pdf'}),
        ),
      },
      files: const {},
    );
    await notebooks.deleteNotebook(notebook.id);
    pdfs.files.clear();
    _pickFile(XFile(path, name: 'LockIn Z backup.lockinz'));
    await _pumpScreen(tester, db, archive: archive);

    await _create(tester, 'Open notebook file');
    expect(
      find.textContaining("A PDF, picture or recording isn't in this file"),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.text('No notebooks yet'), findsOneWidget);

    await _create(tester, 'Open notebook file');
    await tester.tap(find.text('Use the folder'));
    await tester.pumpAndSettle();
    expect(find.text('Bring back here'), findsOneWidget);
  });

  testWidgetsWithDatabase('asks for what it uses the first time it opens, '
      'then about Google Drive', (tester, db) async {
    final pdfs = MemoryPdfStore();
    await PdfRepository(
      db,
      pdfs,
      reader: FakePdfReader(),
    ).importPdf('/Download/Week 1.pdf', fileName: 'Week 1.pdf');
    final phoneFolder = FakePhoneFolder()..isAllowed = false;
    await _pumpScreen(
      tester,
      db,
      pdfs: pdfs,
      phoneFolder: phoneFolder,
      backups: DriveBackupRepository(
        db,
        pdfs,
        MemoryRecordingStore(),
        fontStore: MemoryFontStore(),
        account: FakeGoogleAccount(),
        network: FakeNetworkStatus(),
      ),
      isFirstTime: true,
    );
    expect(phoneFolder.files, isEmpty);

    // The user allows it there.
    phoneFolder.isAllowed = true;
    await tester.tap(find.text('Permissions screen'));
    await tester.pumpAndSettle();

    expect(phoneFolder.files, {'Week 1/Week 1.pdf'});
    expect(find.text('Drive backup screen'), findsOneWidget);
  });

  testWidgetsWithDatabase('has something to try things in for new people, '
      'after the questions', (tester, db) async {
    final backups = DriveBackupRepository(
      db,
      MemoryPdfStore(),
      MemoryRecordingStore(),
      fontStore: MemoryFontStore(),
      account: FakeGoogleAccount(),
      network: FakeNetworkStatus(),
    );
    await _pumpScreen(tester, db, isFirstTime: true, backups: backups);
    await tester.tap(find.text('Permissions screen'));
    await tester.pumpAndSettle();
    // Notebooks may still come back from Google Drive there.
    expect(find.text('Drive backup screen'), findsOneWidget);
    expect(await NotebookRepository(db).hasAny(), isFalse);
    await tester.tap(find.text('Drive backup screen'));
    await tester.pumpAndSettle();
    expect(find.text('Getting started'), findsOneWidget);
    expect(find.text('No notebooks yet'), findsNothing);
    await tester.tap(find.text('Skip'));
    await tester.pumpAndSettle();

    // Once it's deleted it stays away.
    await _chooseFromMenu(tester, 'Delete');
    await _pumpScreen(tester, db, backups: backups);
    expect(find.text('Getting started'), findsNothing);
    expect(find.text('No notebooks yet'), findsOneWidget);
  });

  testWidgetsWithDatabase('has it the next time when the app was closed '
      'meanwhile', (tester, db) async {
    await _pumpScreen(tester, db, isFirstTime: true);
    expect(find.text('Permissions screen'), findsOneWidget);
    expect(await NotebookRepository(db).hasAny(), isFalse);

    // Its page asks once, however it's left.
    await _pumpScreen(tester, db);
    expect(find.text('Getting started'), findsOneWidget);
  });

  testWidgetsWithDatabase('works without it when it cannot be made', (
    tester,
    db,
  ) async {
    await db.customStatement('ALTER TABLE page_texts RENAME TO elsewhere');
    await _pumpScreen(tester, db, isFirstTime: true);
    await tester.tap(find.text('Permissions screen'));
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNotNull);
    expect(find.text('No notebooks yet'), findsOneWidget);
    // The guide leaves it out.
    expect(find.text('1 of 2'), findsOneWidget);
  });

  testWidgetsWithDatabase('asks about Google Drive backup the first time it '
      'opens', (tester, db) async {
    final backups = DriveBackupRepository(
      db,
      MemoryPdfStore(),
      MemoryRecordingStore(),
      fontStore: MemoryFontStore(),
      account: FakeGoogleAccount(),
      network: FakeNetworkStatus(),
    );

    await _pumpScreen(tester, db, backups: backups);
    expect(find.text('Drive backup screen'), findsOneWidget);

    await _pumpScreen(tester, db, backups: backups);
    expect(find.text('Drive backup screen'), findsNothing);
    expect(find.text('No notebooks yet'), findsOneWidget);
  });

  testWidgetsWithDatabase('asks about Google Drive the next time when it '
      'opens with a file', (tester, db) async {
    final backups = DriveBackupRepository(
      db,
      MemoryPdfStore(),
      MemoryRecordingStore(),
      fontStore: MemoryFontStore(),
      account: FakeGoogleAccount(),
      network: FakeNetworkStatus(),
    );
    final notebooks = NotebookRepository(db);
    final biology = await notebooks.createNotebook('Biology');
    final archive = FakeNotebookArchive();
    final file = await _notebookFile(db, archive, biology.id);
    await notebooks.deleteNotebook(biology.id);
    final opened = FakeOpenedFiles()
      ..waiting.add(sentFile(file, FileKind.notebook, name: 'Biology.lockinz'));

    await _pumpScreen(
      tester,
      db,
      archive: archive,
      openedFiles: opened,
      backups: backups,
    );
    expect(find.text('Editor for ${biology.id}'), findsOneWidget);

    await _pumpScreen(tester, db, backups: backups);
    expect(find.text('Drive backup screen'), findsOneWidget);
  });

  testWidgetsWithDatabase('offers to back up to Google Drive', (
    tester,
    db,
  ) async {
    final account = FakeGoogleAccount();
    final backups = DriveBackupRepository(
      db,
      MemoryPdfStore(),
      MemoryRecordingStore(),
      fontStore: MemoryFontStore(),
      account: account,
      network: FakeNetworkStatus(),
    );
    await backups.connect();
    await backups.setMode(DriveBackupMode.ask);
    await NotebookRepository(db).createNotebook('Biology');
    await _pumpScreen(tester, db, backups: backups);

    const offer =
        "Some of your changes aren't in your Google Drive backup yet.";
    expect(find.text(offer), findsOneWidget);
    await tester.tap(find.text('Back up'));
    await tester.pumpAndSettle();

    expect(find.text('Backed up to Google Drive.'), findsOneWidget);
    expect(find.text(offer), findsNothing);
    expect(account.drive.appJson('backup.json')['notebooks'], hasLength(1));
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

  testWidgetsWithDatabase(
    'deleting puts a notebook in Recently deleted, and it comes back',
    (tester, db) async {
      final repository = NotebookRepository(db);
      await repository.createNotebook('Biology');
      await _pumpScreen(tester, db);

      await _chooseFromMenu(tester, 'Delete');
      expect(find.text('Biology'), findsNothing);
      expect(find.text('No notebooks yet'), findsOneWidget);
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.text('Biology'), findsOneWidget);

      await _chooseFromMenu(tester, 'Delete');
      await tester.tap(find.byTooltip('Menu'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Recently deleted'));
      await tester.pumpAndSettle();
      expect(find.text('Biology'), findsOneWidget);
      expect(find.text('30 days left'), findsOneWidget);

      await tester.tap(find.byTooltip('Restore Biology'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Nothing here'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();
      expect(find.text('Biology'), findsOneWidget);
    },
  );

  testWidgetsWithDatabase('phones show an icon button, tablets a labeled one', (
    tester,
    db,
  ) async {
    await _pumpScreen(tester, db);
    expect(find.byTooltip('Create'), findsOneWidget);
    expect(find.text('Create'), findsNothing);

    tester.view.physicalSize = _tablet;
    await tester.pumpAndSettle();
    expect(find.text('Create'), findsOneWidget);
  });

  testWidgetsWithDatabase('imports a PDF and opens it', (tester, db) async {
    final picker = _pickFile(XFile('/Download/Week 1.pdf', name: 'Week 1.pdf'));
    await _pumpScreen(tester, db);

    await _create(tester, 'Import PDF');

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

    await _create(tester, 'Import PDF');

    expect(find.textContaining("notes.pdf couldn't be opened"), findsOneWidget);
    expect(await db.select(db.notebooks).get(), isEmpty);
  });

  testWidgetsWithDatabase('does nothing when no file is picked', (
    tester,
    db,
  ) async {
    _pickFile(null);
    await _pumpScreen(tester, db);

    await _create(tester, 'Import PDF');

    expect(find.text('No notebooks yet'), findsOneWidget);
    expect(find.byType(SnackBar), findsNothing);
  });

  group('folders', () {
    /// Saves a folder called [name] on the home screen, with [notebooks] in
    /// it, and returns its ID.
    Future<String> folderWith(
      AppDatabase db,
      String name, [
      List<String> notebooks = const [],
    ]) async {
      final settings = SettingsRepository(db);
      final folder = Folder(
        id: 'folder-$name',
        name: name,
        createdAt: DateTime.utc(2026),
      );
      var library = (await settings.library()).withFolder(folder);
      for (final id in notebooks) {
        library = library.withNotebookIn(id, folder.id);
      }
      await settings.setLibrary(library);
      return folder.id;
    }

    testWidgetsWithDatabase('a new notebook goes in the open folder', (
      tester,
      db,
    ) async {
      await _pumpScreen(tester, db);

      await _create(tester, 'New folder');
      await tester.enterText(find.byType(TextField), 'Biology');
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();
      expect(find.text('Empty'), findsOneWidget);

      await tester.tap(find.text('Biology'));
      await tester.pumpAndSettle();
      expect(find.text('This folder is empty'), findsOneWidget);

      await _create(tester, 'New notebook');
      await tester.enterText(find.byType(TextField), 'Cells');
      await tester.tap(find.text('Create'));
      await tester.pumpAndSettle();

      final notebook = (await db.select(db.notebooks).get()).single;
      final library = await SettingsRepository(db).library();
      expect(library.folders[library.folderOf(notebook.id)]?.name, 'Biology');
    });

    testWidgetsWithDatabase('notebooks move into folders, and Back comes '
        'out', (tester, db) async {
      await NotebookRepository(db).createNotebook('Cells');
      await folderWith(db, 'Biology');
      await _pumpScreen(tester, db);

      await _chooseFromMenu(tester, 'Move to');
      await tester.tap(
        find.descendant(
          of: find.byType(SimpleDialog),
          matching: find.text('Biology'),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Cells'), findsNothing);
      expect(find.text('1 notebook'), findsOneWidget);

      await tester.tap(find.text('Biology'));
      await tester.pumpAndSettle();
      expect(find.text('Cells'), findsOneWidget);

      await tester.tap(find.byTooltip('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Cells'), findsNothing);
      expect(find.text('Biology'), findsOneWidget);
    });

    testWidgetsWithDatabase("deleting a folder keeps what's in it", (
      tester,
      db,
    ) async {
      final notebook = await NotebookRepository(db).createNotebook('Cells');
      await folderWith(db, 'Biology', [notebook.id]);
      await _pumpScreen(tester, db);
      expect(find.text('Cells'), findsNothing);

      await _chooseFromMenu(tester, 'Delete folder', menu: 'Folder options');
      await tester.tap(find.widgetWithText(TextButton, 'Delete folder'));
      await tester.pumpAndSettle();

      expect(find.text('Biology'), findsNothing);
      expect(find.text('Cells'), findsOneWidget);
      expect(await db.select(db.notebooks).get(), hasLength(1));
    });

    testWidgetsWithDatabase('a long press picks notebooks to move together', (
      tester,
      db,
    ) async {
      final notebooks = NotebookRepository(db);
      for (final title in ['Cells', 'Genes', 'Wars']) {
        await notebooks.createNotebook(title);
      }
      await folderWith(db, 'Biology');
      await _pumpScreen(tester, db);

      await tester.longPress(find.text('Cells'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsOneWidget);
      expect(find.byTooltip('Create'), findsNothing);
      // A tap picks another, instead of opening it.
      await tester.tap(find.text('Genes'));
      await tester.pumpAndSettle();
      expect(find.text('2 selected'), findsOneWidget);
      expect(
        find.byWidgetPredicate((mark) => mark is SelectMark && mark.selected),
        findsNWidgets(2),
      );
      // The others show they can be picked.
      expect(find.byType(SelectMark), findsNWidgets(4));

      await tester.tap(find.byTooltip('Move to'));
      await tester.pumpAndSettle();
      await tester.tap(
        find.descendant(
          of: find.byType(SimpleDialog),
          matching: find.text('Biology'),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('2 notebooks'), findsOneWidget);
      expect(find.text('Wars'), findsOneWidget);
      expect(find.text('Cells'), findsNothing);
      expect(find.textContaining('selected'), findsNothing);
      expect(find.byTooltip('Create'), findsOneWidget);
    });

    /// Holds [held], drags it to [to], and doesn't let go yet.
    Future<TestGesture> drag(
      WidgetTester tester,
      Finder held,
      Offset to,
    ) async {
      final gesture = await tester.startGesture(tester.getCenter(held));
      await tester.pump(kLongPressTimeout + const Duration(milliseconds: 20));
      await gesture.moveTo(Offset.lerp(tester.getCenter(held), to, 0.5)!);
      await tester.pump();
      await gesture.moveTo(to);
      await tester.pump(const Duration(milliseconds: 200));
      return gesture;
    }

    testWidgetsWithDatabase(
      'what is picked can be held and dragged into a folder, with Undo',
      (tester, db) async {
        final notebooks = NotebookRepository(db);
        for (final title in ['Cells', 'Genes', 'Wars']) {
          await notebooks.createNotebook(title);
        }
        await folderWith(db, 'Biology');
        await folderWith(db, 'Lab');
        await _pumpScreen(tester, db);

        await tester.longPress(find.text('Cells'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Lab'));
        await tester.pumpAndSettle();
        expect(find.text('2 selected'), findsOneWidget);

        final biology = find.widgetWithText(FolderCard, 'Biology');
        final gesture = await drag(
          tester,
          find.text('Cells'),
          tester.getCenter(biology),
        );
        // Both under the finger, and the folder open for them.
        expect(
          find.descendant(of: find.byType(DragPile), matching: find.text('2')),
          findsOneWidget,
        );
        expect(tester.widget<FolderCard>(biology).isUnderDrag, isTrue);
        await gesture.up();
        await tester.pumpAndSettle();

        expect(find.byType(DragPile), findsNothing);
        expect(find.text('1 notebook, 1 folder'), findsOneWidget);
        expect(find.text('Cells'), findsNothing);
        expect(find.text('Lab'), findsNothing);
        expect(find.text('Genes'), findsOneWidget);
        expect(find.textContaining('selected'), findsNothing);
        expect(
          find.text('Moved 1 folder and 1 notebook to Biology.'),
          findsOneWidget,
        );

        await tester.tap(find.text('Undo'));
        await tester.pumpAndSettle();
        expect(find.text('Cells'), findsOneWidget);
        expect(find.text('Lab'), findsOneWidget);
        expect(find.text('Empty'), findsNWidgets(2));
      },
    );

    testWidgetsWithDatabase(
      'holding a card that is not picked drags it too, also out of a folder',
      (tester, db) async {
        final notebooks = NotebookRepository(db);
        final cells = await notebooks.createNotebook('Cells');
        final genes = await notebooks.createNotebook('Genes');
        await folderWith(db, 'Biology', [cells.id, genes.id]);
        await _pumpScreen(tester, db);
        await tester.tap(find.text('Biology'));
        await tester.pumpAndSettle();

        final gesture = await drag(
          tester,
          find.text('Cells'),
          tester.getCenter(find.text('Home')),
        );
        expect(find.text('1 selected'), findsOneWidget);
        await gesture.up();
        await tester.pumpAndSettle();

        expect(find.text('Moved 1 notebook to Home.'), findsOneWidget);
        expect(find.text('Genes'), findsOneWidget);
        final library = await SettingsRepository(db).library();
        expect(library.folderOf(cells.id), isNull);
        expect(library.folderOf(genes.id), isNotNull);
      },
    );

    testWidgetsWithDatabase(
      'letting go elsewhere, or on what is dragged, moves nothing',
      (tester, db) async {
        await NotebookRepository(db).createNotebook('Cells');
        await folderWith(db, 'Biology');
        await _pumpScreen(tester, db);
        final biology = find.widgetWithText(FolderCard, 'Biology');

        // On the bar at the top.
        var gesture = await drag(
          tester,
          find.text('Cells'),
          tester.getCenter(find.byType(AppBar)),
        );
        await gesture.up();
        await tester.pumpAndSettle();
        // Still picked, so it can be tried again.
        expect(find.text('1 selected'), findsOneWidget);
        expect(find.byType(SnackBar), findsNothing);

        // A folder and a notebook, on that folder itself.
        gesture = await drag(
          tester,
          biology,
          tester.getCenter(biology) + const Offset(10, 20),
        );
        expect(find.text('2 selected'), findsOneWidget);
        expect(tester.widget<FolderCard>(biology).isUnderDrag, isFalse);
        await gesture.up();
        await tester.pumpAndSettle();
        expect(find.text('2 selected'), findsOneWidget);
        final library = await SettingsRepository(db).library();
        expect(library.placements, isEmpty);
        expect(library.folders.values.single.parentId, isNull);
      },
    );

    testWidgetsWithDatabase('the list scrolls to the folders while dragging', (
      tester,
      db,
    ) async {
      final notebooks = NotebookRepository(db);
      for (var i = 0; i < 30; i++) {
        await notebooks.createNotebook('Note ${100 + i}');
      }
      await folderWith(db, 'Biology');
      await _pumpScreen(tester, db);
      final list = find.byType(CustomScrollView);
      await tester.drag(list, const Offset(0, -3000));
      await tester.pumpAndSettle();
      expect(find.text('Biology'), findsNothing);
      final held = find.textContaining('Note 1').hitTestable().first;
      final title = tester.widget<Text>(held).data!;

      final top = tester.getRect(list).topCenter;
      final gesture = await drag(tester, held, top + const Offset(-90, 30));
      // Held still near the top, until the folder's there.
      for (var i = 0; i < 80; i++) {
        await tester.pump(const Duration(milliseconds: 100));
      }
      final biology = find.widgetWithText(FolderCard, 'Biology');
      expect(biology, findsOneWidget);
      await gesture.moveTo(tester.getCenter(biology));
      await tester.pump(const Duration(milliseconds: 200));
      expect(tester.widget<FolderCard>(biology).isUnderDrag, isTrue);
      await gesture.up();
      await tester.pumpAndSettle();

      expect(find.text('Moved 1 notebook to Biology.'), findsOneWidget);
      final library = await SettingsRepository(db).library();
      final moved = library.placements.keys.single;
      final all = await db.select(db.notebooks).get();
      expect(all.singleWhere((row) => row.id == moved).title, title);
    });

    testWidgetsWithDatabase('picks everything to delete, with Undo for the '
        'notebooks', (tester, db) async {
      final notebooks = NotebookRepository(db);
      final cells = await notebooks.createNotebook('Cells');
      await notebooks.createNotebook('Wars');
      await notebooks.createNotebook('Genes');
      await folderWith(db, 'Biology', [cells.id]);
      await _pumpScreen(tester, db);

      await _chooseFromMenu(tester, 'Select', menu: 'Folder options');
      expect(find.text('1 selected'), findsOneWidget);
      await tester.tap(find.byTooltip('Select all'));
      await tester.pumpAndSettle();
      expect(find.text('3 selected'), findsOneWidget);

      await tester.tap(find.byTooltip('Delete'));
      await tester.pumpAndSettle();
      expect(find.text('Delete 1 folder and 2 notebooks?'), findsOneWidget);
      await tester.tap(find.widgetWithText(TextButton, 'Delete'));
      await tester.pumpAndSettle();

      // The notebook in the folder stays, out on the home screen.
      expect(find.text('Biology'), findsNothing);
      expect(find.text('Wars'), findsNothing);
      expect(find.text('Cells'), findsOneWidget);
      expect(
        find.text('Moved 2 notebooks to Recently deleted.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Undo'));
      await tester.pumpAndSettle();
      expect(find.text('Wars'), findsOneWidget);
      expect(find.text('Genes'), findsOneWidget);
    });

    testWidgetsWithDatabase('Back and the cross let go of what is picked', (
      tester,
      db,
    ) async {
      await NotebookRepository(db).createNotebook('Cells');
      await _pumpScreen(tester, db);

      await _chooseFromMenu(tester, 'Select');
      expect(find.text('1 selected'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsNothing);
      expect(find.text('Cells'), findsOneWidget);

      await tester.longPress(find.text('Cells'));
      await tester.pumpAndSettle();
      await tester.tap(find.byTooltip('Stop selecting'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsNothing);
      // Picking the last one again lets go of it too.
      await tester.longPress(find.text('Cells'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Cells'));
      await tester.pumpAndSettle();
      expect(find.text('1 selected'), findsNothing);
    });

    testWidgetsWithDatabase('one notebook picked can change its cover', (
      tester,
      db,
    ) async {
      final notebooks = NotebookRepository(db);
      final cells = await notebooks.createNotebook('Cells');
      await notebooks.createNotebook('Wars');
      await _pumpScreen(tester, db);
      final semantics = tester.ensureSemantics();

      await tester.longPress(find.text('Cells'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Wars'));
      await tester.pumpAndSettle();
      // Only for one.
      expect(find.byTooltip('Change cover'), findsNothing);
      await tester.tap(find.text('Wars'));
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Change cover'));
      await tester.pumpAndSettle();
      expect(find.text('Choose a photo'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Cover color').at(1));
      await tester.pumpAndSettle();

      final library = await SettingsRepository(db).library();
      expect(library.coverOf(cells.id).color, Folder.colors[1]);
      semantics.dispose();
    });

    testWidgetsWithDatabase('folders take a color', (tester, db) async {
      final id = await folderWith(db, 'Biology');
      await _pumpScreen(tester, db);
      final semantics = tester.ensureSemantics();

      await _chooseFromMenu(tester, 'Color', menu: 'Folder options');
      await tester.tap(find.bySemanticsLabel(colorName(Folder.colors[3])));
      await tester.pumpAndSettle();

      final library = await SettingsRepository(db).library();
      expect(library.folders[id]?.color, Folder.colors[3]);
      semantics.dispose();
    });
  });

  testWidgetsWithDatabase('notebooks sort, pin to the top, and are found by '
      'name', (tester, db) async {
    final notebooks = NotebookRepository(db);
    for (final title in ['Beta', 'Alpha', 'Gamma']) {
      await notebooks.createNotebook(title);
    }
    await _pumpScreen(tester, db, size: _tablet);
    List<String> order() {
      final titles = ['Alpha', 'Beta', 'Gamma'];
      Offset at(String title) => tester.getTopLeft(find.text(title));
      return titles..sort((a, b) {
        final byRow = at(a).dy.compareTo(at(b).dy);
        return byRow != 0 ? byRow : at(a).dx.compareTo(at(b).dx);
      });
    }

    expect(order(), ['Gamma', 'Alpha', 'Beta']);

    await tester.tap(find.byTooltip('Sort'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Name'));
    await tester.pumpAndSettle();
    expect(order(), ['Alpha', 'Beta', 'Gamma']);

    await tester.tap(
      find.descendant(
        of: find.widgetWithText(NotebookCard, 'Gamma'),
        matching: find.byTooltip('More options'),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pin to top'));
    await tester.pumpAndSettle();
    expect(order(), ['Gamma', 'Alpha', 'Beta']);
    expect(find.byTooltip('Pinned'), findsOneWidget);

    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'alp');
    await _waitForNoteSearch(tester);
    expect(find.text('Alpha'), findsOneWidget);
    expect(find.text('Gamma'), findsNothing);

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    expect(find.text('Gamma'), findsOneWidget);
  });

  testWidgetsWithDatabase('search finds words inside notes, and opens their '
      'page', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Physics');
    final pages = PageRepository(db);
    await pages.insertPage(
      NotebookPage(id: 'p2', notebookId: notebook.id, position: 1),
    );
    await pages.applyChange(
      PageChange(
        addedTexts: [
          PageText(
            id: 't',
            pageId: 'p2',
            content: "Newton's second law: force equals mass times speed-up.",
            fontSize: 12,
            color: 0xFF000000,
            x: 40,
            y: 40,
            width: 200,
            height: 20,
            addedAt: DateTime.utc(2026, 12, 20),
          ),
        ],
      ),
    );
    await _pumpScreen(tester, db);

    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), ' second law ');
    await _waitForNoteSearch(tester);

    expect(find.text('In your notes'), findsOneWidget);
    expect(find.text('Physics · page 2'), findsOneWidget);

    await tester.tap(find.text('Physics · page 2'));
    await tester.pumpAndSettle();
    // Its words are marked there.
    expect(find.text('Editor for ${notebook.id}1second law'), findsOneWidget);

    // Back shows what was found, without the keyboard over it.
    GoRouter.of(tester.element(find.textContaining('Editor for'))).pop();
    await tester.pumpAndSettle();
    expect(find.text('Physics · page 2'), findsOneWidget);
    expect(tester.testTextInput.isVisible, isFalse);
  });

  testWidgetsWithDatabase('search offers to search handwriting too', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Physics');
    await writeByHand(db, notebook.id);
    final reader = FakeHandwritingReader()..ready.clear();
    await _pumpScreen(tester, db, handwriting: reader);

    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    // Under what's found.
    await tester.enterText(find.byType(TextField), 'physics');
    await _waitForNoteSearch(tester);
    expect(find.text("Handwriting isn't searched yet."), findsOneWidget);
    // And when nothing is.
    await tester.enterText(find.byType(TextField), 'force');
    await _waitForNoteSearch(tester);
    expect(find.text('Nothing found'), findsOneWidget);
    expect(find.text("Handwriting isn't searched yet."), findsOneWidget);

    await tester.tap(find.text('Search it'));
    await tester.pumpAndSettle();
    reader.answers.add('Force is mass times speed-up');
    await tester.tap(find.text('Download'));
    await _waitForNoteSearch(tester);
    expect(find.text('Physics · page 1'), findsOneWidget);
    expect(find.text("Handwriting isn't searched yet."), findsNothing);
  });

  testWidgetsWithDatabase('scrolling through what was found puts the keyboard '
      'away', (tester, db) async {
    for (var i = 0; i < 12; i++) {
      await NotebookRepository(db).createNotebook('Physics $i');
    }
    await _pumpScreen(tester, db);
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'physics');
    await _waitForNoteSearch(tester);
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.drag(find.byType(NotebookCard).first, const Offset(0, -200));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);
    expect(find.widgetWithText(TextField, 'physics'), findsOneWidget);
  });

  /// Pumps until [found], with time for the database.
  Future<void> until(WidgetTester tester, bool Function() found) =>
      readFilesUntil(tester, () async {
        await tester.pump(const Duration(milliseconds: 50));
        return found();
      });

  testWidgetsWithDatabase('search finds words on scanned pages as they are '
      'read', (tester, db) async {
    final pdf = FakeScannedPdf(db, [
      ['Osmosis moves water.'],
      ['Diffusion, then osmosis.'],
    ]);
    await pdf.import();
    var page = Completer<void>();
    pdf.scanner.wait = page.future;
    await _pumpScreen(tester, db, scannedPdf: pdf);
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'osmosis');
    await _waitForNoteSearch(tester, settles: false);
    await until(tester, () => pdf.scanner.scanned.length == 1);

    // Nothing was read yet, but it may still find some.
    expect(find.text('Nothing yet.'), findsOneWidget);
    expect(find.text('Reading scanned pages: 1 of 2'), findsOneWidget);

    final first = page;
    page = Completer();
    pdf.scanner.wait = page.future;
    first.complete();
    await until(
      tester,
      () => find.text('Handout · page 1').evaluate().isNotEmpty,
    );
    expect(find.text('Handout · page 2'), findsNothing);
    expect(find.text('Reading scanned pages: 2 of 2'), findsOneWidget);

    page.complete();
    await until(
      tester,
      () => find.text('Handout · page 2').evaluate().isNotEmpty,
    );
    await tester.pumpAndSettle();
    expect(find.textContaining('Reading scanned pages'), findsNothing);
  });

  testWidgetsWithDatabase('what is found later comes below, and says when '
      'there is nothing', (tester, db) async {
    final pdf = FakeScannedPdf(db, [
      ['Osmosis moves water.'],
    ]);
    // The scan's notebook was edited last, so its pages come first.
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final pages = PageRepository(db);
    await pages.applyChange(
      PageChange(
        addedTexts: [
          PageText(
            id: 't',
            pageId: (await pages.getPages(notebook.id)).single.id,
            content: 'My notes on osmosis',
            fontSize: 12,
            color: 0xFF000000,
            x: 40,
            y: 40,
            width: 200,
            height: 20,
            addedAt: DateTime.utc(2026, 12, 20),
          ),
        ],
      ),
    );
    await pdf.import();
    await (db.update(db.notebooks)..where((row) => row.title.equals('Handout')))
        .write(NotebooksCompanion(updatedAt: Value(DateTime.utc(2030))));
    final page = Completer<void>();
    pdf.scanner.wait = page.future;
    await _pumpScreen(tester, db, scannedPdf: pdf);
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'osmosis');
    await _waitForNoteSearch(tester, settles: false);
    await until(
      tester,
      () => find.text('Biology · page 1').evaluate().isNotEmpty,
    );
    final before = tester.getTopLeft(find.text('Biology · page 1'));

    page.complete();
    await until(
      tester,
      () => find.text('Handout · page 1').evaluate().isNotEmpty,
    );
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(find.text('Biology · page 1')), before);
    expect(
      tester.getTopLeft(find.text('Handout · page 1')).dy,
      greaterThan(before.dy),
    );

    // Sorted once the words change.
    await tester.enterText(find.byType(TextField), 'osmos');
    await _waitForNoteSearch(tester);
    await readFiles(tester);
    expect(
      tester.getTopLeft(find.text('Handout · page 1')).dy,
      lessThan(tester.getTopLeft(find.text('Biology · page 1')).dy),
    );

    await tester.enterText(find.byType(TextField), 'osmosisx');
    await _waitForNoteSearch(tester);
    await readFiles(tester);
    expect(find.text('Nothing found'), findsOneWidget);
  });

  testWidgetsWithDatabase('scanned pages are read only while the search '
      'shows', (tester, db) async {
    final pdf = FakeScannedPdf(db, [
      for (var page = 0; page < 4; page++) ['Osmosis $page'],
    ]);
    await pdf.import();
    var page = Completer<void>();
    pdf.scanner.wait = page.future;

    /// Finishes the page being read. Returns whether the next one is.
    Future<bool> readPage() async {
      final count = pdf.scanner.scanned.length;
      final done = page;
      page = Completer();
      pdf.scanner.wait = page.future;
      done.complete();
      await readFiles(tester);
      await readFiles(tester);
      return pdf.scanner.scanned.length > count;
    }

    await _pumpScreen(tester, db, scannedPdf: pdf);
    await tester.tap(find.byTooltip('Search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'osmosis');
    await _waitForNoteSearch(tester, settles: false);
    await until(tester, () => pdf.scanner.scanned.length == 1);
    expect(await readPage(), isTrue);

    // A page opens over it.
    await tester.tap(find.text('Handout · page 1'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.textContaining('Editor for'), findsOneWidget);
    expect(await readPage(), isFalse);

    // Back at the search, it goes on with the third.
    tester.element(find.textContaining('Editor for')).pop();
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await until(tester, () => pdf.scanner.scanned.length == 3);
    expect(find.text('Reading scanned pages: 1 of 2'), findsOneWidget);

    // The search closes.
    await tester.tap(find.byTooltip('Back'));
    await tester.pump();
    expect(await readPage(), isFalse);
    expect(pdf.scanner.scanned, hasLength(3));
  });

  testWidgetsWithDatabase('labels group notebooks across folders, and covers '
      'change color', (tester, db) async {
    final notebooks = NotebookRepository(db);
    final biology = await notebooks.createNotebook('Biology');
    await notebooks.createNotebook('History');
    await _pumpScreen(tester, db, size: const Size(1280, 800));

    Future<void> openCardMenu(String title) async {
      await tester.tap(
        find.descendant(
          of: find.widgetWithText(NotebookCard, title),
          matching: find.byTooltip('More options'),
        ),
      );
      await tester.pumpAndSettle();
    }

    await openCardMenu('Biology');
    await tester.tap(find.text('Labels'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Midterms');
    await tester.tap(find.byTooltip('Add label'));
    await tester.pumpAndSettle();
    expect(
      tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value,
      isTrue,
    );
    // There's one of each name, and none without.
    await tester.tap(find.byTooltip('Add label'));
    await tester.pumpAndSettle();
    expect(find.text('Type a name.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'midterms');
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Add label'));
    await tester.pumpAndSettle();
    expect(find.text('You already have "Midterms".'), findsOneWidget);
    expect(find.byType(CheckboxListTile), findsOneWidget);
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();

    // The label shows on the card and in the bar at the top.
    expect(find.widgetWithText(FilterChip, 'Midterms'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilterChip, 'Midterms'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(NotebookCard, 'Biology'), findsOneWidget);
    expect(find.widgetWithText(NotebookCard, 'History'), findsNothing);
    await tester.tap(find.widgetWithText(FilterChip, 'Midterms'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(NotebookCard, 'History'), findsOneWidget);

    await openCardMenu('Biology');
    await tester.tap(find.text('Change cover'));
    await tester.pumpAndSettle();
    await tester.tap(find.bySemanticsLabel('Cover color').at(2));
    await tester.pumpAndSettle();
    final library = await SettingsRepository(db).library();
    expect(library.coverOf(biology.id).color, Folder.colors[2]);

    // Deleting the label says what it does first.
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(ActionChip, 'Edit'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete Midterms'));
    await tester.pumpAndSettle();
    expect(
      find.text('It comes off 1 notebook. The notebook stays.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Delete Midterms'), findsOneWidget);
    await tester.tap(find.byTooltip('Delete Midterms'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();
    expect((await SettingsRepository(db).library()).labels, isEmpty);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(find.byType(FilterChip), findsNothing);
    expect(find.widgetWithText(NotebookCard, 'Biology'), findsOneWidget);
  });
}
