import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/side_scroll.dart';

void main() {
  final edges = GlobalKey();

  /// Shows [count] black boxes, 60 points wide each, where there's room for
  /// 200.
  Future<void> show(WidgetTester tester, int count) async {
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 200,
            height: 20,
            child: RepaintBoundary(
              key: edges,
              child: SideScroll(
                children: [
                  for (var i = 0; i < count; i++)
                    const SizedBox(
                      width: 60,
                      height: 20,
                      child: ColoredBox(color: Color(0xFF000000)),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  /// How solid the boxes are at the left and right edges, from 0 to 255.
  Future<(int, int)> solid(WidgetTester tester) async {
    final boundary =
        edges.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final bytes = await tester.runAsync(() async {
      final image = await boundary.toImage();
      final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
      image.dispose();
      return bytes!;
    });
    int alpha(int x) => bytes!.getUint8((10 * 200 + x) * 4 + 3);
    return (alpha(2), alpha(197));
  }

  testWidgets('fades out at the edges with more past them', (tester) async {
    await show(tester, 5);
    final (left, right) = await solid(tester);
    expect(left, 255);
    expect(right, lessThan(60));

    await tester.drag(find.byType(SideScroll), const Offset(-50, 0));
    await tester.pumpAndSettle();
    final (leftBetween, rightBetween) = await solid(tester);
    expect(leftBetween, lessThan(60));
    expect(rightBetween, lessThan(60));

    await tester.drag(find.byType(SideScroll), const Offset(-200, 0));
    await tester.pumpAndSettle();
    final (leftAtEnd, rightAtEnd) = await solid(tester);
    expect(leftAtEnd, lessThan(60));
    expect(rightAtEnd, 255);
  });

  testWidgets("doesn't fade where everything fits", (tester) async {
    await show(tester, 3);

    final (left, _) = await solid(tester);
    expect(left, 255);
    expect(tester.getSize(find.byType(SideScroll)).width, 200);
  });

  for (final axis in Axis.values) {
    testWidgets('one just added comes into view, along the ${axis.name} axis', (
      tester,
    ) async {
      final isColumn = axis == Axis.vertical;
      Future<void> showAlong(List<String> boxes) async {
        await tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: isColumn ? 20 : 200,
                height: isColumn ? 200 : 20,
                child: SideScroll(
                  axis: axis,
                  showsNew: true,
                  children: [
                    for (final box in boxes)
                      SizedBox(
                        key: ValueKey(box),
                        width: isColumn ? 20 : 60,
                        height: isColumn ? 60 : 20,
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
      }

      double at(String box) {
        final corner = tester.getTopLeft(find.byKey(ValueKey(box)));
        return isColumn ? corner.dy : corner.dx;
      }

      await showAlong(['a', 'b', 'c']);
      expect(find.byType(ShaderMask), findsNothing);
      await showAlong(['a', 'b', 'c', 'd', 'e']);
      // Two at once: from the beginning.
      expect(at('a'), 0);
      expect(find.byType(ShaderMask), findsOneWidget);

      await showAlong(['a', 'b', 'c', 'd', 'e', 'f']);
      expect(at('f'), 140);
      // Clear of the fade, as there's more after it.
      await showAlong(['a', 'b', 'c', 'd', 'e', 'x', 'f']);
      expect(at('x'), inInclusiveRange(28, 200 - 60 - 28));
      await showAlong(['a', 'y', 'b', 'c', 'd', 'e', 'x', 'f']);
      expect(at('y'), inInclusiveRange(28, 200 - 60 - 28));

      // Taking one away moves nothing.
      final before = at('b');
      await showAlong(['a', 'y', 'b', 'c', 'd', 'e', 'x']);
      expect(at('b'), before);
    });
  }

  testWidgets('the current one is in view from the start, and when it is '
      'another', (tester) async {
    Future<void> showCurrent(String current) => tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 200,
            height: 20,
            child: SideScroll(
              current: ValueKey(current),
              children: [
                for (final box in ['a', 'b', 'c', 'd', 'e', 'f'])
                  SizedBox(key: ValueKey(box), width: 60, height: 20),
              ],
            ),
          ),
        ),
      ),
    );
    double at(String box) => tester.getTopLeft(find.byKey(ValueKey(box))).dx;

    // At once, without sliding there.
    await showCurrent('f');
    await tester.pump();
    expect(at('f'), 140);
    expect(tester.hasRunningAnimations, isFalse);

    await showCurrent('b');
    await tester.pumpAndSettle();
    expect(at('b'), inInclusiveRange(28, 200 - 60 - 28));

    // Slid away by hand, it stays there until another one is current.
    await tester.drag(find.byType(SideScroll), const Offset(-200, 0));
    await tester.pumpAndSettle();
    expect(at('b'), lessThan(0));
    await showCurrent('b');
    await tester.pumpAndSettle();
    expect(at('b'), lessThan(0));

    // One that isn't there changes nothing.
    final before = at('f');
    await showCurrent('z');
    await tester.pumpAndSettle();
    expect(at('f'), before);
  });
}
