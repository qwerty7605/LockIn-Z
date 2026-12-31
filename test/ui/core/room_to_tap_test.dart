import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/even.dart';
import 'package:lockin_z/ui/core/room_to_tap.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  late List<int> tapped;

  /// Shows circles of [size] in a sheet's [width].
  Future<void> show(
    WidgetTester tester, {
    required int count,
    required double width,
    double size = 36,
    double spacing = 12,
  }) async {
    tapped = [];
    await tester.pumpWidget(
      MaterialApp(
        home: Material(
          child: Align(
            alignment: Alignment.topLeft,
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: SizedBox(
                width: width,
                child: EvenWrap(
                  spacing: spacing,
                  runSpacing: 0,
                  children: [
                    for (var i = 0; i < count; i++)
                      RoomToTap(
                        key: ValueKey(i),
                        width: size,
                        onTap: () => tapped.add(i),
                        child: SizedBox.square(key: Key('$i'), dimension: size),
                      ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Rect circle(WidgetTester tester, int i) =>
      tester.getRect(find.byKey(Key('$i')));
  Rect room(WidgetTester tester, int i) =>
      tester.getRect(find.byKey(ValueKey(i)));

  testWidgets('circles look as they did, from edge to edge, with room around '
      'each', (tester) async {
    await show(tester, count: 12, width: 312);
    expect(circle(tester, 0).left, 24);
    expect(circle(tester, 5).right, moreOrLessEquals(24 + 312));
    for (var i = 0; i < 12; i++) {
      expect(circle(tester, i).size, const Size(36, 36));
      expect(room(tester, i).center, circle(tester, i).center);
      expect(room(tester, i).size, const Size(48, 48));
    }
    // Beside the circle counts too, above and below it as well.
    final third = circle(tester, 2);
    await tester.tapAt(third.centerRight + const Offset(5, 0));
    await tester.tapAt(third.centerLeft - const Offset(5, 0));
    await tester.tapAt(third.topCenter - const Offset(0, 5));
    await tester.tapAt(third.bottomCenter + const Offset(0, 5));
    expect(tapped, [2, 2, 2, 2]);
  });

  testWidgets('those close to each other share what is between them', (
    tester,
  ) async {
    // 27 is left over for the eight places between nine of them.
    await show(tester, count: 9, width: 351, spacing: 0);
    for (var i = 0; i < 9; i++) {
      expect(room(tester, i).width, moreOrLessEquals(36 + 27 / 8));
      expect(room(tester, i).height, 48);
    }
    for (var i = 1; i < 9; i++) {
      expect(
        room(tester, i).left,
        moreOrLessEquals(room(tester, i - 1).right, epsilon: 0.001),
      );
    }
    final edge = room(tester, 3).right;
    await tester.tapAt(Offset(edge - 0.5, room(tester, 3).top + 1));
    await tester.tapAt(Offset(edge + 0.5, room(tester, 3).bottom - 1));
    expect(tapped, [3, 4]);
  });
}
