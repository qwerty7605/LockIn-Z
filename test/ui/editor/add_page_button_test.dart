import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/domain/models/page_paper.dart';
import 'package:lockin_z/ui/editor/widgets/add_page_button.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:lockin_z/ui/editor/widgets/pen_watch.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/database.dart';
import '../../helpers/drawing_tools.dart';
import '../../helpers/editor.dart';

void main() {
  final button = find.widgetWithText(TextButton, 'Add page');

  group('below the last page', () {
    testWidgetsWithDatabase('adds one like it, and goes there', (
      tester,
      db,
    ) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await pumpEditor(tester, db, notebook.id);
      final page = tester.getRect(find.byType(PageCanvas));
      final at = tester.getRect(button);
      expect(at.top, greaterThanOrEqualTo(page.bottom));
      expect(at.center.dx, closeTo(page.center.dx, 0.5));

      await tester.tap(button);
      await tester.pumpAndSettle();

      expect(find.text('2 / 2'), findsOneWidget);
      expect(await PageRepository(db).getPages(notebook.id), hasLength(2));
      // The new page is what's looked at, with the button below it.
      expect(editorOf(tester).currentPage, 1);
      expect(button.hitTestable(), findsOneWidget);
    });

    testWidgetsWithDatabase('adds it at the end, whichever page is looked at', (
      tester,
      db,
    ) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await pumpEditor(tester, db, notebook.id);
      final editor = editorOf(tester);
      editor.addPage();
      await tester.pumpAndSettle();
      // The first page has another paper than the last.
      editor.setCurrentPage(0);
      editor.setPaper(const PagePaper(style: PaperStyle.grid));
      await tester.pumpAndSettle();
      final last = editor.pages.last.paper.style;
      expect(last, isNot(PaperStyle.grid));

      expect(editor.addPage(last: true), 2);
      expect(editor.pages, hasLength(3));
      expect(editor.pages.last.paper.style, last);
      expect(editor.currentPage, 2);
      await tester.pumpAndSettle();
    });
  });

  group('a hand', () {
    var added = 0;

    Future<PenWatch> pump(WidgetTester tester) async {
      added = 0;
      final pens = PenWatch();
      addTearDown(pens.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Listener(
            onPointerDown: pens.follow,
            onPointerMove: pens.follow,
            onPointerUp: pens.follow,
            onPointerCancel: pens.follow,
            child: Scaffold(
              body: Column(
                children: [
                  const SizedBox(height: 300, child: Placeholder()),
                  AddPageButton(pens: pens, onPressed: () => added++),
                ],
              ),
            ),
          ),
        ),
      );
      return pens;
    }

    Duration at(int milliseconds) => Duration(milliseconds: milliseconds);
    const writing = Offset(200, 200);

    testWidgets('that rests there while a pen writes adds nothing', (
      tester,
    ) async {
      await pump(tester);
      final pen = await tester.createGesture(kind: PointerDeviceKind.stylus);
      final hand = await tester.createGesture();
      final there = tester.getCenter(button);

      // Down and up again before the pen lifts.
      await pen.down(writing, timeStamp: at(1000));
      await hand.down(there, timeStamp: at(1100));
      await hand.up(timeStamp: at(1200));
      await pen.up(timeStamp: at(1300));
      await tester.pump();
      expect(added, 0);
      // And right after it did.
      await hand.down(there, timeStamp: at(1500));
      await hand.up(timeStamp: at(1600));
      await tester.pump();
      expect(added, 0);
    });

    testWidgets('that was there first adds nothing either', (tester) async {
      await pump(tester);
      final pen = await tester.createGesture(kind: PointerDeviceKind.stylus);
      final hand = await tester.createGesture();
      await hand.down(tester.getCenter(button), timeStamp: at(1000));
      await pen.down(writing, timeStamp: at(1050));
      await pen.up(timeStamp: at(1200));
      await hand.up(timeStamp: at(3000));
      await tester.pump();
      expect(added, 0);
    });

    testWidgets('is told from a finger and from a pen, that tap', (
      tester,
    ) async {
      await pump(tester);
      final there = tester.getCenter(button);
      final pen = await tester.createGesture(kind: PointerDeviceKind.stylus);
      await pen.down(writing, timeStamp: at(1000));
      await pen.up(timeStamp: at(1100));
      final finger = await tester.createGesture();
      await finger.down(there, timeStamp: at(2000));
      await finger.up(timeStamp: at(2100));
      await tester.pump();
      expect(added, 1);
      // A pen right after it wrote.
      await pen.down(writing, timeStamp: at(3000));
      await pen.up(timeStamp: at(3100));
      await pen.down(there, timeStamp: at(3200));
      await pen.up(timeStamp: at(3300));
      await tester.pump();
      expect(added, 2);
    });
  });
}
