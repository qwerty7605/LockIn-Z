import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/plan_days.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/repeat.dart';

void main() {
  PlanItem item(
    String title,
    PlanKind kind,
    DateTime startsAt, {
    bool allDay = false,
    Repeat? repeat,
  }) => PlanItem(
    id: title,
    title: title,
    kind: kind,
    startsAt: startsAt.toUtc(),
    allDay: allDay,
    repeat: repeat,
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
  );

  test('a day has what is on it, however it repeats', () {
    final items = [
      for (var month = 1; month <= 12; month++) ...[
        item('Exam $month', PlanKind.exam, DateTime(2027, month, month, 13)),
        item(
          'Holiday $month',
          PlanKind.dayOff,
          DateTime(2027, month, 28 - month),
          allDay: true,
        ),
      ],
      for (final every in RepeatEvery.values)
        for (final interval in [1, 2])
          item(
            'Every $interval ${every.many}',
            PlanKind.study,
            DateTime(2026, 11, 30, 8),
            repeat: Repeat(every: every, interval: interval),
          ),
      item(
        'Break',
        PlanKind.dayOff,
        DateTime(2027, 4, 5),
        allDay: true,
        repeat: Repeat(every: RepeatEvery.day, until: DateTime(2027, 4, 9)),
      ),
      item(
        'Biology',
        PlanKind.lesson,
        DateTime(2027, 1, 4, 23, 59),
        repeat: const Repeat(
          every: RepeatEvery.week,
          weekdays: {DateTime.monday, DateTime.thursday},
        ),
      ),
    ];
    final days = PlanDays(items);
    for (var i = -40; i < 400; i++) {
      // At any time of the day.
      final day = DateTime(2027, 1, 1 + i, i % 24);
      expect(days.on(day), [
        for (final item in items)
          if (item.occursOn(day)) item,
      ], reason: '$day');
      expect(days.inOrder(day), unorderedEquals(days.on(day)));
    }
  });

  test('a day shows days off first, then all-day entries, then by time', () {
    final day = DateTime(2026, 12, 21);
    final days = PlanDays([
      item('Study', PlanKind.study, DateTime(2026, 12, 21, 19)),
      item('Fair', PlanKind.event, day, allDay: true),
      item(
        'Biology',
        PlanKind.lesson,
        DateTime(2026, 12, 21, 9),
        repeat: Repeat.weekly,
      ),
      item('Quiz', PlanKind.exam, DateTime(2026, 12, 21, 9)),
      item('No class', PlanKind.dayOff, day, allDay: true),
      item('Tomorrow', PlanKind.event, DateTime(2026, 12, 22), allDay: true),
    ]);
    expect(days.inOrder(day).map((item) => item.title), [
      'No class',
      'Fair',
      'Biology',
      'Quiz',
      'Study',
    ]);
  });
}
