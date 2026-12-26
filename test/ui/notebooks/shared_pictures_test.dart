import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/recording_repository.dart';
import 'package:lockin_z/domain/models/notebook.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/opened_file.dart';
import 'package:lockin_z/domain/models/scan.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/editor/widgets/editor_screen.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:lockin_z/ui/scan/widgets/scan_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/app.dart';
import '../../helpers/database.dart';
import '../../helpers/files.dart';
import '../../helpers/hostile_notebook.dart';
import '../../helpers/images.dart';
import '../../helpers/opened_files.dart';
import '../../helpers/photos.dart';
import '../../helpers/recording.dart';

/// Pictures shared from Messenger and other apps, in the whole app.
void main() {
  late Directory temp;
  late FakeOpenedFiles opened;
  late FakePhotoPicker picker;
  late MemoryScanStore store;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('shared_pictures_test');
    opened = FakeOpenedFiles();
    picker = FakePhotoPicker();
    store = MemoryScanStore();
  });
  tearDown(() => temp.delete(recursive: true));

  /// Another app shares pictures called [names].
  SentFiles pictures(List<String> names) => SentFiles([
    for (final name in names)
      OpenedFile(
        path: (File(
          '${temp.path}/$name',
        )..writeAsBytesSync(fakeImage(400, 300))).path,
        name: name,
        kind: FileKind.picture,
      ),
  ]);

  Future<void> start(
    WidgetTester tester,
    AppDatabase db, {
    RecordingRepository? recordings,
  }) async {
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(
      tester,
      db,
      openedFiles: opened,
      photoPicker: picker,
      scanStore: store,
      recordings: recordings,
    );
  }

  Future<void> share(WidgetTester tester, List<String> names) async {
    opened.open(pictures(names));
    await tester.pumpAndSettle();
  }

  Scan kept() => Scan.fromJson(jsonDecode(store.list!));

  Future<Notebook> biology(AppDatabase db, {int pages = 1}) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    for (var i = 1; i < pages; i++) {
      await PageRepository(db).insertPage(
        NotebookPage(id: hostileId(i), notebookId: notebook.id, position: i),
      );
    }
    return notebook;
  }

  testWidgetsWithDatabase('become a new notebook', (tester, db) async {
    opened.waiting.add(pictures(['one.jpg', 'two.jpg']));
    await start(tester, db);

    expect(find.text('Add 2 pictures'), findsOneWidget);
    // There's no notebook to add them to.
    expect(find.text('Put them on this page'), findsNothing);
    expect(find.text('Add them to a notebook'), findsNothing);
    await tester.tap(find.text('Make a new notebook'));
    await tester.pumpAndSettle();

    expect(find.byType(ScanScreen), findsOneWidget);
    expect(find.text('2 pages'), findsOneWidget);
    expect(kept().notebookId, isNull);
    // The app's copies are where they should be.
    expect(picker.kept.keys, ['${temp.path}/one.jpg', '${temp.path}/two.jpg']);
    expect(opened.timesDone, 1);

    await tester.tap(find.text('Make a notebook'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Handout');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();
    expect(find.text('Added 2 pages.'), findsOneWidget);
    final notebook = (await db.select(db.notebooks).get()).single;
    expect(notebook.title, 'Handout');
    expect(await PageRepository(db).getPages(notebook.id), hasLength(2));

    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Handout'), findsOneWidget);
  });

  testWidgetsWithDatabase('become pages at the end of a notebook', (
    tester,
    db,
  ) async {
    final notebook = await biology(db, pages: 3);
    await NotebookRepository(db).createNotebook('Chemistry');
    final before = await PageRepository(db).getPages(notebook.id);
    await start(tester, db);
    await share(tester, ['one.jpg']);

    expect(find.text('Add the picture'), findsOneWidget);
    await tester.tap(find.text('Add it to a notebook'));
    await tester.pumpAndSettle();
    expect(find.text('Add it to'), findsOneWidget);
    await tester.tap(find.widgetWithText(ListTile, 'Biology'));
    await tester.pumpAndSettle();
    expect(find.text('1 page'), findsOneWidget);
    final added = kept().pages.single.id;

    await tester.tap(find.text('Add 1 page'));
    await tester.pumpAndSettle();
    expect(find.byType(ScanScreen), findsNothing);
    expect(find.byType(PageCanvas), findsWidgets);
    expect(find.text('Added 1 page.'), findsOneWidget);
    final after = await PageRepository(db).getPages(notebook.id);
    expect(
      [for (final page in after) page.id],
      [for (final page in before) page.id, added],
    );
    expect(await db.select(db.notebooks).get(), hasLength(2));

    // What was said is over once more comes.
    await share(tester, ['two.jpg']);
    expect(find.text('Add the picture'), findsOneWidget);
    expect(find.text('Added 1 page.'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
  });

  testWidgetsWithDatabase('go on the page in view', (tester, db) async {
    final notebook = await biology(db);
    await start(tester, db);
    await tester.tap(find.text('Biology'));
    await tester.pumpAndSettle();

    await share(tester, ['board.jpg']);
    expect(find.text("In Biology, the notebook that's open"), findsOneWidget);
    await tester.tap(find.text('Put it on this page'));
    await readFiles(tester);
    await tester.pumpAndSettle();

    final page = (await PageRepository(db).getPages(notebook.id)).single;
    final image = (await PageRepository(db).getImages(page.id)).single;
    expect(image.x + image.width / 2, closeTo(page.width / 2, 1));
    // Selected, to move and resize it.
    expect(find.byTooltip('Delete'), findsOneWidget);
    expect(opened.timesDone, 1);

    // Not any more once it's closed.
    await tester.pageBack();
    await tester.pumpAndSettle();
    await share(tester, ['board.jpg']);
    expect(find.text('Add the picture'), findsOneWidget);
    expect(find.text('Put it on this page'), findsNothing);
  });

  testWidgetsWithDatabase('go to the one of two open notebooks that was '
      'touched last', (tester, db) async {
    final first = await biology(db);
    final second = await NotebookRepository(db).createNotebook('Chemistry');
    await start(tester, db);
    GoRouter.of(tester.element(find.text('Biology')))
        .go(Routes.notebook(first.id, beside: second.id));
    await tester.pumpAndSettle();

    // The second at first.
    await share(tester, ['board.jpg']);
    expect(find.text("In Chemistry, the notebook that's open"), findsOneWidget);
    await tester.tapAt(const Offset(200, 20));
    await tester.pumpAndSettle();

    await tester.tapAt(tester.getCenter(find.byType(PageCanvas).first));
    await tester.pumpAndSettle();
    await share(tester, ['board.jpg']);
    expect(find.text("In Biology, the notebook that's open"), findsOneWidget);
    await tester.tap(find.text('Put it on this page'));
    await readFiles(tester);
    await tester.pumpAndSettle();
    final page = (await PageRepository(db).getPages(first.id)).single;
    expect(await PageRepository(db).getImages(page.id), hasLength(1));
    // Both are still open.
    expect(find.byType(EditorScreen), findsNWidgets(2));
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgetsWithDatabase('all come, however many are sent in a row', (
    tester,
    db,
  ) async {
    final sent = pictures(['one.jpg']);
    opened.waiting.addAll([
      SentFiles(sent.files, leftOut: 3),
      const SentFiles([], failed: 1),
      sent,
    ]);
    await start(tester, db);
    expect(find.text('Add the picture'), findsOneWidget);
    // It would be hidden below.
    expect(
      find.text("That's too many at once: the last 3 were left out."),
      findsOneWidget,
    );
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text("Couldn't open the file."), findsOneWidget);
    expect(find.text('Add the picture'), findsOneWidget);
    expect(find.textContaining('too many'), findsNothing);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Add the picture'), findsNothing);
    expect(opened.waiting, isEmpty);
    expect(opened.timesDone, 3);
  });

  testWidgetsWithDatabase('join the pages being gone through', (
    tester,
    db,
  ) async {
    opened.waiting.add(pictures(['one.jpg']));
    await start(tester, db);
    await tester.tap(find.text('Make a new notebook'));
    await tester.pumpAndSettle();
    expect(find.text('1 page'), findsOneWidget);

    await share(tester, ['two.jpg', 'three.jpg']);
    expect(find.text('3 pages'), findsOneWidget);
    expect(kept().pages, hasLength(3));
    // All of them are made pages of.
    expect(kept().pages.every((page) => page.pictureId != null), isTrue);

    // No more than fit.
    await share(tester, [for (var i = 0; i < 48; i++) 'more $i.jpg']);
    expect(find.text('50 pages'), findsOneWidget);
    expect(
      find.text(
        "That's 50 pages, the most in one go. The others were left out.",
      ),
      findsOneWidget,
    );
    expect(picker.forgotten, ['${temp.path}/more 47.jpg']);
  });

  testWidgetsWithDatabase("aren't thrown away with an empty scan", (
    tester,
    db,
  ) async {
    await start(tester, db);
    await tester.tap(find.byTooltip('Create'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Scan pages'));
    await tester.tap(find.text('Scan pages'));
    await tester.pumpAndSettle();
    expect(find.text('Turn paper into pages'), findsOneWidget);

    await share(tester, ['one.jpg']);
    expect(find.text('1 page'), findsOneWidget);
    expect(kept().pages, hasLength(1));
  });

  testWidgetsWithDatabase('end a recording only when the user says so', (
    tester,
    db,
  ) async {
    final notebook = await biology(db);
    final recordings = FakeRecordingParts().repository(db);
    await start(tester, db, recordings: recordings);
    await tester.tap(find.text('Biology'));
    await tester.pumpAndSettle();
    final recording = await recordings.startRecording(notebook.id);

    await share(tester, ['one.jpg']);
    await tester.tap(find.text('Make a new notebook'));
    await tester.pumpAndSettle();
    expect(find.text('End your recording?'), findsOneWidget);
    await tester.tap(find.text('Keep recording'));
    await tester.pumpAndSettle();
    expect(find.byType(PageCanvas), findsWidgets);
    expect(find.byType(ScanScreen), findsNothing);
    expect(store.list, isNull);

    await share(tester, ['one.jpg']);
    await tester.tap(find.text('Make a new notebook'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('End it'));
    await tester.pumpAndSettle();
    expect(find.byType(ScanScreen), findsOneWidget);
    expect(find.text('1 page'), findsOneWidget);
    unawaited(recording.stop());
    await tester.pumpAndSettle();
  });

  testWidgetsWithDatabase('go nowhere when the user closes the sheet', (
    tester,
    db,
  ) async {
    await biology(db);
    await start(tester, db);
    await share(tester, ['one.jpg']);

    await tester.tapAt(const Offset(200, 100));
    await tester.pumpAndSettle();
    expect(find.text('Add the picture'), findsNothing);
    expect(store.list, isNull);
    expect(opened.timesDone, 1);

    // The next ones ask again.
    await share(tester, ['two.jpg']);
    expect(find.text('Add the picture'), findsOneWidget);
  });
}
