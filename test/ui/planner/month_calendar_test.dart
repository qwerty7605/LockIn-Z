import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/app_look.dart';
import 'package:lockin_z/ui/core/themes/app_theme.dart';
import 'package:lockin_z/ui/planner/widgets/month_calendar.dart';
import 'package:material_ui/material_ui.dart';

/// Shows [month] with something on every day, and no class on any.
Future<List<DateTime>> _pump(
  WidgetTester tester,
  DateTime month, {
  Brightness brightness = Brightness.light,
}) async {
  final picked = <DateTime>[];
  await tester.pumpWidget(
    MaterialApp(
      theme: AppTheme.of(const AppLook(), brightness),
      home: Scaffold(
        body: Center(
          child: SizedBox(
            width: 350,
            child: MonthCalendar(
              month: month,
              selected: DateTime(2026, 11, 30),
              today: DateTime(2026, 11, 30),
              colorsOn: (day) => const [0xFFD32F2F],
              dayOffColor: (day) => 0xFF00838F,
              onSelected: picked.add,
              onMoveMonth: (months) {},
            ),
          ),
        ),
      ),
    ),
  );
  return picked;
}

/// The numbers in the calendar, in order.
List<Text> _numbers(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(find.byType(Text)))
    if (int.tryParse(text.data ?? '') != null) text,
];

/// How strongly [text] stands out from [behind], from 1 for not at all.
double _contrast(Text text, Color behind) {
  final a = Color.alphaBlend(text.style!.color!, behind).computeLuminance();
  final b = behind.computeLuminance();
  return ((a > b ? a : b) + 0.05) / ((a > b ? b : a) + 0.05);
}

void main() {
  testWidgets("other months' days fill up the weeks but can't be picked", (
    tester,
  ) async {
    // November 29 and 30, all of December, and January 1 and 2.
    final picked = await _pump(tester, DateTime(2026, 12));
    expect(
      [for (final number in _numbers(tester)) number.data],
      [
        '29', '30', //
        for (var day = 1; day <= 31; day++) '$day',
        '1', '2',
      ],
    );
    for (final other in [
      find.text('29').first,
      find.text('30').first,
      find.text('1').last,
      find.text('2').last,
    ]) {
      await tester.tap(other, warnIfMissed: false);
    }
    expect(picked, isEmpty);
    await tester.tap(find.text('1').first);
    await tester.tap(find.text('30').last);
    await tester.tap(find.text('31'));
    expect(picked, [
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 30),
      DateTime(2026, 12, 31),
    ]);
  });

  for (final brightness in Brightness.values) {
    testWidgets("other months' days are clearly dimmer, ${brightness.name}", (
      tester,
    ) async {
      await _pump(tester, DateTime(2026, 12), brightness: brightness);
      final behind = Theme.of(tester.element(find.byType(MonthCalendar)))
          .colorScheme
          .surface;
      final numbers = _numbers(tester);
      final others = [...numbers.take(2), ...numbers.skip(2 + 31)];
      expect(others, hasLength(4));
      for (final other in others) {
        expect(_contrast(other, behind), lessThan(3.5));
      }
      for (final own in numbers.skip(2).take(31)) {
        expect(_contrast(own, behind), greaterThan(7));
      }
    });
  }

  testWidgets("other months' days have no dots, no circle and no name", (
    tester,
  ) async {
    final handle = tester.ensureSemantics();
    // November 30 is picked, and is today, but this is December.
    await _pump(tester, DateTime(2026, 12));
    final circles = [
      for (final box in tester.widgetList<Container>(find.byType(Container)))
        if (box.decoration case BoxDecoration(shape: BoxShape.circle)) box,
    ];
    // A circle and a dot for each day of the month.
    expect(circles, hasLength(31 * 2));
    expect(
      find.bySemanticsLabel(RegExp(r'December \d+, 2026')),
      findsNWidgets(31),
    );
    expect(find.bySemanticsLabel(RegExp('November|January')), findsNothing);
    handle.dispose();
  });

  testWidgets('the numbers of a week line up, with dots or without', (
    tester,
  ) async {
    await _pump(tester, DateTime(2026, 12));
    double center(Finder finder) => tester.getCenter(finder).dy;
    expect(center(find.text('29').first), center(find.text('1').first));
    expect(center(find.text('1').last), center(find.text('31')));
  });

  testWidgets('a month of whole weeks has no other days', (tester) async {
    // February 2026 starts on a Sunday and has 28 days.
    final picked = await _pump(tester, DateTime(2026, 2));
    expect(
      [for (final number in _numbers(tester)) number.data],
      [for (var day = 1; day <= 28; day++) '$day'],
    );
    await tester.tap(find.text('1'));
    await tester.tap(find.text('28'));
    expect(picked, [DateTime(2026, 2), DateTime(2026, 2, 28)]);
  });
}
