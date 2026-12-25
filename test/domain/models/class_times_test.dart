import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/class_times.dart';
import 'package:lockin_z/domain/models/days_off.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/repeat.dart';

void main() {
  // Mondays from 8:00 to 9:30.
  PlanItem item({
    PlanKind kind = PlanKind.lesson,
    DateTime? start,
    Duration? lasts = const Duration(minutes: 90),
    bool allDay = false,
    Repeat? repeat = Repeat.weekly,
  }) {
    final starts = start ?? DateTime(2027, 1, 4, 8);
    return PlanItem(
      id: kind.id,
      title: kind.label,
      kind: kind,
      startsAt: starts.toUtc(),
      endsAt: lasts == null ? null : starts.add(lasts).toUtc(),
      allDay: allDay,
      repeat: repeat,
      createdAt: starts.toUtc(),
      updatedAt: starts.toUtc(),
    );
  }

  ClassTimes times(List<PlanItem> items) => ClassTimes(items, DaysOff(items));

  test('a class goes on from its start until just before its end', () {
    final classes = times([item()]);
    for (final (time, goesOn) in [
      (DateTime(2027, 1, 4, 7, 59), false),
      (DateTime(2027, 1, 4, 8), true),
      (DateTime(2027, 1, 4, 9, 29), true),
      (DateTime(2027, 1, 4, 9, 30), false),
      (DateTime(2027, 1, 5, 8, 30), false),
      (DateTime(2027, 1, 11, 8, 30), true),
      (DateTime(2026, 12, 28, 8, 30), false),
    ]) {
      expect(classes.goOnAt(time.toUtc()), goesOn, reason: '$time');
    }
  });

  test('only classes and exams do, with an end, on days with class', () {
    final during = DateTime(2027, 1, 4, 8, 30).toUtc();
    expect(times([item(kind: PlanKind.exam)]).goOnAt(during), isTrue);
    expect(times([item(kind: PlanKind.study)]).goOnAt(during), isFalse);
    expect(times([item(lasts: null)]).goOnAt(during), isFalse);
    expect(times([item(allDay: true)]).goOnAt(during), isFalse);
    final dayOff = item(
      kind: PlanKind.dayOff,
      start: DateTime(2027, 1, 4),
      lasts: null,
      allDay: true,
      repeat: null,
    );
    expect(times([item(), dayOff]).goOnAt(during), isFalse);
    // Not the one that's asked about.
    final own = item();
    expect(times([own]).goOnAt(during, except: own), isFalse);
    expect(times([own, item()]).goOnAt(during, except: own), isTrue);
  });

  test('one past midnight goes on, and none is longer than a day', () {
    final night = times([
      item(start: DateTime(2027, 1, 4, 23), lasts: const Duration(hours: 3)),
    ]);
    expect(night.goOnAt(DateTime(2027, 1, 5, 1).toUtc()), isTrue);
    expect(night.goOnAt(DateTime(2027, 1, 5, 2).toUtc()), isFalse);

    // From a damaged backup: 900 years, every day.
    final endless = times([
      for (var i = 0; i < 2000; i++)
        item(
          start: DateTime(2027, 1, 4, 23),
          lasts: const Duration(days: 900 * 365),
          repeat: Repeat(every: RepeatEvery.day, until: DateTime(2027, 1, 5)),
        ),
    ]);
    final watch = Stopwatch()..start();
    expect(endless.goOnAt(DateTime(2027, 3).toUtc()), isFalse);
    expect(watch.elapsed, lessThan(const Duration(seconds: 2)));
  });
}
