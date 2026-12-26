import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/page_change.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/ui/editor/view_models/find_view_model.dart';
import 'package:material_ui/material_ui.dart';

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

    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Find in notebook'));
    await tester.pumpAndSettle();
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
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Find in notebook'));
    await tester.pumpAndSettle();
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
      await tester.tap(find.byTooltip('More options'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Find in notebook'));
      await tester.pumpAndSettle();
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
