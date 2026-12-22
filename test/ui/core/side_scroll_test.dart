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
}
