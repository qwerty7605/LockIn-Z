import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/core/weekday_choice.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  Future<Set<int>> show(
    WidgetTester tester, {
    double width = 280,
    double words = 1,
    Set<int> start = const {1, 3},
  }) async {
    final picked = {...start};
    await tester.pumpWidget(
      MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(words)),
          child: child!,
        ),
        home: Scaffold(
          body: Center(
            child: SizedBox(
              width: width,
              child: StatefulBuilder(
                builder: (context, setState) => WeekdayChoice(
                  picked: {...picked},
                  onChanged: (day, on) =>
                      setState(() => on ? picked.add(day) : picked.remove(day)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    return picked;
  }

  List<Rect> rounds(WidgetTester tester) => [
    for (final element in find.byType(DecoratedBox).evaluate())
      if ((element.widget as DecoratedBox).decoration case BoxDecoration(
        shape: BoxShape.circle,
      ))
        tester.getRect(find.byWidget(element.widget)),
  ];

  testWidgets('all seven fit one row, the same size, on a narrow phone', (
    tester,
  ) async {
    await show(tester);
    final days = rounds(tester);
    expect(days, hasLength(7));
    expect({for (final day in days) day.size}, hasLength(1));
    expect({for (final day in days) day.top}, hasLength(1));
    final row = tester.getRect(find.byType(WeekdayChoice));
    expect(
      days.first.left - row.left,
      moreOrLessEquals(row.right - days.last.right, epsilon: 0.01),
    );
  });

  testWidgets('big words get smaller by as much in every round', (
    tester,
  ) async {
    await show(tester, words: 2);
    final names = [
      for (final name in ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'])
        tester.getRect(find.text(name)),
    ];
    expect(
      {for (final name in names) name.height.toStringAsFixed(2)},
      [names.first.height.toStringAsFixed(2)],
    );
    // Each in the middle of its round.
    final days = rounds(tester);
    for (final (i, name) in names.indexed) {
      expect((name.center - days[i].center).distance, lessThan(0.01));
      expect(name.width, lessThan(days[i].width));
    }
  });

  testWidgets('a tap picks a day or leaves it out, and no size changes', (
    tester,
  ) async {
    final picked = await show(tester);
    final before = rounds(tester);
    await tester.tap(find.text('Tue'));
    await tester.pump();
    expect(picked, {1, 2, 3});
    await tester.tap(find.text('Mon'));
    await tester.pump();
    expect(picked, {2, 3});
    expect(rounds(tester), before);
  });

  testWidgets('starts on the day the phone has weeks start on', (tester) async {
    await show(tester);
    // English in the United States starts on Sunday.
    final names = [
      for (final text in tester.widgetList<Text>(find.byType(Text))) text.data,
    ];
    expect(names, ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat']);
  });

  testWidgets('says the whole name, and whether it is picked', (tester) async {
    final handle = tester.ensureSemantics();
    await show(tester);
    expect(
      tester.getSemantics(find.bySemanticsLabel('Monday')),
      matchesSemantics(
        label: 'Monday',
        isButton: true,
        hasSelectedState: true,
        isSelected: true,
        hasTapAction: true,
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Tuesday')),
      matchesSemantics(
        label: 'Tuesday',
        isButton: true,
        hasSelectedState: true,
        hasTapAction: true,
      ),
    );
    handle.dispose();
  });
}
