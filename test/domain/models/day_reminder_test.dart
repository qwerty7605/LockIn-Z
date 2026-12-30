import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/day_reminder.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/repeat.dart';

void main() {
  test('is a time of day, some days before the day it is for', () {
    // The 15th, at midnight.
    final day = DateTime(2027, 1, 15);
    for (final (days, minute, at) in [
      (0, 8 * 60, DateTime(2027, 1, 15, 8)),
      (0, 1, DateTime(2027, 1, 15, 0, 1)),
      (0, 24 * 60 - 1, DateTime(2027, 1, 15, 23, 59)),
      (1, 8 * 60, DateTime(2027, 1, 14, 8)),
      (1, 21 * 60 + 30, DateTime(2027, 1, 14, 21, 30)),
      (7, 6 * 60, DateTime(2027, 1, 8, 6)),
      (20, 60, DateTime(2026, 12, 26, 1)),
    ]) {
      final reminder = DayReminder(days, minute: minute);
      expect(reminder.on(day), at, reason: '$days, $minute');
      expect(day.subtract(reminder.before), at, reason: '$days, $minute');
      expect(DayReminder.of(reminder.before), reminder);
    }
  });

  test('is never at midnight, which nobody picked', () {
    expect(DayReminder.fixed(Duration.zero), const DayReminder(0).before);
    expect(
      DayReminder.fixed(const Duration(days: 2)),
      const DayReminder(2).before,
    );
    // What was picked stays, also from before there were times to pick.
    for (final minutes in [-1439, -480, -1, 10, 120, 960, 1439, 1441]) {
      final before = Duration(minutes: minutes);
      expect(DayReminder.fixed(before), before);
    }
    // Midnight picked now is a minute later, so it isn't taken for that.
    final midnight = const DayReminder(1, minute: 0).before;
    expect(DayReminder.fixed(midnight), midnight);
    expect(DayReminder.of(midnight), const DayReminder(1, minute: 1));
  });

  test('an entry reminds then, each time it is on', () {
    final now = DateTime(2027, 1, 4, 12);
    PlanItem item({Repeat? repeat, Duration? before, bool allDay = true}) =>
        PlanItem(
          id: '1',
          title: 'Project',
          kind: PlanKind.due,
          startsAt: DateTime(2027, 1, 6).toUtc(),
          allDay: allDay,
          repeat: repeat,
          remindBefore: before,
          createdAt: now.toUtc(),
          updatedAt: now.toUtc(),
        );
    List<DateTime> reminds(PlanItem item) => [
      for (final (:at, start: _) in item.remindersBetween(
        now.toUtc(),
        now.add(const Duration(days: 14)).toUtc(),
      ))
        at.toLocal(),
    ];

    final onTheDay = item(before: const DayReminder(0).before);
    expect(reminds(onTheDay), [DateTime(2027, 1, 6, 8)]);
    expect(onTheDay.nextReminder(now)?.toLocal(), DateTime(2027, 1, 6, 8));
    // That was this morning, 8:00 AM.
    final passed = item(before: const DayReminder(2).before);
    expect(reminds(passed), isEmpty);
    expect(passed.nextReminder(now), isNull);
    expect(
      reminds(item(before: const DayReminder(2).before, repeat: Repeat.weekly)),
      [DateTime(2027, 1, 11, 8), DateTime(2027, 1, 18, 8)],
    );
    expect(reminds(item()), isEmpty);
    expect(item().nextReminder(now), isNull);

    final timed = item(before: const Duration(hours: 1), allDay: false);
    expect(reminds(timed), [DateTime(2027, 1, 5, 23)]);
  });
}
