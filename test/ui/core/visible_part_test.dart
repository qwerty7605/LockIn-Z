import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/visible_part.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  /// The part in view of a box of 100 by 100, [around] which are other
  /// widgets.
  Future<Rect> partIn(
    WidgetTester tester,
    Widget Function(Widget box) around,
  ) async {
    tester.view
      ..physicalSize = const Size(600, 400)
      ..devicePixelRatio = 2;
    addTearDown(tester.view.reset);
    final key = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: around(SizedBox(key: key, width: 100, height: 100)),
      ),
    );
    return visiblePartOf(key.currentContext!.findRenderObject()! as RenderBox);
  }

  Widget at(double left, double top, Widget child) => Stack(
    clipBehavior: Clip.none,
    children: [Positioned(left: left, top: top, child: child)],
  );

  testWidgets('is all of it when nothing cuts it off', (tester) async {
    expect(
      await partIn(tester, (box) => at(20, 30, box)),
      const Rect.fromLTWH(0, 0, 100, 100),
    );
  });

  testWidgets('leaves out what is off the screen', (tester) async {
    // The screen is 300 by 200.
    expect(
      await partIn(tester, (box) => at(240, -30, box)),
      const Rect.fromLTRB(0, 30, 60, 100),
    );
    expect((await partIn(tester, (box) => at(310, 0, box))).isEmpty, isTrue);
  });

  testWidgets('leaves out what a box around it cuts off', (tester) async {
    expect(
      await partIn(
        tester,
        (box) => at(
          50,
          50,
          ClipRect(
            child: SizedBox(width: 60, height: 80, child: at(-10, 20, box)),
          ),
        ),
      ),
      const Rect.fromLTRB(10, 0, 70, 60),
    );
  });

  testWidgets('is in its own size when shown bigger', (tester) async {
    expect(
      await partIn(
        tester,
        (box) => at(
          0,
          0,
          Transform.scale(scale: 4, alignment: Alignment.topLeft, child: box),
        ),
      ),
      const Rect.fromLTRB(0, 0, 75, 50),
    );
  });
}
