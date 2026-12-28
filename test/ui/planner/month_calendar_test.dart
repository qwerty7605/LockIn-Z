import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/app_look.dart';
import 'package:lockin_z/ui/core/themes/app_theme.dart';
import 'package:lockin_z/ui/planner/widgets/month_calendar.dart';
import 'package:material_ui/material_ui.dart';

/// Shows [month] with something on every day, and no class on any. Returns
/// the days picked, and adds the months moved to [moved].
Future<List<DateTime>> _pump(
  WidgetTester tester,
  DateTime month, {
  Brightness brightness = Brightness.light,
  bool Function(DateTime day)? hasPlans,
  List<int>? moved,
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
              hasPlans: hasPlans ?? (day) => true,
              isDayOff: (day) => true,
              onSelected: picked.add,
              onMoveMonth: moved?.add ?? (months) {},
            ),
          ),
        ),
      ),
    ),
  );
  return picked;
}

final _dots = find.byKey(const ValueKey('dot'));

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

  testWidgets(
    "other months' days are each in a round, without a dot or a name",
    (tester) async {
      final handle = tester.ensureSemantics();
      // November 30 is picked, and is today, but this is December.
      await _pump(tester, DateTime(2026, 12));
      List<BoxDecoration> rounds({required bool filled}) => [
        for (final box in tester.widgetList<Container>(find.byType(Container)))
          if (box.decoration case final BoxDecoration look
              when look.shape == BoxShape.circle &&
                  (look.color != null) == filled)
            look,
      ];
      expect(rounds(filled: true), hasLength(4));
      expect(rounds(filled: false), hasLength(31));
      expect(_dots, findsNWidgets(31));
      expect(
        find.bySemanticsLabel(
          RegExp(r'December \d+, 2026, no class, has plans'),
        ),
        findsNWidgets(31),
      );
      expect(find.bySemanticsLabel(RegExp('November|January')), findsNothing);
      handle.dispose();
    },
  );

  testWidgets('a day has one dot when it has something on it', (tester) async {
    await _pump(
      tester,
      DateTime(2026, 12),
      hasPlans: (day) => day.day == 9 || day.day == 24,
    );
    expect(_dots, findsNWidgets(2));
    expect(
      tester.getCenter(_dots.first).dx,
      moreOrLessEquals(tester.getCenter(find.text('9')).dx, epsilon: 0.5),
    );
    // All of them the same quiet gray, whatever is on the day.
    final colors = Theme.of(tester.element(_dots.first)).colorScheme;
    for (final dot in tester.widgetList<DecoratedBox>(_dots)) {
      expect((dot.decoration as BoxDecoration).color, colors.onSurfaceVariant);
    }
  });

  testWidgets('swiping goes to another month, as the arrows do', (
    tester,
  ) async {
    final moved = <int>[];
    final picked = await _pump(tester, DateTime(2026, 12), moved: moved);
    await tester.tap(find.byTooltip('Next month'));
    await tester.tap(find.byTooltip('Previous month'));
    expect(moved, [1, -1]);
    await tester.fling(find.text('16'), const Offset(-200, 0), 800);
    await tester.fling(find.text('16'), const Offset(200, 0), 800);
    expect(moved, [1, -1, 1, -1]);
    // Neither a slow drag nor one up or down does.
    await tester.timedDrag(
      find.text('16'),
      const Offset(-60, 0),
      const Duration(seconds: 1),
    );
    await tester.fling(find.text('16'), const Offset(0, 200), 800);
    expect(moved, hasLength(4));
    expect(picked, isEmpty);
  });

  testWidgets('the biggest words still fit in the rounds', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await _pump(tester, DateTime(2026, 12));
    expect(tester.takeException(), isNull);
    final round = tester.getSize(
      find
          .ancestor(of: find.text('28'), matching: find.byType(Container))
          .first,
    );
    expect(round, const Size(40, 40));
    final number = tester.getRect(find.text('28'));
    expect(number.width, lessThanOrEqualTo(40));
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
