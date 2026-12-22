import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/quick_touches.dart';
import 'package:lockin_z/ui/editor/widgets/page_scroller.dart';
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
}) async {
  tester.view
    ..physicalSize = view
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final key = GlobalKey<PageScrollerState>();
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
  // pages that fit the width can't go. Frames come every 16 ms, as on a
  // phone.
  const frame = Duration(milliseconds: 16);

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
