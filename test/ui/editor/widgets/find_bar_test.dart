import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/ui/editor/ink/found_words_painter.dart';
import 'package:lockin_z/ui/editor/view_models/editor_view_model.dart';
import 'package:lockin_z/ui/editor/view_models/find_view_model.dart';
import 'package:lockin_z/ui/editor/widgets/find_bar.dart';
import 'package:lockin_z/ui/editor/widgets/found_words.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../helpers/database.dart';
import '../../../helpers/editor.dart';
import '../../../helpers/files.dart';
import '../../../helpers/handwriting.dart';
import '../../../helpers/study.dart';

/// As when ML Kit doesn't answer.
class _BrokenHandwritingReader extends FakeHandwritingReader {
  @override
  Future<bool> isReady(String language) async => throw StateError('No answer');
}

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

    await pickInMenu(tester, 'Find in notebook');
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

  group('marks what it finds', () {
    EditorViewModel editor(WidgetTester tester) => Provider.of<EditorViewModel>(
      tester.element(find.byType(FindBar)),
      listen: false,
    );

    /// The marks on the page at [index]: how many, and which is shown.
    (int, int?) marksOn(WidgetTester tester, int index) {
      final page = editor(tester).pages[index];
      final marks = find.descendant(
        of: find.byWidgetPredicate(
          (widget) => widget is FoundWords && widget.page == page,
        ),
        matching: find.byType(CustomPaint),
      );
      final painter =
          tester.widget<CustomPaint>(marks).painter! as FoundWordsPainter;
      final (:places, :shown) = painter.found.value;
      return (places.length, shown == null ? null : places.indexOf(shown));
    }

    /// Where the word shown is on the screen.
    Rect shownOnScreen(WidgetTester tester) {
      for (final element
          in find
              .descendant(
                of: find.byType(FoundWords),
                matching: find.byType(CustomPaint),
              )
              .evaluate()) {
        final painter =
            (element.widget as CustomPaint).painter! as FoundWordsPainter;
        final place = painter.found.value.shown;
        if (place == null) continue;
        final box = element.renderObject! as RenderBox;
        final scale = box.size.width / painter.pageWidth;
        final bounds = place.bounds;
        return Rect.fromPoints(
          box.localToGlobal(bounds.topLeft * scale),
          box.localToGlobal(bounds.bottomRight * scale),
        );
      }
      throw StateError('None is shown');
    }

    /// Finds [words] with the bar, which has [count] matches.
    Future<void> look(WidgetTester tester, String words, String count) async {
      await tester.enterText(find.byType(TextField), words);
      await tester.pump(FindViewModel.delay);
      await readFilesUntil(tester, () async {
        await tester.pump(const Duration(milliseconds: 50));
        return find.text(count).evaluate().isNotEmpty;
      });
      await tester.pumpAndSettle();
      expect(find.text(count), findsOneWidget);
    }

    Future<void> openFind(WidgetTester tester) async {
      await pickInMenu(tester, 'Find in notebook');
    }

    PageText typed(String pageId, String content, {double y = 40}) => PageText(
      id: 'text $pageId $y',
      pageId: pageId,
      content: content,
      fontSize: 12,
      color: 0xFF000000,
      x: 40,
      y: y,
      width: 400,
      height: 20,
      addedAt: DateTime.utc(2026, 12, 20),
    );

    testWidgetsWithDatabase('and goes from one to the next, on the same page '
        'too', (tester, db) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      final pages = PageRepository(db);
      final first = (await pages.getPages(notebook.id)).single;
      await pages.insertPage(
        NotebookPage(id: 'b', notebookId: notebook.id, position: 1),
      );
      await pages.applyChange(
        PageChange(
          addedTexts: [
            typed(first.id, 'Cells, and more cells.'),
            typed(first.id, 'Cells down here.', y: 800),
            typed('b', 'Animal cells.', y: 400),
          ],
        ),
      );
      // On a phone.
      await pumpEditor(tester, db, notebook.id, size: const Size(393, 852));
      await openFind(tester);
      await look(tester, 'cells', '1 of 4');
      expect(marksOn(tester, 0), (3, 0));
      final bar = tester.getRect(find.byType(FindBar));
      expect(shownOnScreen(tester).top, greaterThan(bar.bottom));

      Future<void> next(String count, int page, int shown) async {
        await tester.tap(find.byTooltip('Next match'));
        await tester.pumpAndSettle();
        expect(find.text(count), findsOneWidget);
        expect(marksOn(tester, page).$2, shown);
        // It's in view, clear of the bar.
        final place = shownOnScreen(tester);
        expect(place.top, greaterThan(bar.bottom));
        expect(place.bottom, lessThan(852 * 0.85));
        expect(place.left, greaterThan(0));
        expect(place.right, lessThan(393));
      }

      await next('2 of 4', 0, 1);
      await next('3 of 4', 0, 2);
      await next('4 of 4', 1, 0);
      expect(find.text('2 / 2'), findsOneWidget);
      await next('1 of 4', 0, 0);
      await tester.tap(find.byTooltip('Previous match'));
      await tester.pumpAndSettle();
      expect(find.text('4 of 4'), findsOneWidget);

      // Other words have other marks, and none once there are no words.
      await look(tester, 'animal', '1 of 1');
      expect(marksOn(tester, 1), (1, 0));
      await tester.enterText(find.byType(TextField), '');
      await tester.pumpAndSettle();
      expect(marksOn(tester, 1), (0, null));

      await tester.tap(find.byTooltip('Close find'));
      await tester.pumpAndSettle();
      expect(find.byType(FoundWords), findsNothing);
      // What it read is let go of.
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgetsWithDatabase('without the keyboard, once the user turns to '
        'the pages', (tester, db) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      final pages = PageRepository(db);
      final page = (await pages.getPages(notebook.id)).single;
      await pages.applyChange(
        PageChange(addedTexts: [typed(page.id, 'Cells, and more cells.')]),
      );
      await pumpEditor(tester, db, notebook.id, size: const Size(393, 852));
      await openFind(tester);
      await look(tester, 'cells', '1 of 2');
      expect(tester.testTextInput.isVisible, isTrue);

      await tester.tap(find.byTooltip('Next match'));
      await tester.pumpAndSettle();
      expect(find.text('2 of 2'), findsOneWidget);
      expect(tester.testTextInput.isVisible, isFalse);

      // The phone's Back puts it away too, but the app isn't told.
      await tester.tap(find.byType(TextField));
      await tester.pumpAndSettle();
      expect(tester.testTextInput.isVisible, isTrue);
      tester.testTextInput.hide();
      await tester.tap(find.byTooltip('Pen'));
      await tester.pumpAndSettle();
      expect(find.text('Ballpoint'), findsOneWidget);
      // The page, below the pen's options.
      await tester.tapAt(const Offset(200, 820));
      await tester.pumpAndSettle();
      expect(find.text('Ballpoint'), findsNothing);
      expect(tester.testTextInput.isVisible, isFalse);

      await tester.tap(find.byTooltip('Close find'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgetsWithDatabase('at once when the notebook opens from a search '
        'for them', (tester, db) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      final pages = PageRepository(db);
      final first = (await pages.getPages(notebook.id)).single;
      for (var position = 1; position < 4; position++) {
        await pages.insertPage(
          NotebookPage(
            id: 'page $position',
            notebookId: notebook.id,
            position: position,
          ),
        );
      }
      await pages.applyChange(
        PageChange(
          addedTexts: [
            typed(first.id, 'Cells.'),
            typed('page 2', 'Two cells.', y: 780),
            typed('page 3', 'Three cells.'),
          ],
        ),
      );
      await pumpEditor(
        tester,
        db,
        notebook.id,
        size: const Size(393, 852),
        initialPage: 2,
        find: 'CELLS',
      );
      await readFilesUntil(tester, () async {
        await tester.pump(const Duration(milliseconds: 50));
        return find.text('2 of 3').evaluate().isNotEmpty;
      });
      await tester.pumpAndSettle();

      expect(find.widgetWithText(TextField, 'CELLS'), findsOneWidget);
      expect(find.text('2 of 3'), findsOneWidget);
      expect(find.text('3 / 4'), findsOneWidget);
      expect(marksOn(tester, 2), (1, 0));
      final bar = tester.getRect(find.byType(FindBar));
      expect(shownOnScreen(tester).top, greaterThan(bar.bottom));
      expect(shownOnScreen(tester).bottom, lessThan(852 * 0.85));
      // The keyboard would only cover them.
      expect(tester.testTextInput.isVisible, isFalse);

      await tester.tap(find.byTooltip('Next match'));
      await tester.pumpAndSettle();
      expect(find.text('4 / 4'), findsOneWidget);
      await tester.tap(find.byTooltip('Close find'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgetsWithDatabase('and follows what the user changes meanwhile', (
      tester,
      db,
    ) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      final pages = PageRepository(db);
      final page = (await pages.getPages(notebook.id)).single;
      await pages.applyChange(
        PageChange(
          addedTexts: [
            typed(page.id, 'Cells.', y: 100),
            typed(page.id, 'More cells.', y: 200),
          ],
        ),
      );
      await pumpEditor(tester, db, notebook.id, size: const Size(1280, 800));
      await openFind(tester);
      await look(tester, 'cells', '1 of 2');
      await tester.tap(find.byTooltip('Next match'));
      await tester.pumpAndSettle();
      expect(marksOn(tester, 0), (2, 1));
      final before = shownOnScreen(tester);

      final viewModel = editor(tester);
      Future<void> until(bool Function() done) async {
        await tester.pump(FindViewModel.changeDelay);
        await readFilesUntil(tester, () async {
          await tester.pump(const Duration(milliseconds: 50));
          return done();
        });
        await tester.pumpAndSettle();
        expect(done(), isTrue);
      }

      // More is typed under them: the one shown stays.
      viewModel.addTypedText(
        viewModel.pages.single,
        const Offset(40, 400),
        'cells, cells',
      );
      await until(() => find.text('2 of 4').evaluate().isNotEmpty);
      expect(marksOn(tester, 0), (4, 1));
      expect(shownOnScreen(tester), before);

      viewModel.undo();
      await until(() => find.text('2 of 2').evaluate().isNotEmpty);
      expect(marksOn(tester, 0), (2, 1));

      // A page put before it takes nothing from it.
      viewModel.movePage(viewModel.addPage(), 0);
      await tester.pumpAndSettle();
      final written = viewModel.pages.last;
      expect(written.pageId, page.id);
      await until(
        () => find
            .textContaining('Page 2: ', findRichText: true)
            .evaluate()
            .isNotEmpty,
      );
      await tester.tap(find.byTooltip('Next match'));
      await tester.pumpAndSettle();
      expect(find.text('2 / 2'), findsOneWidget);
      expect(marksOn(tester, 1).$1, 2);
      expect(shownOnScreen(tester).height, closeTo(before.height, 0.01));

      viewModel.deletePage(written);
      await until(() => find.text('Not found').evaluate().isNotEmpty);
      await tester.tap(find.byTooltip('Close find'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
    });
  });

  testWidgetsWithDatabase('offers to search handwriting, once its language '
      'is there', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await writeByHand(db, notebook.id);
    final reader = FakeHandwritingReader()..ready.clear();
    await pumpEditor(
      tester,
      db,
      notebook.id,
      size: const Size(360, 780),
      handwriting: reader,
    );
    Future<void> until(Finder what) async {
      await readFilesUntil(tester, () async {
        await tester.pump(const Duration(milliseconds: 50));
        return what.evaluate().isNotEmpty;
      });
      await tester.pumpAndSettle();
      expect(what, findsOneWidget);
    }

    await pickInMenu(tester, 'Find in notebook');
    await tester.enterText(find.byType(TextField), 'cells');
    await tester.pump();
    // It hasn't looked yet, so it doesn't say there's nothing.
    expect(find.text('Looking…'), findsOneWidget);
    expect(find.text('Not found'), findsNothing);
    await tester.pump(FindViewModel.delay);
    await until(find.text('Not found'));
    expect(find.text("Handwriting isn't searched yet."), findsOneWidget);

    await tester.tap(find.text('Search it'));
    await tester.pumpAndSettle();
    reader.answers.add('Plant cells');
    await tester.tap(find.text('Download'));
    await tester.pumpAndSettle();
    await until(find.text('1 of 1'));
    expect(find.text('Search it'), findsNothing);
  });

  testWidgetsWithDatabase("finds what was read before when the pages can't be "
      'read now', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final page = (await PageRepository(db).getPages(notebook.id)).single;
    await db
        .into(db.pageWords)
        .insert(
          PageWordsRow(
            pageId: page.id,
            notebookId: notebook.id,
            words: 'Plant cells',
            pageUpdatedAt: DateTime.utc(2020),
            handwritingRead: true,
          ),
        );
    await pumpEditor(
      tester,
      db,
      notebook.id,
      size: const Size(1280, 800),
      handwriting: _BrokenHandwritingReader(),
    );
    await pickInMenu(tester, 'Find in notebook');
    await tester.enterText(find.byType(TextField), 'cells');
    await tester.pump(FindViewModel.delay);
    await readFiles(tester);
    await tester.pumpAndSettle();

    expect(tester.takeException(), isA<StateError>());
    expect(find.text('1 of 1'), findsOneWidget);
  });

  group('scanned pages', () {
    late FakeScannedPdf pdf;
    late Completer<void> page;

    /// Opens a notebook of three scanned pages, with osmosis on the last two,
    /// and looks for that.
    Future<void> look(WidgetTester tester, AppDatabase db) async {
      pdf = FakeScannedPdf(db, [
        ['Mitosis'],
        ['Osmosis moves water.'],
        ['More osmosis'],
      ]);
      page = Completer();
      pdf.scanner.wait = page.future;
      final notebook = await pdf.import();
      await pumpEditor(
        tester,
        db,
        notebook.id,
        size: const Size(1280, 800),
        scannedPdf: pdf,
      );
      await pickInMenu(tester, 'Find in notebook');
      await tester.enterText(find.byType(TextField), 'osmosis');
      await tester.pump(FindViewModel.delay);
      await readFilesUntil(tester, () async {
        await tester.pump(const Duration(milliseconds: 50));
        return pdf.scanner.scanned.length == 1;
      });
      await readFiles(tester);
      await readFiles(tester);
    }

    /// Finishes the page being read.
    Future<void> readPage(WidgetTester tester) async {
      final done = page;
      page = Completer();
      pdf.scanner.wait = page.future;
      done.complete();
      await readFiles(tester);
      await readFiles(tester);
    }

    testWidgetsWithDatabase('are found as they are read, and the first one '
        'shows', (tester, db) async {
      await look(tester, db);
      expect(find.text('Looking…'), findsOneWidget);
      expect(find.text('Reading scanned pages: 1 of 3'), findsOneWidget);

      await readPage(tester);
      expect(find.text('Looking…'), findsOneWidget);
      expect(find.text('Reading scanned pages: 2 of 3'), findsOneWidget);
      expect(find.text('1 / 3'), findsOneWidget);

      await readPage(tester);
      expect(find.text('1 of 1'), findsOneWidget);
      expect(find.text('2 / 3'), findsOneWidget);

      // The one shown stays when there's another.
      await readPage(tester);
      await tester.pumpAndSettle();
      expect(find.text('1 of 2'), findsOneWidget);
      expect(find.text('2 / 3'), findsOneWidget);
      expect(find.textContaining('Reading scanned pages'), findsNothing);
      await tester.tap(find.byTooltip('Next match'));
      await tester.pumpAndSettle();
      expect(find.text('3 / 3'), findsOneWidget);
    });

    testWidgetsWithDatabase('found while the user is busy on the pages wait '
        'for a tap', (tester, db) async {
      await look(tester, db);
      await tester.tapAt(const Offset(640, 600));
      await tester.pump();

      await readPage(tester);
      await readPage(tester);
      expect(find.text('1 of 1'), findsOneWidget);
      expect(find.text('1 / 3'), findsOneWidget);

      await tester.tap(find.byTooltip('Next match'));
      await readPage(tester);
      await tester.pumpAndSettle();
      expect(find.text('1 of 2'), findsOneWidget);
      expect(find.text('2 / 3'), findsOneWidget);
    });

    testWidgetsWithDatabase('come after all other words', (tester, db) async {
      pdf = FakeScannedPdf(db, [
        ['Osmosis in a scan'],
        const [],
      ]);
      pdf.reader.texts = ['', 'Osmosis in print. ${'More words. ' * 30}'];
      page = Completer();
      pdf.scanner.wait = page.future;
      final notebook = await pdf.import();
      await pumpEditor(
        tester,
        db,
        notebook.id,
        size: const Size(1280, 800),
        scannedPdf: pdf,
      );
      await pickInMenu(tester, 'Find in notebook');
      await readFilesUntil(tester, () async {
        await tester.pump(const Duration(milliseconds: 50));
        return pdf.scanner.scanned.isNotEmpty;
      });

      // The phone reads the scan now, before anything was typed.
      expect(await db.select(db.pageWords).get(), hasLength(2));
      await tester.enterText(find.byType(TextField), 'osmosis');
      await tester.pump(FindViewModel.delay);
      await readFiles(tester);
      expect(find.text('1 of 1'), findsOneWidget);
      expect(find.text('Reading scanned pages: 1 of 1'), findsOneWidget);

      await readPage(tester);
      await tester.pumpAndSettle();
      // The one shown stays, now with one before it.
      expect(find.text('2 of 2'), findsOneWidget);
      await tester.tap(find.byTooltip('Close find'));
      await tester.pumpAndSettle();
      await tester.pump(const Duration(seconds: 1));
    });

    testWidgetsWithDatabase('are left alone once the bar closes', (
      tester,
      db,
    ) async {
      await look(tester, db);
      await tester.tap(find.byTooltip('Close find'));
      await tester.pump();
      await readPage(tester);
      await tester.pumpAndSettle();
      expect(pdf.scanner.scanned, hasLength(1));
    });
  });
}
