import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/window_place.dart';
import 'package:lockin_z/ui/core/floating_window.dart';
import 'package:material_ui/material_ui.dart';

const _smallest = Size(200, 160);

void main() {
  late WindowPlace place;
  late int placed;
  late int tapsUnder;

  Future<void> pump(
    WidgetTester tester, {
    Size screen = const Size(400, 800),
    WindowPlace start = const WindowPlace(width: 240, height: 300),
    double keyboard = 0,
  }) async {
    tester.view
      ..physicalSize = screen
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    place = start;
    placed = tapsUnder = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: Padding(
          padding: EdgeInsets.only(bottom: keyboard),
          child: StatefulBuilder(
            builder: (context, setState) => Stack(
              children: [
                Positioned.fill(
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: () => tapsUnder++,
                  ),
                ),
                Positioned.fill(
                  child: FloatingWindow(
                    name: 'test',
                    place: place,
                    onPlaced: (value) => setState(() {
                      place = value;
                      placed++;
                    }),
                    smallest: _smallest,
                    end: [
                      IconButton(
                        tooltip: 'Close',
                        icon: const Icon(Icons.close),
                        onPressed: () {},
                      ),
                    ],
                    child: const Center(child: Text('Inside')),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Rect window(WidgetTester tester) => tester.getRect(
    find.descendant(
      of: find.byType(FloatingWindow),
      matching: find.byWidgetPredicate(
        (widget) => widget is Material && widget.elevation == 6,
      ),
    ),
  );
  final grip = find.byTooltip('Drag to move the test');
  final corner = find.byTooltip('Drag to make the test bigger or smaller');

  testWidgets('goes where it is dragged, and stays there', (tester) async {
    await pump(tester);
    final before = window(tester);
    expect(before.size, const Size(240, 300));
    // As far from the edge as it may go.
    expect(before.right, 400 - FloatingWindow.margin);

    await tester.drag(grip, const Offset(-60, -100));
    await tester.pump();
    expect(
      window(tester),
      rectMoreOrLessEquals(before.shift(const Offset(-60, -100))),
    );
    expect(placed, 1);
    expect(place.width, 240);
    expect(place.height, 300);
  });

  testWidgets('never leaves the screen, and waits at the edge for the finger', (
    tester,
  ) async {
    await pump(tester);
    final hand = await tester.startGesture(tester.getCenter(grip));
    // The first move only tells that it's a drag.
    await hand.moveBy(const Offset(-30, 0));
    await hand.moveBy(const Offset(-900, -900));
    await tester.pump();
    expect(
      window(tester).topLeft,
      const Offset(FloatingWindow.margin, FloatingWindow.margin),
    );
    // Most of the way back, the finger still isn't where it left the window.
    await hand.moveBy(const Offset(400, 400));
    await tester.pump();
    expect(window(tester).left, FloatingWindow.margin);
    await hand.up();
    await tester.pump();
    expect(place.x, 0);
    expect(place.y, 0);
  });

  testWidgets('its corner makes it bigger and smaller, within reason', (
    tester,
  ) async {
    await pump(
      tester,
      start: const WindowPlace(x: 0, y: 0, width: 240, height: 300),
    );
    final before = window(tester);
    await tester.drag(corner, const Offset(50, 80));
    await tester.pump();
    var now = window(tester);
    expect(now.topLeft, before.topLeft);
    expect(now.size, const Size(290, 380));
    expect((place.width, place.height), (290, 380));

    await tester.drag(corner, const Offset(-900, -900));
    await tester.pump();
    now = window(tester);
    expect(now.topLeft, before.topLeft);
    expect(now.size, _smallest);

    await tester.drag(corner, const Offset(2000, 2000));
    await tester.pump();
    expect(
      window(tester),
      const Rect.fromLTRB(
        FloatingWindow.margin,
        FloatingWindow.margin,
        400 - FloatingWindow.margin,
        800 - FloatingWindow.margin,
      ),
    );
  });

  testWidgets('fits where there is little room, and gets its size back', (
    tester,
  ) async {
    const start = WindowPlace(x: 0.5, y: 0.5, width: 300, height: 500);
    await pump(tester, start: start, keyboard: 500);
    // Above the keyboard.
    expect(window(tester).height, 300 - 2 * FloatingWindow.margin);
    expect(window(tester).bottom, 300 - FloatingWindow.margin);
    // Even where there's less than it needs.
    await pump(tester, screen: const Size(150, 120), start: start);
    expect(tester.takeException(), isNull);
    expect(window(tester).size, const Size(134, 104));

    // Moved there, it's still as big as it was once there's room.
    await pump(tester, start: start, keyboard: 500);
    await tester.drag(grip, const Offset(30, 0));
    await tester.pump();
    expect((place.width, place.height), (300, 500));
  });

  testWidgets('takes its own touches, and leaves the rest', (tester) async {
    await pump(tester);
    await tester.tapAt(window(tester).center.translate(0, 60));
    await tester.tap(find.byTooltip('Close'));
    expect(tapsUnder, 0);
    await tester.tapAt(const Offset(20, 20));
    expect(tapsUnder, 1);
  });

  test('a damaged place falls back to where it starts', () {
    const or = WindowPlace(width: 240, height: 300);
    for (final json in [
      null,
      'here',
      const <String, Object?>{},
      {'x': 'left', 'y': null, 'width': true, 'height': []},
    ]) {
      expect(WindowPlace.fromJson(json, or: or), or);
    }
    expect(
      WindowPlace.fromJson({
        'x': -4,
        'y': 1e300,
        'width': 1e300,
        'height': -1,
      }, or: or),
      const WindowPlace(
        x: 0,
        y: 1,
        width: WindowPlace.longest,
        height: WindowPlace.shortest,
      ),
    );
    const placed = WindowPlace(x: 0.25, y: 0.5, width: 321, height: 456);
    expect(WindowPlace.fromJson(placed.toJson(), or: or), placed);
  });
}
