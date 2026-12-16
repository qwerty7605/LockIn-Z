import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:lockin_z/ui/editor/widgets/page_scroller.dart';
import 'package:material_ui/material_ui.dart';

/// Pages are 368 wide in a 400 x 800 view, with 16 of margin, so each is
/// about 520 tall, 536 with the gap.
Future<GlobalKey<PageScrollerState>> _pumpScroller(
  WidgetTester tester, {
  bool panWithOneFinger = true,
  ValueChanged<int>? onCurrentPageChanged,
}) async {
  tester.view
    ..physicalSize = const Size(400, 800)
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  final key = GlobalKey<PageScrollerState>();
  await tester.pumpWidget(
    Directionality(
      textDirection: TextDirection.ltr,
      child: PageScroller(
        key: key,
        pageCount: 10,
        pageKey: ValueKey<int>.new,
        panWithOneFinger: panWithOneFinger,
        onCurrentPageChanged: onCurrentPageChanged,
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

void main() {
  test('pages keep A4 proportions', () {
    expect(PageCanvas.aspectRatio, closeTo(210 / 297, 0.001));
  });

  testWidgets('pages fill the width, and only those in view are built', (
    tester,
  ) async {
    await _pumpScroller(tester);

    final first = _page(tester, 0);
    expect(first.topLeft, const Offset(16, 16));
    expect(first.width, 368);
    expect(first.width / first.height, closeTo(PageCanvas.aspectRatio, 1e-6));
    expect(_page(tester, 1).top, closeTo(first.bottom + 16, 1e-6));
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
