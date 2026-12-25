import 'dart:convert';
import 'dart:math' show Point;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/page_look.dart';
import 'package:lockin_z/domain/models/photo_corners.dart';
import 'package:lockin_z/domain/models/scan.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:lockin_z/ui/scan/widgets/scan_screen.dart';
import 'package:lockin_z/ui/straighten/widgets/straighten_screen.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/app.dart';
import '../../helpers/database.dart';
import '../../helpers/photos.dart';

const _page = PhotoCorners(
  topLeft: Point(0.1, 0.2),
  topRight: Point(0.9, 0.1),
  bottomRight: Point(0.8, 0.9),
  bottomLeft: Point(0.2, 0.8),
);

void main() {
  late FakePhotoPicker picker;
  late FakePhotoStraightener straightener;
  late MemoryScanStore store;

  setUp(() {
    picker = FakePhotoPicker();
    straightener = FakePhotoStraightener(page: _page);
    store = MemoryScanStore();
  });

  /// Opens the app, and the scan screen from its + button.
  Future<void> open(
    WidgetTester tester,
    AppDatabase db, {
    Size size = const Size(412, 915),
  }) async {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(
      tester,
      db,
      photoPicker: picker,
      photoStraightener: straightener,
      scanStore: store,
    );
    await tester.tap(find.byTooltip('Create'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Scan pages'));
    await tester.tap(find.text('Scan pages'));
    await tester.pumpAndSettle();
  }

  /// The pages as they're kept, by ID.
  List<String> kept() => [
    for (final page in Scan.fromJson(jsonDecode(store.list!)).pages) page.id,
  ];

  testWidgetsWithDatabase('makes a notebook of photos taken in one go', (
    tester,
    db,
  ) async {
    await open(tester, db);
    expect(find.text('Turn paper into pages'), findsOneWidget);
    picker.photos = ['one.jpg', 'two.jpg', 'three.jpg'];

    await tester.tap(find.text('Take photos'));
    await tester.pumpAndSettle();
    expect(find.text('3 pages'), findsOneWidget);
    final ids = kept();

    await tester.tap(find.text('Make a notebook'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Handout');
    await tester.tap(find.text('Create'));
    await tester.pumpAndSettle();

    expect(find.byType(ScanScreen), findsNothing);
    expect(find.byType(PageCanvas), findsWidgets);
    expect(find.text('Added 3 pages.'), findsOneWidget);
    final notebook = (await db.select(db.notebooks).get()).single;
    expect(notebook.title, 'Handout');
    final pages = PageRepository(db);
    final made = await pages.getPages(notebook.id);
    // In place of the empty page a new notebook has.
    expect([for (final page in made) page.id], ids);
    for (final page in made) {
      final image = (await pages.getImages(page.id)).single;
      // The picture is 600 by 800, and fills its page.
      expect((image.x, image.y), (0, 0));
      expect((image.width, image.height), (page.width, page.height));
      expect(page.height / page.width, closeTo(800 / 600, 1e-6));
    }
    expect(store.list, isNull);
    expect(store.pictures, isEmpty);

    // Back leads home.
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('Handout'), findsOneWidget);
  });

  testWidgetsWithDatabase('changes a page, moves it and takes it out', (
    tester,
    db,
  ) async {
    await open(tester, db);
    picker.chosen = ['IMG_1.jpg', 'IMG_2.jpg', 'IMG_3.jpg'];
    await tester.tap(find.text('Choose pictures'));
    await tester.pumpAndSettle();
    final [first, second, third] = kept();

    // All of them get a look.
    await tester.ensureVisible(find.text('Black and white'));
    await tester.tap(find.text('Black and white'));
    await tester.pumpAndSettle();
    expect(straightener.looks.skip(3), [
      for (var i = 0; i < 3; i++) PageLook.blackAndWhite,
    ]);
    expect(
      (await SettingsRepository(db).pageLooks()).scan,
      PageLook.blackAndWhite,
    );

    // One gets another, and is turned.
    await tester.tap(find.bySemanticsLabel('Page 2'));
    await tester.pumpAndSettle();
    expect(find.byType(StraightenScreen), findsOneWidget);
    expect(find.text('Page 2'), findsOneWidget);
    await tester.tap(find.text('Photo'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Turn right'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    final changed = Scan.fromJson(jsonDecode(store.list!)).pages[1];
    expect(changed.look, PageLook.photo);
    expect(changed.turns, 1);
    expect(changed.pictureId, isNotNull);
    expect(straightener.looks.last, PageLook.photo);

    // The first goes after the third.
    final finger = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('Page 1')),
    );
    await tester.pump(const Duration(seconds: 1));
    await finger.moveTo(tester.getCenter(find.bySemanticsLabel('Page 3')));
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();
    expect(kept(), [second, third, first]);

    await tester.tap(find.byTooltip('Remove page 2'));
    await tester.pumpAndSettle();
    expect(kept(), [second, first]);
    expect(find.text('Page 2 removed.'), findsOneWidget);
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(kept(), [second, third, first]);

    // The message doesn't cover the buttons of the page opened next.
    await tester.tap(find.byTooltip('Remove page 3'));
    await tester.pumpAndSettle();
    expect(find.text('Page 3 removed.'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Page 1'));
    await tester.pumpAndSettle();
    expect(find.text('Page 3 removed.'), findsNothing);
    await tester.tap(find.text('Whole photo'));
    await tester.pumpAndSettle();
  });

  testWidgetsWithDatabase('adds pages after the one being viewed', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final pages = PageRepository(db);
    await pumpApp(
      tester,
      db,
      photoPicker: picker,
      photoStraightener: straightener,
      scanStore: store,
    );
    await tester.tap(find.text('Biology'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Scan pages'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Scan pages'));
    await tester.pumpAndSettle();
    picker.photos = ['one.jpg'];
    await tester.tap(find.text('Take photos'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Add 1 page'));
    await tester.pumpAndSettle();

    expect(find.byType(ScanScreen), findsNothing);
    expect(find.text('Added 1 page.'), findsOneWidget);
    expect(await pages.getPages(notebook.id), hasLength(2));
    expect(store.list, isNull);
  });

  testWidgetsWithDatabase('asks before throwing pages away', (
    tester,
    db,
  ) async {
    await open(tester, db);
    // Nothing to lose yet.
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.byType(ScanScreen), findsNothing);

    await open(tester, db);
    picker.photos = ['one.jpg'];
    await tester.tap(find.text('Take photos'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Throw the page away?'), findsOneWidget);
    await tester.tap(find.text('Keep it'));
    await tester.pumpAndSettle();
    expect(find.byType(ScanScreen), findsOneWidget);
    expect(kept(), hasLength(1));

    // Back asks too.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Throw away'));
    await tester.pumpAndSettle();
    expect(find.byType(ScanScreen), findsNothing);
    expect(store.list, isNull);
    expect(await db.select(db.notebooks).get(), isEmpty);
  });

  testWidgetsWithDatabase("says what didn't work", (tester, db) async {
    await open(tester, db);
    picker.error = Exception('no camera');
    await tester.tap(find.text('Take photos'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isException);
    expect(find.text("Couldn't take the photos."), findsOneWidget);
    await tester.tap(find.text('Choose pictures'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isException);
    expect(find.text("Couldn't get the pictures."), findsOneWidget);

    picker
      ..error = null
      ..chosen = ['broken.jpg'];
    straightener.error = Exception('broken');
    await tester.tap(find.text('Choose pictures'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isException);
    expect(find.text("This photo can't be read."), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Make a notebook'),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgetsWithDatabase('scrolls while a page is dragged to the edge', (
    tester,
    db,
  ) async {
    await open(tester, db, size: const Size(360, 640));
    picker.chosen = [for (var i = 10; i < 30; i++) 'IMG_$i.jpg'];
    await tester.tap(find.text('Choose pictures'));
    await tester.pumpAndSettle();
    final first = kept().first;
    final list = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(GridView),
        matching: find.byType(Scrollable),
      ),
    );
    expect(find.bySemanticsLabel('Page 20'), findsNothing);

    final finger = await tester.startGesture(
      tester.getCenter(find.bySemanticsLabel('Page 1')),
    );
    await tester.pump(const Duration(seconds: 1));
    final bottom = tester.getBottomLeft(find.byType(GridView));
    await finger.moveTo(bottom + const Offset(90, -4));
    for (var i = 0; i < 60; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(list.position.pixels, list.position.maxScrollExtent);
    await finger.moveTo(tester.getCenter(find.bySemanticsLabel('Page 20')));
    await tester.pump();
    await finger.up();
    await tester.pumpAndSettle();

    expect(kept().last, first);
  });
}
