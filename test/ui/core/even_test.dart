import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/even.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<void> show(
    WidgetTester tester,
    Widget child, {
    double width = 300,
    TextDirection direction = TextDirection.ltr,
  }) => tester.pumpWidget(
    Directionality(
      textDirection: direction,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(width: width, child: child),
      ),
    ),
  );

  Widget box(int i, {double width = 40, double height = 40}) =>
      SizedBox(key: ValueKey(i), width: width, height: height);
  Rect place(WidgetTester tester, int i) =>
      tester.getRect(find.byKey(ValueKey(i)));

  group('two side by side', () {
    // A child that would like to be as wide as its words.
    Widget words(int i, double width) => ConstrainedBox(
      key: ValueKey(i),
      constraints: BoxConstraints(minWidth: width, minHeight: 40),
    );

    testWidgets('share the width in equal halves, edge to edge', (
      tester,
    ) async {
      await show(tester, EvenRow(children: [words(0, 60), words(1, 140)]));
      expect(place(tester, 0), const Rect.fromLTWH(0, 0, 146, 40));
      expect(place(tester, 1), const Rect.fromLTWH(154, 0, 146, 40));
    });

    testWidgets('go under each other when one needs more than its half', (
      tester,
    ) async {
      await show(tester, EvenRow(children: [words(0, 60), words(1, 160)]));
      expect(place(tester, 0), const Rect.fromLTWH(0, 0, 300, 40));
      expect(place(tester, 1), const Rect.fromLTWH(0, 48, 300, 40));
      expect(tester.getSize(find.byType(EvenRow)), const Size(300, 88));
    });

    testWidgets('are further apart under each other when they are fields', (
      tester,
    ) async {
      await show(
        tester,
        EvenRow.fields(children: [words(0, 60), words(1, 144)]),
      );
      expect(place(tester, 0), const Rect.fromLTWH(0, 0, 144, 40));
      expect(place(tester, 1), const Rect.fromLTWH(156, 0, 144, 40));
      await show(
        tester,
        EvenRow.fields(children: [words(0, 60), words(1, 145)]),
      );
      expect(place(tester, 0), const Rect.fromLTWH(0, 0, 300, 40));
      expect(place(tester, 1), const Rect.fromLTWH(0, 56, 300, 40));
    });

    testWidgets('start at the right where people read from there', (
      tester,
    ) async {
      await show(
        tester,
        EvenRow(children: [words(0, 60), words(1, 60)]),
        direction: TextDirection.rtl,
      );
      expect(place(tester, 0).right, 300);
      expect(place(tester, 1).left, 0);
    });

    testWidgets('fill it alone, when the other is left out', (tester) async {
      await show(tester, EvenRow(children: [words(0, 60)]));
      expect(place(tester, 0), const Rect.fromLTWH(0, 0, 300, 40));
      await show(tester, const EvenRow(children: []));
      expect(tester.getSize(find.byType(EvenRow)).height, 0);
    });
  });

  group('many of one size', () {
    testWidgets('are spread from edge to edge, in rows of as many', (
      tester,
    ) async {
      // Six fit in a row, so eight are two rows of four.
      await show(
        tester,
        EvenWrap(children: [for (var i = 0; i < 8; i++) box(i)]),
      );
      for (final row in [0, 4]) {
        expect(place(tester, row).left, 0);
        expect(place(tester, row + 3).right, 300);
        expect(place(tester, row).top, row == 0 ? 0 : 48);
      }
      final gap = place(tester, 1).left - place(tester, 0).right;
      for (var i = 1; i < 4; i++) {
        expect(
          place(tester, i).left - place(tester, i - 1).right,
          moreOrLessEquals(gap),
        );
        expect(place(tester, i + 4).left, place(tester, i).left);
      }
    });

    testWidgets('keep to the columns above in the last row', (tester) async {
      await show(
        tester,
        EvenWrap(children: [for (var i = 0; i < 7; i++) box(i)]),
      );
      expect(place(tester, 3).right, 300);
      expect(place(tester, 4).left, 0);
      expect(place(tester, 6).left, place(tester, 2).left);
      expect(place(tester, 6).top, 48);
    });

    testWidgets('stay together when they are few', (tester) async {
      await show(tester, EvenWrap(children: [box(0), box(1), box(2)]));
      expect(place(tester, 1).left, 48);
      expect(place(tester, 2).left, 96);
    });

    testWidgets('line up under others, however many there are', (tester) async {
      Future<List<double>> columns(int count) async {
        await show(
          tester,
          EvenWrap(
            fullRows: true,
            children: [for (var i = 0; i < count; i++) box(i)],
          ),
        );
        return [for (var i = 0; i < 3; i++) place(tester, i).left];
      }

      final many = await columns(11);
      expect(await columns(3), many);
    });

    testWidgets('are never wider than the room there is', (tester) async {
      await show(
        tester,
        EvenWrap(children: [box(0, width: 90), box(1, width: 90)]),
        width: 60,
      );
      expect(place(tester, 0), const Rect.fromLTWH(0, 0, 60, 40));
      expect(place(tester, 1), const Rect.fromLTWH(0, 48, 60, 40));
    });

    testWidgets('can be in a dialog, which asks how big they would be', (
      tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: AlertDialog(
            content: EvenWrap(children: [for (var i = 0; i < 8; i++) box(i)]),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      final wrap = tester.getRect(find.byType(EvenWrap));
      expect(place(tester, 0).left, wrap.left);
    });
  });

  testWidgets('what they hold takes taps where it shows', (tester) async {
    final tapped = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: EvenRow(
            children: [
              for (final name in ['One', 'Two'])
                TextButton(
                  onPressed: () => tapped.add(name),
                  child: Text(name),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('Two'));
    await tester.tapAt(
      tester.getRect(find.widgetWithText(TextButton, 'One')).centerLeft +
          const Offset(4, 0),
    );
    expect(tapped, ['Two', 'One']);
  });
}
