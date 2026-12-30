import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/image_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/data/repositories/recording_repository.dart';
import 'package:lockin_z/data/repositories/storage_repository.dart';
import 'package:lockin_z/data/repositories/version_repository.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/core/size_text.dart';
import 'package:lockin_z/ui/storage/view_models/storage_view_model.dart';
import 'package:lockin_z/ui/storage/widgets/storage_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/app_files.dart';
import '../../helpers/database.dart';
import '../../helpers/images.dart';
import '../../helpers/pdf.dart';
import '../../helpers/phone_folder.dart';
import '../../helpers/recording.dart';

class _BrokenAppFiles extends FakeAppFiles {
  var isBroken = true;

  @override
  Future<Map<String, int>> sizes() async =>
      isBroken ? throw StateError('No folder') : super.sizes();
}

void main() {
  late FakeAppFiles files;
  late FakePhoneFolder phoneFolder;
  late MemoryImageStore images;

  setUp(() {
    files = FakeAppFiles();
    phoneFolder = FakePhoneFolder();
    images = MemoryImageStore();
  });

  Future<void> pump(WidgetTester tester, AppDatabase db) async {
    final pdfs = MemoryPdfStore();
    final recordings = MemoryRecordingStore();
    final router = GoRouter(
      initialLocation: Routes.storagePath,
      routes: [
        GoRoute(
          path: Routes.notebooks,
          builder: (_, _) => const Text('Notebooks'),
          routes: [
            GoRoute(
              path: Routes.editor,
              builder: (_, state) => Scaffold(
                appBar: AppBar(),
                body: Text('Editor for ${state.pathParameters['id']}'),
              ),
            ),
            GoRoute(
              path: Routes.bin,
              builder: (_, _) =>
                  Scaffold(appBar: AppBar(), body: const Text('Bin')),
            ),
            GoRoute(
              path: '${Routes.settings}/${Routes.storage}',
              builder: (_, _) => ChangeNotifierProvider(
                create: (_) => StorageViewModel(
                  storageRepository: StorageRepository(
                    db,
                    files: files,
                    phoneFolder: phoneFolder,
                  ),
                  versionRepository: VersionRepository(
                    db,
                    pdfs,
                    images,
                    recordings,
                    inBackground: false,
                  ),
                  pdfRepository: PdfRepository(db, pdfs),
                  recordingRepository: RecordingRepository(db, recordings),
                  imageRepository: ImageRepository(db, images),
                ),
                child: const StorageScreen(),
              ),
            ),
          ],
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(MaterialApp.router(routerConfig: router));
    await tester.pumpAndSettle();
  }

  /// Keeps an old version of notebook [id] of [size] bytes.
  Future<void> addVersion(AppDatabase db, String id, int size) async {
    final at = DateTime.utc(2026, 12, 23);
    await db
        .into(db.notebookVersions)
        .insert(
          NotebookVersionsCompanion.insert(
            id: 'version of $id',
            notebookId: id,
            title: 'Biology',
            pageCount: 1,
            notebookUpdatedAt: at,
            data: Uint8List(size),
            files: '["old picture"]',
            createdAt: at,
          ),
        );
  }

  testWidgetsWithDatabase('shows what takes room, and which notebooks', (
    tester,
    db,
  ) async {
    final notebooks = NotebookRepository(db);
    final biology = await notebooks.createNotebook('Biology');
    await notebooks.createNotebook('Physics');
    final at = DateTime.utc(2026, 12, 23);
    await db
        .into(db.recordings)
        .insert(
          RecordingsCompanion.insert(
            id: 'recording',
            notebookId: biology.id,
            startedAt: at,
            createdAt: at,
            updatedAt: at,
          ),
        );
    files.files.addAll({
      'files/recordings/recording.m4a': 30000000,
      'files/covers/cover.png': 5000000,
    });

    await pump(tester, db);

    expect(find.text('35 MB'), findsOneWidget);
    expect(find.text('What LockIn Z keeps on this tablet'), findsOneWidget);
    expect(find.text('Recordings'), findsOneWidget);
    expect(find.text('PDFs'), findsNothing);
    // Nothing that could go, and no copies elsewhere.
    expect(find.text('Free up space'), findsNothing);
    expect(find.textContaining('Documents folder'), findsNothing);
    expect(find.text('Mostly recordings'), findsOneWidget);
    expect(find.text('Mostly writing and typing'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Biology')).dy,
      lessThan(tester.getTopLeft(find.text('Physics')).dy),
    );
  });

  testWidgetsWithDatabase('deletes old versions, and says what that made', (
    tester,
    db,
  ) async {
    final notebooks = NotebookRepository(db);
    final biology = await notebooks.createNotebook('Biology');
    final physics = await notebooks.createNotebook('Physics');
    await addVersion(db, biology.id, 4000000);
    await addVersion(db, physics.id, 1000000);
    final at = DateTime.utc(2026, 12, 23);
    // On no page any more, but the old version shows it.
    await db
        .into(db.imageFiles)
        .insert(
          ImageFilesCompanion.insert(
            id: 'old picture',
            notebookId: biology.id,
            name: 'Cell.png',
            format: ImageFormat.png,
            createdAt: at,
            updatedAt: at,
          ),
        );
    images.files['old picture.png'] = Uint8List(3);
    files.files['lockin_z.sqlite'] = 6000000;
    await pump(tester, db);
    expect(find.textContaining('5.0 MB. How your notebooks'), findsOneWidget);

    // One notebook's.
    await tester.ensureVisible(find.text('Physics'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Physics'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete its old versions'));
    await tester.pumpAndSettle();
    expect(find.textContaining('"Physics" stays as it is now'), findsOneWidget);
    await tester.tap(find.widgetWithText(TextButton, 'Delete').last);
    await tester.pumpAndSettle();
    expect(find.textContaining('4.0 MB. How your notebooks'), findsOneWidget);
    expect(images.files, isNotEmpty);

    // All of them, once sure.
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(await db.select(db.notebookVersions).get(), hasLength(1));
    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Delete').last);
    await tester.pump();
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    expect(await db.select(db.notebookVersions).get(), isEmpty);
    expect(find.text('Free up space'), findsNothing);
    // The picture only the old version had went with it.
    expect(images.files, isEmpty);
  });

  testWidgetsWithDatabase('leads to Recently deleted and to a notebook', (
    tester,
    db,
  ) async {
    final notebooks = NotebookRepository(db);
    final biology = await notebooks.createNotebook('Biology');
    final physics = await notebooks.createNotebook('Physics');
    await notebooks.moveToBin(physics.id);
    final at = DateTime.utc(2026, 12, 23);
    await db
        .into(db.recordings)
        .insert(
          RecordingsCompanion.insert(
            id: 'recording',
            notebookId: physics.id,
            startedAt: at,
            createdAt: at,
            updatedAt: at,
          ),
        );
    files.files['files/recordings/recording.m4a'] = 2000000;
    await pump(tester, db);
    expect(find.text('In Recently deleted'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Open'));
    await tester.pumpAndSettle();
    expect(find.text('Bin'), findsOneWidget);
    // Emptied there: it's measured again on the way back.
    await notebooks.emptyBin(all: true);
    files.files.clear();
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Physics'), findsNothing);
    expect(find.text('Recently deleted'), findsNothing);

    await tester.tap(find.text('Biology'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Editor for ${biology.id}'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.byType(StorageScreen), findsOneWidget);
  });

  testWidgetsWithDatabase('deletes files made to share', (tester, db) async {
    files.shared = 38000000;
    phoneFolder.bytes = 85000000;
    await pump(tester, db);
    expect(find.textContaining('They take another 85 MB'), findsOneWidget);

    await tester.tap(find.widgetWithText(TextButton, 'Delete'));
    await tester.pumpAndSettle();

    expect(files.shared, 0);
    expect(find.text('Files made to share'), findsNothing);
    expect(find.text('Deleted. That freed up 38 MB.'), findsOneWidget);
  });

  testWidgetsWithDatabase('says when it could not measure', (tester, db) async {
    files = _BrokenAppFiles();
    await pump(tester, db);
    expect(tester.takeException(), isStateError);

    expect(find.text("Couldn't measure what's kept."), findsOneWidget);
  });

  test('sizes read easily', () {
    expect(sizeText(0), '0 KB');
    expect(sizeText(1), '1 KB');
    expect(sizeText(340400), '340 KB');
    expect(sizeText(999600), '1.0 MB');
    expect(sizeText(4500000), '4.5 MB');
    expect(sizeText(9960000), '10 MB');
    expect(sizeText(312400000), '312 MB');
    expect(sizeText(999600000), '1.0 GB');
    expect(sizeText(2340000000), '2.3 GB');
  });
}
