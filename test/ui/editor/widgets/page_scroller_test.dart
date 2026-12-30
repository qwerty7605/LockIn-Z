import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/quick_touches.dart';
import 'package:lockin_z/domain/models/window_place.dart';
import 'package:lockin_z/ui/core/floating_window.dart';
import 'package:lockin_z/ui/editor/widgets/page_scroller.dart';
import 'package:lockin_z/ui/editor/widgets/pen_watch.dart';
import 'package:lockin_z/ui/editor/widgets/quick_touch_detector.dart';
import 'package:material_ui/material_ui.dart';

const _a4 = NotebookPage.a4Width / NotebookPage.a4Height;
const _gap = PageScrollerState.gap;

/// Pages are 368 wide in a 400 x 800 view, with 16 of margin, so A4 pages
/// are about 520 tall, 528 with the gap.
Future<GlobalKey<PageScrollerState>> _pumpScroller(
  WidgetTester tester, {
  List<double> aspectRatios = const [
    _a4,
    _a4,
    _a4,
    _a4,
    _a4,
    _a4,
    _a4,
    _a4,
    _a4,
    _a4,
  ],
  bool panWithOneFinger = true,
  ValueChanged<int>? onCurrentPageChanged,
  ValueGetter<bool>? holdsFingers,
  List<int>? pageColumns,
  Size view = const Size(400, 800),
  Set<QuickTouch> quickTouches = const {},
  ValueChanged<QuickTouch>? onQuickTouch,
  GlobalKey<PageScrollerState>? shown,
  PenWatch? pens,
  Widget Function(BuildContext, Size, Rect? Function(int))? overlayBuilder,
  double coveredTop = 0,
}) async {
  tester.view
    ..physicalSize = view
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final key = shown ?? GlobalKey<PageScrollerState>();
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: PageScroller(
        key: key,
        pageAspectRatios: aspectRatios,
        pageKey: ValueKey<int>.new,
        panWithOneFinger: panWithOneFinger,
        onCurrentPageChanged: onCurrentPageChanged,
        holdsFingers: holdsFingers,
        pageColumns: pageColumns,
        quickTouches: quickTouches,
        onQuickTouch: onQuickTouch,
        pens: pens,
        overlayBuilder: overlayBuilder,
        coveredTop: coveredTop,
        pageBuilder: (context, index) => ColoredBox(
          color: const Color(0xFFFFFFFF),
          child: Text('Page $index'),
        ),
      ),
    ),
  );
  return key;
}

Rect _page(WidgetTester tester, int index) =>
    tester.getRect(find.byKey(ValueKey(index)));

/// Puts [count] fingers side by side on the pages [at] milliseconds in, and
/// lifts them [holdFor] later, having moved them by [moveBy] on the way.
Future<void> _touch(
  WidgetTester tester,
  int count, {
  required int at,
  int holdFor = 100,
  Offset moveBy = Offset.zero,
}) async {
  Duration time(int ms) => Duration(milliseconds: ms);
  final fingers = [
    for (var i = 0; i < count; i++) await tester.createGesture(),
  ];
  for (final (i, finger) in fingers.indexed) {
    await finger.down(Offset(120.0 + 60 * i, 400), timeStamp: time(at));
  }
  if (moveBy != Offset.zero) {
    for (var step = 1; step <= 5; step++) {
      for (final finger in fingers) {
        await finger.moveBy(
          moveBy / 5,
          timeStamp: time(at + holdFor * step ~/ 6),
        );
      }
    }
  }
  for (final finger in fingers) {
    await finger.up(timeStamp: time(at + holdFor));
  }
  await tester.pump();
}

