import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/notebook_start.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/domain/models/tool_bar_preferences.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/domain/models/zoom_box.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:lockin_z/ui/editor/widgets/page_scroller.dart';
import 'package:lockin_z/ui/editor/widgets/tool_bar.dart';
import 'package:lockin_z/ui/editor/widgets/zoom_box.dart';
import 'package:lockin_z/ui/editor/widgets/zoom_frame.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/database.dart';
import '../../helpers/editor.dart';
import '../../helpers/pdf.dart';

/// Gives the notebook [notebookId], of one page, [count] in all.
Future<void> _addPages(AppDatabase db, String notebookId, int count) async {
  for (var position = 1; position < count; position++) {
    await PageRepository(db).insertPage(
      NotebookPage(
        id: 'page $position',
        notebookId: notebookId,
        position: position,
      ),
    );
  }
}

/// Opens the zoom box from the menu.
Future<void> _open(WidgetTester tester) async {
  await tester.tap(find.byTooltip('More options'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Zoom box'));
  await tester.pumpAndSettle();
  expect(find.byType(ZoomBox), findsOne);
}

/// The page as the box shows it, and what of it is in the box.
final _boxPage = find.descendant(
  of: find.byType(ZoomBox),
  matching: find.byType(PageCanvas),
);

/// The part of the screen to write on in the box.
Rect _area(WidgetTester tester) => Rect.fromLTRB(
  tester.getRect(find.byType(ZoomBox)).left,
  tester.getRect(find.byTooltip('Next line')).bottom,
  tester.getRect(find.byType(ZoomBox)).right,
  tester.getRect(find.byType(ZoomBox)).bottom,
);

/// How many pixels a point takes on [page].
double _scale(WidgetTester tester, Finder page) =>
    tester.getSize(page).width / NotebookPage.a4Width;

/// Where the place [at] on the screen, in the box, is on the page.
Offset _onPaper(WidgetTester tester, Offset at) =>
    (at - tester.getTopLeft(_boxPage)) / _scale(tester, _boxPage);

/// The frame on the page.
Rect _frame(WidgetTester tester) => tester
    .getRect(
      find.descendant(
        of: find.byType(ZoomFrameOnPage),
        matching: find.byType(Listener),
      ),
    )
    .deflate(14);

Future<List<Stroke>> _strokes(AppDatabase db, String notebookId) async {
  final pages = PageRepository(db);
  return [
    for (final page in await pages.getPages(notebookId))
      ...await pages.getStrokes(page.id),
  ];
}

/// Draws a line of [by] from [from] with one finger.
Future<void> _write(WidgetTester tester, Offset from, Offset by) async {
  final finger = await tester.startGesture(from);
  for (var i = 0; i < 5; i++) {
    await finger.moveBy(by / 5);
    await tester.pump(const Duration(milliseconds: 16));
  }
  await finger.up();
  await tester.pump();
}

void main() {
  testWidgetsWithDatabase('writing in the box comes out small on the page', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await _open(tester);
    expect(find.textContaining('Write big here'), findsOne);

    final area = _area(tester);
    final from = area.topLeft + const Offset(40, 60);
    final start = _onPaper(tester, from);
    // What the box shows is what's in the frame, a lot smaller.
    final onPage = find.byType(PageCanvas).first;
    final frame = _frame(tester);
    expect(
      frame.topLeft,
      within(
        distance: 0.1,
        from:
            tester.getTopLeft(onPage) +
            _onPaper(tester, area.topLeft) * _scale(tester, onPage),
      ),
    );
    expect(
      frame.width,
      closeTo(
        area.width * _scale(tester, onPage) / _scale(tester, _boxPage),
        0.1,
      ),
    );

    await _write(tester, from, const Offset(80, 20));
    expect(find.textContaining('Write big here'), findsNothing);
    final stroke = (await _strokes(db, notebook.id)).single;
    expect(
      Offset(stroke.points.first.x, stroke.points.first.y),
      within(distance: 0.5, from: start),
    );
    expect(
      stroke.points.last.x - stroke.points.first.x,
      closeTo(80 / 3.6, 0.6),
    );
    // It's on the pages too, inside the frame.
    expect(
      tester.widgetList<PageCanvas>(find.byType(PageCanvas)),
      hasLength(2),
    );
    await tester.pumpAndSettle();
  });

  testWidgetsWithDatabase('moves along by itself, and to the next line', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook(
      'Biology',
      start: const NotebookStart(paper: PagePaper(style: PaperStyle.lined)),
    );
    await pumpEditor(tester, db, notebook.id);
    await _open(tester);
    final area = _area(tester);
    final before = _frame(tester);

    await _write(
      tester,
      area.topRight + const Offset(-90, 60),
      const Offset(60, 0),
    );
    expect(_frame(tester), before);
    await tester.pump(const Duration(milliseconds: 750));
    await tester.pumpAndSettle();
    final moved = _frame(tester);
    expect(moved.left - before.left, closeTo(before.width * 0.65, 0.5));
    expect(moved.top, closeTo(before.top, 0.01));

    await tester.tap(find.byTooltip('Next line'));
    await tester.pumpAndSettle();
    final next = _frame(tester);
    expect(next.left, closeTo(before.left, 0.01));
    expect(
      next.top - before.top,
      closeTo(22 * _scale(tester, find.byType(PageCanvas).first), 0.01),
    );

    await tester.tap(find.byTooltip('On along the line'));
    await tester.pumpAndSettle();
    expect(_frame(tester).left, closeTo(moved.left, 0.5));
    await tester.tap(find.byTooltip('Back along the line'));
    await tester.pumpAndSettle();
    expect(_frame(tester).left, closeTo(before.left, 0.01));
  });

  testWidgetsWithDatabase('the frame is dragged to write elsewhere', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await _open(tester);
    final before = _frame(tester);

    // Also while one finger scrolls the pages.
    await tester.tap(find.byTooltip('Scroll with finger'));
    await tester.pumpAndSettle();
    final page = tester.getTopLeft(find.byType(PageCanvas).first);
    await tester.dragFrom(before.center, const Offset(50, 80));
    await tester.pumpAndSettle();
    expect(
      _frame(tester).topLeft,
      within(distance: 0.5, from: before.topLeft + const Offset(50, 80)),
    );
    expect(tester.getTopLeft(find.byType(PageCanvas).first), page);
    expect(await _strokes(db, notebook.id), isEmpty);
  });

  testWidgetsWithDatabase('the frame goes onto another page', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await _addPages(db, notebook.id, 2);
    // A screen high enough for both.
    await pumpEditor(tester, db, notebook.id, size: const Size(500, 1800));
    await _open(tester);
    final second = tester.getRect(find.byType(PageCanvas).at(1));

    await tester.dragFrom(
      _frame(tester).center,
      second.topLeft + const Offset(200, 60) - _frame(tester).center,
    );
    await tester.pumpAndSettle();
    expect(second.contains(_frame(tester).center), isTrue);
    await _write(
      tester,
      _area(tester).topLeft + const Offset(40, 60),
      const Offset(40, 0),
    );
    expect(await PageRepository(db).getStrokes('page 1'), hasLength(1));
    await tester.pumpAndSettle();
  });

  testWidgetsWithDatabase('the pages scroll calmly with the frame at an edge', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await _addPages(db, notebook.id, 40);
    await pumpEditor(tester, db, notebook.id);
    await _open(tester);
    final view = tester.getRect(find.byType(PageScroller));
    double top() => tester.getTopLeft(find.byType(PageCanvas).first).dy;
    final before = top();

    // A finger moves hundreds of times a second: that alone scrolls nothing.
    final finger = await tester.startGesture(_frame(tester).center);
    await finger.moveTo(Offset(200, view.bottom - 1));
    for (var i = 0; i < 300; i++) {
      await finger.moveBy(Offset(i.isEven ? 1 : -1, 0));
    }
    await tester.pump();
    expect(top(), before);
    expect(_frame(tester).center.dy, closeTo(view.bottom - 1, 0.5));

    // Staying there does, and the frame stays under the finger.
    for (var i = 0; i < 20; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(before - top(), inInclusiveRange(150, 360));
    expect(_frame(tester).center.dy, closeTo(view.bottom - 1, 0.5));
    // Past the edge too, where the tools are.
    await finger.moveTo(Offset(200, view.bottom + 100));
    await tester.pump();
    expect(_frame(tester).center.dy, closeTo(view.bottom, 0.5));

    // Let go, it stops, with all of the frame in view.
    await finger.up();
    await tester.pumpAndSettle();
    final after = top();
    expect(_frame(tester).bottom, lessThan(view.bottom));
    await tester.pump(const Duration(seconds: 1));
    expect(top(), after);
  });

  testWidgetsWithDatabase('comes to where the user is', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final pages = PageRepository(db);
    await _addPages(db, notebook.id, 5);
    await pumpEditor(tester, db, notebook.id);
    await _open(tester);
    final here = find.text('Bring the zoom box here');
    expect(here, findsNothing);

    tester.state<PageScrollerState>(find.byType(PageScroller)).showPage(3);
    await tester.pumpAndSettle();
    expect(here, findsOne);
    await tester.tap(here);
    await tester.pumpAndSettle();
    expect(here, findsNothing);
    await _write(
      tester,
      _area(tester).topLeft + const Offset(40, 60),
      const Offset(40, 0),
    );
    expect(await pages.getStrokes('page 3'), hasLength(1));

    // Writing brings the page back that it's on.
    tester.state<PageScrollerState>(find.byType(PageScroller)).showPage(0);
    await tester.pumpAndSettle();
    expect(here, findsOne);
    await _write(
      tester,
      _area(tester).topLeft + const Offset(40, 80),
      const Offset(40, 0),
    );
    await tester.pumpAndSettle();
    expect(here, findsNothing);
    expect(await pages.getStrokes('page 3'), hasLength(2));
  });

  testWidgetsWithDatabase('a thumb on the page leaves the writing alone', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await _open(tester);
    final area = _area(tester);
    final edge = tester.getRect(find.byType(PageScroller)).topLeft;

    // The thumb of the hand that holds the phone, before and during.
    final thumb = await tester.startGesture(edge + const Offset(30, 300));
    final finger = await tester.startGesture(
      area.topLeft + const Offset(40, 60),
    );
    await finger.moveBy(const Offset(30, 0));
    await thumb.up();
    final again = await tester.startGesture(edge + const Offset(30, 310));
    await finger.moveBy(const Offset(30, 0));
    await finger.up();
    await again.up();
    await tester.pumpAndSettle();
    final stroke = (await _strokes(db, notebook.id)).single;
    expect(
      stroke.points.last.x - stroke.points.first.x,
      closeTo(60 / 3.6, 0.6),
    );
  });

  testWidgetsWithDatabase('two fingers move what the box shows', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await _open(tester);
    final area = _area(tester);
    await tester.tap(find.byTooltip('On along the line'));
    await tester.pumpAndSettle();
    final before = _frame(tester);

    final fingers = [
      await tester.startGesture(area.topLeft + const Offset(100, 60)),
      await tester.startGesture(area.topLeft + const Offset(200, 60)),
    ];
    for (var i = 0; i < 6; i++) {
      for (final finger in fingers) {
        await finger.moveBy(const Offset(10, -8));
      }
      await tester.pump(const Duration(milliseconds: 16));
    }
    for (final finger in fingers) {
      await finger.up();
    }
    await tester.pumpAndSettle();
    final after = _frame(tester);
    expect(after.left, lessThan(before.left - 5));
    expect(after.top, greaterThan(before.top + 3));
    expect(after.width, closeTo(before.width, 0.5));
    expect(await _strokes(db, notebook.id), isEmpty);
  });

  testWidgetsWithDatabase('a hand rests on the box while a pen writes', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: const Size(800, 1200));
    await _open(tester);
    final before = _frame(tester);
    final area = _area(tester);
    final onPage = tester.getRect(find.byType(PageScroller)).center;

    Future<void> writeOn(Offset at, Offset handAt) async {
      final pen = await tester.startGesture(at, kind: PointerDeviceKind.stylus);
      // A palm touches in more than one place, and slips.
      final palm = [
        await tester.startGesture(handAt),
        await tester.startGesture(handAt + const Offset(50, 20)),
      ];
      for (var i = 0; i < 5; i++) {
        await pen.moveBy(const Offset(6, 0));
        for (final touch in palm) {
          await touch.moveBy(const Offset(-6, 3));
        }
        await tester.pump(const Duration(milliseconds: 16));
      }
      await pen.up();
      for (final touch in palm) {
        await touch.up();
      }
      await tester.pumpAndSettle();
    }

    final page = tester.getTopLeft(find.byType(PageCanvas).first);
    await writeOn(
      onPage + const Offset(0, 100),
      area.center - const Offset(0, 40),
    );
    expect(await _strokes(db, notebook.id), hasLength(1));
    expect(_frame(tester), before, reason: 'the box stays');
    expect(tester.getTopLeft(find.byType(PageCanvas).first), page);

    // And the other way around.
    await writeOn(area.topLeft + const Offset(60, 60), onPage);
    expect(await _strokes(db, notebook.id), hasLength(2));
    expect(tester.getTopLeft(find.byType(PageCanvas).first), page);
    // Neither was taken for a tap of two fingers, which undoes.
    expect(find.text('Undo'), findsNothing);
  });

  testWidgetsWithDatabase('its height is dragged, and stays', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await _open(tester);
    final before = tester.getSize(find.byType(ZoomBox)).height;
    final bar = tester.getRect(find.byTooltip('Next line'));

    await tester.timedDragFrom(
      Offset(206, bar.center.dy),
      const Offset(0, -100),
      const Duration(milliseconds: 300),
    );
    await tester.pumpAndSettle();
    final higher = tester.getSize(find.byType(ZoomBox)).height;
    expect(higher - before, closeTo(100, 1));

    await tester.tap(find.byTooltip('Close the zoom box'));
    await tester.pumpAndSettle();
    expect(find.byType(ZoomBox), findsNothing);
    expect(find.byType(ZoomFrameOnPage), findsNothing);
    await _open(tester);
    expect(tester.getSize(find.byType(ZoomBox)).height, closeTo(higher, 0.1));
  });

  testWidgetsWithDatabase('its settings say how it moves on', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await _open(tester);
    await tester.tap(find.byTooltip('Zoom box settings'));
    await tester.pumpAndSettle();
    expect(find.text('0.7 seconds'), findsOne);
    expect(find.text('9 mm'), findsOne);

    final sliders = find.byType(Slider);
    await tester.tapAt(
      tester.getRect(sliders.last).centerRight - const Offset(30, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('25 mm'), findsOne);
    await tester.tap(find.text('Move on by itself'));
    await tester.pumpAndSettle();
    expect(tester.widget<Slider>(sliders.first).onChanged, isNull);

    final saved = await SettingsRepository(db).zoomBox();
    expect(saved.movesOn, isFalse);
    expect(saved.lineMm, 25);
  });

  testWidgetsWithDatabase('opens from the tool bar and with a quick touch', (
    tester,
    db,
  ) async {
    final settings = SettingsRepository(db);
    await settings.setToolBarPreferences(
      const ToolBarPreferences().copyWith(
        buttons: const [
          ToolBarButton.tool(EditorTool.pen),
          ToolBarButton.shortcut(ToolBarShortcut.zoomBox),
        ],
      ),
    );
    await settings.setToolPreferences(
      const ToolPreferences().withQuickTouch(
        QuickTouch.threeFingerTap,
        QuickTouchAction.zoomBox,
      ),
    );
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);

    final button = find.descendant(
      of: find.byType(CompactToolBar),
      matching: find.byTooltip('Zoom box'),
    );
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.byType(ZoomBox), findsOne);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(find.byType(ZoomBox), findsNothing);

    final middle = tester.getCenter(find.byType(PageScroller));
    final fingers = [
      for (var i = 0; i < 3; i++)
        await tester.startGesture(middle + Offset(30.0 * i, 0)),
    ];
    for (final finger in fingers) {
      await finger.up();
    }
    await tester.pumpAndSettle();
    expect(find.byType(ZoomBox), findsOne);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgetsWithDatabase('draws only the part of a PDF it shows', (
    tester,
    db,
  ) async {
    await SettingsRepository(db)
        .setZoomBox(const ZoomBoxSettings(zoom: ZoomBoxSettings.maxZoom));
    final reader = FakePdfReader();
    final notebook = await PdfRepository(
      db,
      MemoryPdfStore(),
      reader: reader,
    ).importPdf('/Book.pdf', fileName: 'Book.pdf');
    await pumpEditor(
      tester,
      db,
      notebook.id,
      pdfReader: reader,
      pixelRatio: 2.6,
    );
    await _open(tester);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();

    final drawings = reader.opened.single.pages.single.drawings;
    final sharpest = drawings.reduce((a, b) => a.scale > b.scale ? a : b);
    // About as wide as the box, with some around it, and not as high as the
    // screen.
    final shown = _area(tester).size / _scale(tester, _boxPage);
    expect(sharpest.area.width, lessThan(shown.width * 2));
    expect(sharpest.area.height, lessThan(shown.height + shown.width));
  });

  testWidgetsWithDatabase('goes away with a notebook that is left', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await _open(tester);
    await _write(
      tester,
      _area(tester).topRight + const Offset(-90, 60),
      const Offset(60, 0),
    );
    // Before it moves on.
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump(const Duration(seconds: 2));
    expect(tester.takeException(), isNull);
  });
}
