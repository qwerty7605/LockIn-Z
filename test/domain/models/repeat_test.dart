import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/repeat.dart';

void main() {
  // A Monday.
  final first = DateTime(2026, 12, 21);
  DateTime day(int offset) =>
      DateTime(first.year, first.month, first.day + offset);

  test('every so many days, from the first one on', () {
    const daily = Repeat(every: RepeatEvery.day);
    const everyThird = Repeat(every: RepeatEvery.day, interval: 3);
    expect(daily.hits(first, day(1)), isTrue);
    expect(daily.hits(first, day(-1)), isFalse);
    expect(everyThird.hits(first, day(3)), isTrue);
    expect(everyThird.hits(first, day(4)), isFalse);
    expect(everyThird.hits(first, day(90)), isTrue);
  });

  test('weeks on chosen days, every week or every other one', () {
    const mondayThursday = Repeat(
      every: RepeatEvery.week,
      weekdays: {DateTime.monday, DateTime.thursday},
    );
    expect(mondayThursday.hits(first, day(3)), isTrue); // Thursday.
    expect(mondayThursday.hits(first, day(4)), isFalse);
    expect(mondayThursday.hits(first, day(7)), isTrue);

    final everyOther = mondayThursday.copyWith(interval: 2);
    expect(everyOther.hits(first, day(3)), isTrue);
    expect(everyOther.hits(first, day(7)), isFalse);
    expect(everyOther.hits(first, day(10)), isFalse);
    expect(everyOther.hits(first, day(14)), isTrue);
    expect(everyOther.hits(first, day(17)), isTrue);

    // No days chosen: the first one's weekday.
    expect(Repeat.weekly.hits(first, day(7)), isTrue);
    expect(Repeat.weekly.hits(first, day(3)), isFalse);
  });

  test('weeks count from Monday, so a Sunday start works', () {
    final sunday = DateTime(2026, 12, 27);
    const sundayTuesday = Repeat(
      every: RepeatEvery.week,
      interval: 2,
      weekdays: {DateTime.sunday, DateTime.tuesday},
    );
    // The week of the first one, then every other week.
    expect(sundayTuesday.hits(sunday, DateTime(2026, 12, 29)), isFalse);
    expect(sundayTuesday.hits(sunday, DateTime(2027, 1, 3)), isFalse);
    expect(sundayTuesday.hits(sunday, DateTime(2027, 1, 5)), isTrue);
    expect(sundayTuesday.hits(sunday, DateTime(2027, 1, 10)), isTrue);
    expect(sundayTuesday.hits(sunday, DateTime(2027, 1, 12)), isFalse);
  });

  test('months and years land on the same date, skipping missing ones', () {
    final thirtyFirst = DateTime(2027, 1, 31);
    const monthly = Repeat(every: RepeatEvery.month);
    expect(monthly.hits(thirtyFirst, DateTime(2027, 3, 31)), isTrue);
    expect(monthly.hits(thirtyFirst, DateTime(2027, 2, 28)), isFalse);
    expect(monthly.hits(thirtyFirst, DateTime(2027, 4, 30)), isFalse);
    const quarterly = Repeat(every: RepeatEvery.month, interval: 3);
    expect(quarterly.hits(thirtyFirst, DateTime(2027, 4, 30)), isFalse);
    expect(
      quarterly.hits(DateTime(2027, 1, 15), DateTime(2027, 4, 15)),
      isTrue,
    );
    expect(
      quarterly.hits(DateTime(2027, 1, 15), DateTime(2027, 3, 15)),
      isFalse,
    );

    const yearly = Repeat(every: RepeatEvery.year);
    expect(yearly.hits(DateTime(2027, 3, 17), DateTime(2030, 3, 17)), isTrue);
    expect(yearly.hits(DateTime(2027, 3, 17), DateTime(2030, 3, 18)), isFalse);
    expect(yearly.hits(DateTime(2028, 2, 29), DateTime(2029, 2, 28)), isFalse);
    expect(yearly.hits(DateTime(2028, 2, 29), DateTime(2032, 2, 29)), isTrue);
  });

  test('nothing after the last date', () {
    final untilNewYear = const Repeat(every: RepeatEvery.day)
        .copyWith(until: DateTime(2027, 1, 1));
    expect(untilNewYear.hits(first, DateTime(2027, 1, 1)), isTrue);
    expect(untilNewYear.hits(first, DateTime(2027, 1, 2)), isFalse);
  });

  test('says when it repeats in words', () {
    expect(Repeat.weekly.describe(first), 'Every Monday');
    expect(
      Repeat.weekly.copyWith(interval: 2).describe(first),
      'Every other Monday',
    );
    expect(
      const Repeat(
        every: RepeatEvery.week,
        weekdays: {DateTime.thursday, DateTime.monday},
      ).describe(first),
      'Every week on Mon, Thu',
    );
    expect(
      const Repeat(every: RepeatEvery.day, interval: 3).describe(first),
      'Every 3 days',
    );
    expect(
      const Repeat(every: RepeatEvery.month).describe(DateTime(2027, 1, 22)),
      'Every month on the 22nd',
    );
    expect(
      const Repeat(every: RepeatEvery.month).describe(DateTime(2027, 1, 11)),
      'Every month on the 11th',
    );
    expect(
      const Repeat(every: RepeatEvery.year).describe(DateTime(2027, 3, 17)),
      'Every year on Mar 17',
    );
    expect(
      const Repeat(every: RepeatEvery.day)
          .copyWith(until: DateTime(2026, 12, 30))
          .describe(first),
      'Every day until Dec 30',
    );
    expect(
      Repeat.weekly.copyWith(until: DateTime(2027, 5, 28)).describe(first),
      'Every Monday until May 28, 2027',
    );
  });

  test('is kept as JSON, and damaged JSON is left out', () {
    final repeat = const Repeat(
      every: RepeatEvery.week,
      interval: 2,
      weekdays: {DateTime.monday, DateTime.thursday},
    ).copyWith(until: DateTime(2027, 5, 28));
    expect(repeat.toJson(), {
      'every': 'week',
      'interval': 2,
      'days': [1, 4],
      'until': '2027-05-28',
    });
    expect(Repeat.fromJson(repeat.toJson()), repeat);
    expect(Repeat.fromJson(Repeat.weekly.toJson()), Repeat.weekly);
    expect(Repeat.fromJson({'every': 'fortnight'}), isNull);
    expect(Repeat.fromJson('week'), isNull);
    expect(
      Repeat.fromJson({
        'every': 'week',
        'interval': -4,
        'days': [0, 3, 'x'],
        'until': 'soon',
      }),
      const Repeat(every: RepeatEvery.week, weekdays: {3}),
    );
  });
}