void main() {
  // Frames come every 16 ms, as on a phone.
  const frame = Duration(milliseconds: 16);

  testWidgets('pages of other shapes keep their proportions', (tester) async {
    await _pumpScroller(tester, aspectRatios: const [4 / 3, _a4, 1]);

    final slide = _page(tester, 0);
    final paper = _page(tester, 1);
    expect(slide.width, 368);
    expect(slide.height, closeTo(368 * 3 / 4, 1e-6));
    expect(paper.width, 368);
    expect(paper.top, closeTo(slide.bottom + _gap, 1e-6));
    expect(paper.width / paper.height, closeTo(_a4, 1e-6));
  });

  testWidgets('two pages side by side fit the view like an open book', (
    tester,
  ) async {
    // A lone page, a spread, a page on the right alone, then a spread.
    final key = await _pumpScroller(
      tester,
      aspectRatios: const [_a4, _a4, _a4, _a4, _a4, _a4],
      pageColumns: const [0, 0, 1, 1, 0, 1],
      view: const Size(1280, 800),
    );

    final first = _page(tester, 0);
    final left = _page(tester, 1);
    final right = _page(tester, 2);
    // As tall as the view allows, less the margins, in the middle.
    expect(first.height, closeTo(800 - 32, 1e-6));
    expect(left.top, closeTo(first.bottom + _gap, 1e-6));
    expect(right.top, left.top);
    expect(right.left, closeTo(left.right + _gap, 1e-6));
    expect(left.left, first.left);
    expect((left.left + right.right) / 2, closeTo(640, 1e-6));

    final state = key.currentState!..showPage(3);
    await tester.pump();
    final alone = _page(tester, 3);
    expect(alone.top, 16);
    expect(alone.left, right.left);
    final point = state.pointAt(alone.center)!;
    expect(point.index, 3);
    // The page on the left of the next row.
    expect(state.pointAt(Offset(left.center.dx, alone.bottom + 40))?.index, 4);
  });

  group('keeps the page being viewed in place', () {
    const wide = Size(1280, 800);
    final pages = List.filled(200, _a4);
    final spreads = [for (var i = 0; i < 200; i++) i % 2];

    testWidgets('when pages go side by side, and back', (tester) async {
      final viewed = <int>[];
      final key = await _pumpScroller(
        tester,
        aspectRatios: pages,
        view: wide,
        onCurrentPageChanged: viewed.add,
      );
      key.currentState!.showPage(150);
      await tester.pump();
      await tester.dragFrom(const Offset(640, 400), const Offset(0, -300));
      await tester.pumpAndSettle();
      expect(_page(tester, 150).top, lessThan(-200));

      // The whole spread shows, not where in the page the view was.
      await _pumpScroller(
        tester,
        aspectRatios: pages,
        view: wide,
        onCurrentPageChanged: viewed.add,
        pageColumns: spreads,
        shown: key,
      );
      await tester.pump();
      expect(_page(tester, 150).top, closeTo(16, 1e-6));
      expect(_page(tester, 151).top, closeTo(16, 1e-6));

      await _pumpScroller(
        tester,
        aspectRatios: pages,
        view: wide,
        onCurrentPageChanged: viewed.add,
        shown: key,
      );
      await tester.pump();
      expect(_page(tester, 150).top, closeTo(16, 1e-6));
      expect(viewed, [150]);
    });

    testWidgets('while the keyboard is open', (tester) async {
      final viewed = <int>[];
      Future<GlobalKey<PageScrollerState>> pump(
        double height, [
        GlobalKey<PageScrollerState>? shown,
      ]) => _pumpScroller(
        tester,
        aspectRatios: pages,
        view: Size(wide.width, height),
        onCurrentPageChanged: viewed.add,
        pageColumns: spreads,
        shown: shown,
      );
      final key = await pump(800);
      key.currentState!.showPage(150);
      await tester.pump();
      await tester.dragFrom(const Offset(640, 400), const Offset(0, -100));
      await tester.pumpAndSettle();
      final before = _page(tester, 150);
      expect(before.top, lessThan(-50));

      // As much of the page is above the view while it's lower, and very
      // low.
      await pump(400, key);
      await tester.pump();
      final low = _page(tester, 150);
      expect(low.height, closeTo(400 - 32, 1e-6));
      expect(
        (low.top - 16) / low.height,
        closeTo((before.top - 16) / before.height, 1e-6),
      );
      await pump(20, key);
      await tester.pump();
      await pump(800, key);
      await tester.pump();
      expect(_page(tester, 150).top, closeTo(before.top, 1e-6));
      expect(viewed, [150]);
    });

    testWidgets('when the view gets wider', (tester) async {
      final viewed = <int>[];
      final key = await _pumpScroller(
        tester,
        aspectRatios: pages,
        onCurrentPageChanged: viewed.add,
      );
      key.currentState!.showPage(150);
      await tester.pump();

      await _pumpScroller(
        tester,
        aspectRatios: pages,
        onCurrentPageChanged: viewed.add,
        view: wide,
        shown: key,
      );
      await tester.pump();
      expect(_page(tester, 150).top, closeTo(16, 1e-6));
      expect(viewed, [150]);
    });

    testWidgets('and a glide goes on', (tester) async {
      // Where a flick ends, with the view changing to [size] on the way.
      Future<({double changed, double end})> glide(Size size) async {
        final key = await _pumpScroller(tester, aspectRatios: pages);
        // How many pages are above the view.
        double above() {
          final first = [
            for (var i = 0; i < pages.length; i++)
              if (find.byKey(ValueKey(i)).evaluate().isNotEmpty) i,
          ].first;
          final page = _page(tester, first);
          return first - page.top / page.height;
        }

        await tester.flingFrom(
          const Offset(200, 600),
          const Offset(0, -300),
          3000,
        );
        await tester.pump(frame);
        await tester.pump(const Duration(milliseconds: 100));
        await _pumpScroller(
          tester,
          aspectRatios: pages,
          view: size,
          shown: key,
        );
        await tester.pump();
        final changed = above();
        await tester.pumpAndSettle(frame);
        return (changed: changed, end: above());
      }

      final same = await glide(const Size(400, 800));
      expect(same.end, greaterThan(same.changed + 2));
      // A keyboard opens or closes: the pages don't move, so the flick ends
      // in the same place.
      final lower = await glide(const Size(400, 500));
      expect(lower.changed, closeTo(same.changed, 1e-6));
      expect(lower.end, closeTo(same.end, 1e-6));
      // The device is turned: pages twice as wide and tall, so half as many
      // go by.
      final turned = await glide(const Size(800, 400));
      expect(turned.end, greaterThan(turned.changed + 1));
      expect(turned.end, lessThan(same.end));
    });
  });

  testWidgets('pages fill the width, and only those in view are built', (
    tester,
  ) async {
    await _pumpScroller(tester);

    final first = _page(tester, 0);
    expect(first.topLeft, const Offset(16, 16));
    expect(first.width, 368);
    expect(first.width / first.height, closeTo(_a4, 1e-6));
    expect(_page(tester, 1).top, closeTo(first.bottom + _gap, 1e-6));
    expect(find.text('Page 2'), findsNothing);
  });

  testWidgets('one finger scrolls only when fingers do not draw', (
    tester,
  ) async {
    await _pumpScroller(tester, panWithOneFinger: false);
    await tester.drag(find.text('Page 0'), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(_page(tester, 0).top, 16);

    await _pumpScroller(tester);
    await tester.drag(find.text('Page 0'), const Offset(0, -300));
    await tester.pumpAndSettle();
    expect(_page(tester, 0).top, lessThan(-200));
  });

  testWidgets('fingers the pages hold, such as one dragging a selection, '
      "don't scroll", (tester) async {
    var held = true;
    await _pumpScroller(tester, holdsFingers: () => held);

    final finger = await tester.startGesture(const Offset(200, 600));
    await finger.moveBy(const Offset(0, -100));
    await finger.moveBy(const Offset(0, -100));
    await tester.pump();
    expect(_page(tester, 0).top, 16);

    // Once let go, it pans from where it is, without jumping.
    held = false;
    await finger.moveBy(const Offset(0, -100));
    await finger.moveBy(const Offset(0, -100));
    await finger.up();
    await tester.pumpAndSettle();
    expect(_page(tester, 0).top, lessThan(-150));
    expect(_page(tester, 0).top, greaterThan(-250));
  });

  testWidgets('finds the middle of the part of a page in view', (tester) async {
    final key = await _pumpScroller(tester);
    const pageHeight = 368 / _a4;

    final first = key.currentState!.middleOfPage(0)!;
    expect(first.index, 0);
    expect(first.pageSize, const Size(368, pageHeight));
    expect(first.offset.dx, closeTo(184, 1e-9));
    expect(first.offset.dy, closeTo(pageHeight / 2, 1e-9));

    // The second page starts below the first, and the view shows its top.
    final second = key.currentState!.middleOfPage(1)!;
    const top = 16 + pageHeight + _gap;
    expect(second.offset.dy, closeTo((800 - top) / 2, 1e-9));

    // A page out of view gives its own middle.
    final last = key.currentState!.middleOfPage(9)!;
    expect(last.offset.dy, closeTo(pageHeight / 2, 1e-9));
    expect(key.currentState!.middleOfPage(10), isNull);
  });

  testWidgets('finds the middle beside the windows that float over it', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final key = GlobalKey<PageScrollerState>();
    Future<Offset> middle(List<WindowPlace> windows) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Padding(
            // So the pages don't start where the screen does.
            padding: const EdgeInsets.only(top: 50),
            child: Stack(
              children: [
                PageScroller(
                  key: key,
                  pageAspectRatios: List.filled(10, _a4),
                  pageKey: ValueKey<int>.new,
                  panWithOneFinger: true,
                  pageBuilder: (context, index) => const SizedBox(),
                ),
                for (final place in windows)
                  FloatingWindow(
                    name: 'test',
                    place: place,
                    onPlaced: (_) {},
                    smallest: const Size(100, 100),
                    child: const SizedBox(),
                  ),
              ],
            ),
          ),
        ),
      );
      final state = key.currentState!;
      final box = state.context.findRenderObject()! as RenderBox;
      final page = state.partInView(0)!;
      expect(page.width, 1);
      final point = state.middleOfPage(0)!;
      // On the screen: the page is 16 from the left and top.
      return box.localToGlobal(const Offset(16, 16)) + point.offset;
    }

    const pageHeight = 368 / _a4;
    const top = 50 + 16.0;
    expect(await middle([]), const Offset(200, top + pageHeight / 2));

    // Over its upper half: the middle is under the window.
    const up = WindowPlace(x: 0, y: 0, width: 300, height: 300);
    final under = await middle([up]);
    expect(under.dx, 200);
    const windowEnd = 50 + 8 + 300.0;
    expect(under.dy, closeTo((windowEnd + top + pageHeight) / 2, 0.01));

    // Two of them leave room only at the right of one.
    const down = WindowPlace(x: 0, y: 1, width: 200, height: 420);
    final beside = await middle([up, down]);
    for (final window in FloatingWindow.onScreen) {
      expect(window.contains(beside), isFalse);
    }
    expect(FloatingWindow.onScreen, hasLength(2));

    // One that leaves next to nothing doesn't count.
    const all = WindowPlace(x: 0, y: 0, width: 400, height: 800);
    expect(await middle([all]), const Offset(200, top + pageHeight / 2));

    await middle([]);
    expect(FloatingWindow.onScreen, isEmpty);
  });

  testWidgets('finds which page a point is on, and where', (tester) async {
    final key = await _pumpScroller(tester);
    final scroller = key.currentState!;
    const pageHeight = 368 / _a4;
    const secondTop = 16 + pageHeight + _gap;

    final onFirst = scroller.pointAt(const Offset(116, 66))!;
    expect(onFirst.index, 0);
    expect(onFirst.offset, const Offset(100, 50));
    expect(onFirst.pageSize, const Size(368, pageHeight));

    final onSecond = scroller.pointAt(const Offset(216, secondTop + 10))!;
    expect(onSecond.index, 1);
    expect(onSecond.offset.dx, 200);
    expect(onSecond.offset.dy, closeTo(10, 1e-9));

    // In the margin and between pages.
    expect(scroller.pointAt(const Offset(8, 66)), isNull);
    expect(scroller.pointAt(const Offset(116, secondTop - 4)), isNull);
  });

  testWidgets('a pen never scrolls', (tester) async {
    await _pumpScroller(tester);

    await tester.drag(
      find.text('Page 0'),
      const Offset(0, -300),
      kind: PointerDeviceKind.stylus,
    );
    await tester.pumpAndSettle();

    expect(_page(tester, 0).top, 16);
  });

  testWidgets('fingers resting on the screen while a pen writes stay put', (
    tester,
  ) async {
    await _pumpScroller(tester);

    final palm = await tester.startGesture(const Offset(200, 600));
    final pen = await tester.startGesture(
      const Offset(200, 200),
      kind: PointerDeviceKind.stylus,
    );
    await palm.moveBy(const Offset(0, -100));
    await pen.up();
    await palm.moveBy(const Offset(0, -100));
    await palm.up();
    await tester.pumpAndSettle();

    expect(_page(tester, 0).top, 16);
  });

  testWidgets('a two-finger flick glides on after the fingers lift', (
    tester,
  ) async {
    await _pumpScroller(
      tester,
      panWithOneFinger: false,
      aspectRatios: List.filled(40, _a4),
    );

    final first = await tester.startGesture(const Offset(150, 600));
    final second = await tester.startGesture(const Offset(250, 600));
    for (var i = 1; i <= 5; i++) {
      final at = Duration(milliseconds: 10 * i);
      await first.moveBy(const Offset(0, -40), timeStamp: at);
      await second.moveBy(const Offset(0, -40), timeStamp: at);
    }
    await first.up(timeStamp: const Duration(milliseconds: 60));
    await second.up(timeStamp: const Duration(milliseconds: 80));
    await tester.pumpAndSettle();

    // The fingers moved 200; the glide takes it pages further.
    expect(find.text('Page 0'), findsNothing);
    expect(find.text('Page 3'), findsNothing);
  });

  // A real finger never flicks straight up: it drifts sideways a bit, where
  // pages that fit the width can't go.
  testWidgets('a slanted flick glides on, though pages fit the width', (
    tester,
  ) async {
    final pages = <int>[];
    await _pumpScroller(
      tester,
      aspectRatios: List.filled(40, _a4),
      onCurrentPageChanged: pages.add,
    );

    await tester.flingFrom(
      const Offset(200, 600),
      const Offset(40, -300),
      3000,
    );
    await tester.pumpAndSettle(frame);

    // The finger moved 300, under one page; the glide takes it pages on.
    expect(pages.last, greaterThanOrEqualTo(4));
  });

  testWidgets('a slanted two-finger flick glides on', (tester) async {
    final pages = <int>[];
    await _pumpScroller(
      tester,
      panWithOneFinger: false,
      aspectRatios: List.filled(40, _a4),
      onCurrentPageChanged: pages.add,
    );

    final first = await tester.startGesture(const Offset(150, 600));
    final second = await tester.startGesture(const Offset(250, 600));
    for (var i = 1; i <= 5; i++) {
      final at = Duration(milliseconds: 10 * i);
      await first.moveBy(const Offset(6, -40), timeStamp: at);
      await second.moveBy(const Offset(6, -40), timeStamp: at);
    }
    await first.up(timeStamp: const Duration(milliseconds: 60));
    await second.up(timeStamp: const Duration(milliseconds: 80));
    await tester.pumpAndSettle(frame);

    expect(pages.last, greaterThanOrEqualTo(4));
  });

  testWidgets('a glide that reaches the side goes on down', (tester) async {
    final pages = <int>[];
    final key = await _pumpScroller(
      tester,
      aspectRatios: List.filled(40, _a4),
      onCurrentPageChanged: pages.add,
    );
    // Zoomed in, the pages can move sideways too.
    final first = await tester.startGesture(const Offset(150, 300));
    final second = await tester.startGesture(const Offset(250, 300));
    await first.moveBy(const Offset(-100, 0));
    await second.moveBy(const Offset(100, 0));
    await first.up();
    await second.up();
    await tester.pumpAndSettle(frame);
    final zoom = key.currentState!.zoom;
    expect(zoom, greaterThan(1.5));

    await tester.flingFrom(
      const Offset(200, 600),
      const Offset(150, -300),
      3000,
    );
    await tester.pumpAndSettle(frame);

    // It stopped at the left side, and went on down pages.
    final shown = pages.last;
    expect(shown, greaterThanOrEqualTo(2));
    expect(_page(tester, shown).left, closeTo(16 * zoom, 1e-6));
  });

  testWidgets('flicking again while it glides goes further', (tester) async {
    Future<void> flick() =>
        tester.flingFrom(const Offset(200, 600), const Offset(0, -300), 3000);
    final pages = <int>[];
    final key = await _pumpScroller(
      tester,
      aspectRatios: List.filled(200, _a4),
      onCurrentPageChanged: pages.add,
    );
    expect(key.currentState, isNotNull);

    await flick();
    await tester.pumpAndSettle();
    final once = pages.last;

    await flick();
    await tester.pump(const Duration(milliseconds: 100));
    final before = pages.last;
    await flick();
    await tester.pumpAndSettle();
    // A flick from rest went [once] pages; one on a gliding page goes
    // much further.
    expect(pages.last - before, greaterThan(once * 1.5));
  });

  testWidgets('two fingers pinch to zoom, even when fingers draw', (
    tester,
  ) async {
    final key = await _pumpScroller(tester, panWithOneFinger: false);

    final first = await tester.startGesture(const Offset(150, 300));
    final second = await tester.startGesture(const Offset(250, 300));
    await first.moveBy(const Offset(-50, 0));
    await second.moveBy(const Offset(50, 0));
    await first.up();
    await second.up();
    await tester.pumpAndSettle();

    final zoom = key.currentState!.zoom;
    expect(zoom, greaterThan(1.2));
    expect(_page(tester, 0).width, closeTo(368 * zoom, 1e-6));
  });

  testWidgets('shows a page, and reports the page that fills the view', (
    tester,
  ) async {
    final reported = <int>[];
    final key = await _pumpScroller(tester, onCurrentPageChanged: reported.add);

    key.currentState!.showPage(5);
    await tester.pump();
    expect(_page(tester, 5).top, closeTo(16, 1e-6));
    expect(reported, [5]);

    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(const Offset(200, 400)));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 540)));
    await tester.pump();
    expect(reported, [5, 6]);
  });

  testWidgets('shows a page in place of another, keeping the view', (
    tester,
  ) async {
    final reported = <int>[];
    final key = await _pumpScroller(tester, onCurrentPageChanged: reported.add);
    final state = key.currentState!..showPage(2);
    await tester.pump();
    // Scrolled a little past the top of page 2, and zoomed in.
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(const Offset(200, 400)));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 30)));
    await tester.pump();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, -100)));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
    final zoom = state.zoom;
    expect(zoom, greaterThan(1));
    final before = _page(tester, 2);

    state.showPage(7, inPlaceOf: 2);
    await tester.pump();

    final after = _page(tester, 7);
    expect(after.top, closeTo(before.top, 1e-6));
    expect(after.left, closeTo(before.left, 1e-6));
    expect(after.size, before.size);
    expect(state.zoom, zoom);
    expect(reported.last, 7);
  });

  testWidgets('waits for a page just added, then shows it in place', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(400, 800)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final reported = <int>[];
    final key = GlobalKey<PageScrollerState>();
    Widget scroller(int count) => Directionality(
      textDirection: TextDirection.ltr,
      child: PageScroller(
        key: key,
        pageAspectRatios: List.filled(count, _a4),
        pageKey: ValueKey<int>.new,
        panWithOneFinger: true,
        onCurrentPageChanged: reported.add,
        pageBuilder: (context, index) => ColoredBox(
          color: const Color(0xFFFFFFFF),
          child: Text('Page $index'),
        ),
      ),
    );
    await tester.pumpWidget(scroller(10));
    key.currentState!.showPage(5);
    await tester.pump();
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(const Offset(200, 400)));
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, 30)));
    await tester.pump();
    final before = _page(tester, 5);

    // A page goes in at 3, before the one in view, and is asked for before
    // it's laid out.
    key.currentState!.showPage(3, inPlaceOf: 5, pageCount: 11);
    await tester.pump();
    expect(_page(tester, 5).top, before.top);
    await tester.pumpWidget(scroller(11));

    // In the same frame, so the view never jumps.
    expect(_page(tester, 3).top, closeTo(before.top, 1e-6));
    await tester.pump();
    expect(reported.last, 3);

    // One added without a page to stand in for shows from its top.
    key.currentState!.showPage(8, pageCount: 12);
    await tester.pumpWidget(scroller(12));
    expect(_page(tester, 8).top, closeTo(16, 1e-6));
  });

  group('quick touches', () {
    testWidgets('two fingers tapping, and three, do something', (tester) async {
      final touches = <QuickTouch>[];
      await _pumpScroller(
        tester,
        panWithOneFinger: false,
        quickTouches: const {
          QuickTouch.twoFingerTap,
          QuickTouch.threeFingerTap,
        },
        onQuickTouch: touches.add,
      );

      await _touch(tester, 2, at: 0);
      expect(touches, [QuickTouch.twoFingerTap]);
      await _touch(tester, 3, at: 1000);
      expect(touches, [QuickTouch.twoFingerTap, QuickTouch.threeFingerTap]);
      await _touch(tester, 1, at: 2000);
      expect(touches, hasLength(2));
      expect(_page(tester, 0).top, 16);
    });

    testWidgets('fingers that move, stay long, or rest while a pen writes '
        'do nothing', (tester) async {
      final touches = <QuickTouch>[];
      await _pumpScroller(
        tester,
        panWithOneFinger: false,
        quickTouches: const {QuickTouch.twoFingerTap},
        onQuickTouch: touches.add,
      );

      // Scrolling.
      await _touch(tester, 2, at: 0, moveBy: const Offset(0, -100));
      expect(_page(tester, 0).top, lessThan(16));
      // Resting.
      await _touch(tester, 2, at: 1000, holdFor: 500);
      // A palm as the pen writes, and just after.
      final pen = await tester.createGesture(kind: PointerDeviceKind.stylus);
      await pen.down(const Offset(300, 200), timeStamp: Duration.zero);
      await _touch(tester, 2, at: 2000);
      await pen.up(timeStamp: const Duration(milliseconds: 3000));
      await _touch(tester, 2, at: 3200);
      expect(touches, isEmpty);

      await _touch(tester, 2, at: 4000);
      expect(touches, [QuickTouch.twoFingerTap]);
    });

    testWidgets('a two-finger tap waits for a second only when two taps do '
        'something', (tester) async {
      final touches = <QuickTouch>[];
      await _pumpScroller(
        tester,
        panWithOneFinger: false,
        quickTouches: const {
          QuickTouch.twoFingerTap,
          QuickTouch.twoFingerDoubleTap,
        },
        onQuickTouch: touches.add,
      );

      await _touch(tester, 2, at: 0);
      expect(touches, isEmpty);
      await tester.pump(const Duration(milliseconds: 100));
      await _touch(tester, 2, at: 200);
      expect(touches, [QuickTouch.twoFingerDoubleTap]);

      await tester.pump(const Duration(seconds: 1));
      await _touch(tester, 2, at: 2000);
      await tester.pump(QuickTouchDetector.doubleTapGap);
      expect(touches, [QuickTouch.twoFingerDoubleTap, QuickTouch.twoFingerTap]);

      // A tap followed by a scroll is still a tap.
      await _touch(tester, 2, at: 4000);
      await tester.pump(const Duration(milliseconds: 100));
      await _touch(tester, 2, at: 4200, moveBy: const Offset(0, -100));
      expect(touches.last, QuickTouch.twoFingerTap);
      expect(touches, hasLength(3));
    });

    testWidgets('three fingers swipe without moving the pages', (tester) async {
      final touches = <QuickTouch>[];
      await _pumpScroller(
        tester,
        panWithOneFinger: false,
        quickTouches: const {
          QuickTouch.threeFingerSwipeLeft,
          QuickTouch.threeFingerSwipeUp,
        },
        onQuickTouch: touches.add,
      );

      await _touch(tester, 3, at: 0, moveBy: const Offset(-150, 10));
      await _touch(tester, 3, at: 1000, moveBy: const Offset(5, -150));
      await _touch(tester, 3, at: 2000, moveBy: const Offset(150, 0));
      expect(touches, [
        QuickTouch.threeFingerSwipeLeft,
        QuickTouch.threeFingerSwipeUp,
      ]);
      expect(_page(tester, 0).top, 16);
    });

    testWidgets('a finger held still does something only while fingers '
        'scroll', (tester) async {
      final touches = <QuickTouch>[];
      var holdsFingers = false;
      Future<void> hold() async {
        final finger = await tester.startGesture(const Offset(200, 400));
        await tester.pump(const Duration(milliseconds: 700));
        await finger.up();
        await tester.pump();
      }

      await _pumpScroller(
        tester,
        quickTouches: const {QuickTouch.fingerHold},
        onQuickTouch: touches.add,
        holdsFingers: () => holdsFingers,
      );
      await hold();
      expect(touches, [QuickTouch.fingerHold]);

      // On a selection the finger drags it.
      holdsFingers = true;
      await hold();
      holdsFingers = false;
      // Fingers that draw.
      await _pumpScroller(
        tester,
        panWithOneFinger: false,
        quickTouches: const {QuickTouch.fingerHold},
        onQuickTouch: touches.add,
      );
      await hold();
      expect(touches, hasLength(1));
    });
  });

  testWidgets('shows a part of a page with as little scrolling as it takes', (
    tester,
  ) async {
    final key = await _pumpScroller(tester);
    final state = key.currentState!;
    // The second page starts at 544 of the view's 800.
    Future<Offset> after(int index, Rect part) async {
      state.reveal(index, part);
      await tester.pump();
      return _page(tester, index).topLeft;
    }

    final second = _page(tester, 1).topLeft;
    expect(state.partInView(1)!.bottom, closeTo((800 - 544) / 520, 0.01));
    expect(state.partInView(4), isNull);
    expect(await after(1, const Rect.fromLTWH(0.2, 0.1, 0.2, 0.1)), second);

    // Further down, to the bottom of the view with some room under it.
    const low = Rect.fromLTWH(0.2, 0.7, 0.2, 0.1);
    await after(1, low);
    final page = _page(tester, 1);
    expect(page.top + 0.8 * page.height, closeTo(800 - 24, 0.01));
    // And back up, to the top.
    await after(0, const Rect.fromLTWH(0.2, 0.1, 0.2, 0.1));
    final first = _page(tester, 0);
    expect(first.top + 0.1 * first.height, closeTo(24, 0.01));

    // Something bigger than the view shows from its start.
    await after(2, const Rect.fromLTWH(0, 0.2, 1, 2.5));
    final third = _page(tester, 2);
    expect(third.top + 0.2 * third.height, closeTo(24, 0.01));
    // Nothing there.
    state
      ..reveal(-1, low)
      ..reveal(99, low);
    await tester.pump();
    expect(_page(tester, 2), third);
  });

  testWidgets('shows a word well in view, and stays if it is already', (
    tester,
  ) async {
    int? current;
    final key = await _pumpScroller(
      tester,
      coveredTop: 100,
      onCurrentPageChanged: (index) => current = index,
    );
    final state = key.currentState!;

    /// Shows the word at [share] of page [index]'s height, and returns where
    /// its top is then.
    Future<double> after(int index, double share) async {
      state.showPart(index, Rect.fromLTWH(0.2, share, 0.1, 0.01));
      await tester.pump();
      final page = _page(tester, index);
      return page.top + share * page.height;
    }

    // A third of the way down what's left of the view under the bar.
    const wanted = 100 + 700 / 3;
    expect(await after(4, 0.1), closeTo(wanted, 5));
    expect(current, 4);
    // It's in view: nothing moves.
    final page = _page(tester, 4);
    await after(4, 0.6);
    await after(4, 0);
    expect(_page(tester, 4), page);
    // Too low, where the tools may be, and then under the bar.
    expect(page.top + 0.9 * page.height, lessThan(800));
    expect(await after(4, 0.9), closeTo(wanted, 5));
    expect(_page(tester, 4).top + 0.5 * page.height, greaterThan(50));
    expect(await after(4, 0.5), closeTo(wanted, 5));

    // The first lines of the first page can't go that far down, but aren't
    // under the bar.
    expect(await after(0, 0.02), closeTo(100 + 16 + 0.02 * 520, 5));
    // Nor the last ones of the last page.
    expect(await after(9, 0.95), greaterThan(wanted));
    expect(await after(9, 0.95), lessThan(800));

    // Something longer than the view shows from its start.
    state.showPart(3, const Rect.fromLTWH(0, 0.2, 1, 2.5));
    await tester.pump();
    final third = _page(tester, 3);
    expect(third.top + 0.2 * third.height, closeTo(100 + 24, 0.01));
    // Nothing there.
    state
      ..showPart(-1, const Rect.fromLTWH(0, 0, 1, 1))
      ..showPart(99, const Rect.fromLTWH(0, 0, 1, 1));
    await tester.pump();
    expect(_page(tester, 3), third);
  });

  testWidgets('shows a word across a page zoomed in', (tester) async {
    final key = await _pumpScroller(tester);
    final middle = tester.getCenter(find.byType(PageScroller));
    final fingers = [
      await tester.startGesture(middle - const Offset(40, 0)),
      await tester.startGesture(middle + const Offset(40, 0)),
    ];
    await fingers.first.moveBy(const Offset(-60, 0));
    await fingers.last.moveBy(const Offset(60, 0));
    for (final finger in fingers) {
      await finger.up();
    }
    await tester.pumpAndSettle();
    final wide = _page(tester, 0).width;
    expect(wide, greaterThan(800));

    for (final left in [0.45, 0.8]) {
      key.currentState!.showPart(2, Rect.fromLTWH(left, 0.5, 0.05, 0.01));
      await tester.pump();
      final page = _page(tester, 2);
      expect(page.width, closeTo(wide, 0.01));
      expect(page.left + left * wide, inInclusiveRange(24, 376));
      expect(page.left + (left + 0.05) * wide, inInclusiveRange(24, 376));
    }
  });

  testWidgets('a bar over the top leaves the pages where they are, and can be '
      'scrolled clear of', (tester) async {
    final key = await _pumpScroller(tester);
    Future<void> cover(double height) =>
        _pumpScroller(tester, shown: key, coveredTop: height);
    final first = _page(tester, 0);
    expect(first.top, 16);

    await cover(120);
    expect(_page(tester, 0), first);
    key.currentState!.scrollBy(-500);
    await tester.pump();
    expect(_page(tester, 0).top, 120 + 16);
    // It shows a page's top below the bar too.
    key.currentState!.showPage(3);
    await tester.pump();
    expect(_page(tester, 3).top, closeTo(120 + 16, 0.01));
    key.currentState!.showPage(0);
    await tester.pump();

    // Once it's gone, there's no empty strip.
    await cover(0);
    expect(_page(tester, 0), first);
    key.currentState!.showPage(3);
    await tester.pump();
    final third = _page(tester, 3);
    await cover(120);
    await cover(0);
    expect(_page(tester, 3), third);
  });

  testWidgets('a lone page is in the middle of what a bar leaves', (
    tester,
  ) async {
    final key = await _pumpScroller(tester, aspectRatios: const [1]);
    expect(_page(tester, 0).center.dy, closeTo(400, 0.01));
    await _pumpScroller(
      tester,
      shown: key,
      aspectRatios: const [1],
      coveredTop: 100,
    );
    expect(_page(tester, 0).center.dy, closeTo(450, 0.01));
  });

  testWidgets('scrolls by a distance, as far as the pages go', (tester) async {
    final key = await _pumpScroller(tester);
    final before = _page(tester, 0);
    key.currentState!.scrollBy(-50);
    await tester.pump();
    expect(_page(tester, 0), before);
    key.currentState!.scrollBy(120);
    await tester.pump();
    expect(_page(tester, 0), before.translate(0, -120));
    key.currentState!.scrollBy(1e9);
    await tester.pump();
    expect(_page(tester, 9).bottom, closeTo(800 - 16, 0.01));
  });

  testWidgets('a pen that writes elsewhere makes fingers here a hand', (
    tester,
  ) async {
    final pens = PenWatch();
    final touches = <QuickTouch>[];
    final key = await _pumpScroller(
      tester,
      pens: pens,
      quickTouches: const {QuickTouch.twoFingerTap},
      onQuickTouch: touches.add,
    );
    final before = _page(tester, 0);
    PointerDownEvent pen(int at) => PointerDownEvent(
      pointer: 900,
      kind: PointerDeviceKind.stylus,
      timeStamp: Duration(milliseconds: at),
    );
    pens.follow(pen(1000));
    await _touch(tester, 1, at: 1100, moveBy: const Offset(0, -200));
    await _touch(tester, 2, at: 1300);
    expect(_page(tester, 0), before);
    pens.follow(
      const PointerUpEvent(
        pointer: 900,
        kind: PointerDeviceKind.stylus,
        timeStamp: Duration(milliseconds: 1500),
      ),
    );
    await _touch(tester, 2, at: 1700);
    expect(touches, isEmpty);

    await _touch(tester, 2, at: 2600);
    expect(touches, [QuickTouch.twoFingerTap]);
    await _touch(tester, 1, at: 4000, moveBy: const Offset(0, -200));
    expect(_page(tester, 0).top, lessThan(before.top - 100));

    // Also one that lands while they move.
    await tester.pumpAndSettle();
    key.currentState!.showPage(1);
    await tester.pump();
    final finger = await tester.startGesture(const Offset(200, 400));
    await finger.moveBy(const Offset(0, -60));
    await tester.pump();
    final there = _page(tester, 1);
    pens.follow(pen(9000));
    await finger.moveBy(const Offset(0, -60));
    await finger.up();
    await tester.pumpAndSettle();
    expect(_page(tester, 1), there);
  });

  testWidgets('what lies over the pages moves along with them', (tester) async {
    final places = <Rect?>[];
    final key = await _pumpScroller(
      tester,
      overlayBuilder: (context, view, pageRect) {
        expect(view, const Size(400, 800));
        expect(pageRect(-1), isNull);
        expect(pageRect(10), isNull);
        places.add(pageRect(1));
        return const SizedBox.shrink();
      },
    );
    expect(places.last, _page(tester, 1));
    key.currentState!.showPage(1);
    await tester.pump();
    expect(places.last, _page(tester, 1));
    expect(places.last!.top, 16);
    // Touches beside it still reach the pages.
    await tester.dragFrom(const Offset(200, 400), const Offset(0, -100));
    await tester.pump();
    expect(places.last!.top, lessThan(-50));
    expect(places.last, _page(tester, 1));
    await tester.pumpAndSettle();
  });

  testWidgets('the wheel zooms with Ctrl held', (tester) async {
    final key = await _pumpScroller(tester);
    final mouse = TestPointer(1, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(mouse.hover(const Offset(200, 400)));

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendEventToBinding(mouse.scroll(const Offset(0, -100)));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();

    expect(key.currentState!.zoom, greaterThan(1));
  });
}
