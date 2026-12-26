import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/holidays.dart';

void main() {
  /// [year]'s holidays of [type], as `1-01 New Year's Day`.
  List<String> of(int year, HolidayType type) => [
    for (final holiday in PhilippineHolidays.inYear(year))
      if (holiday.type == type)
        '${holiday.date.month}-'
            '${holiday.date.day.toString().padLeft(2, '0')} ${holiday.name}'
            '${holiday.isExpected ? '?' : ''}',
  ];

  test('2026 is as declared', () {
    expect(of(2026, HolidayType.regular), [
      "1-01 New Year's Day",
      "3-20 Eid'l Fitr",
      '4-02 Maundy Thursday',
      '4-03 Good Friday',
      '4-09 Araw ng Kagitingan',
      '5-01 Labor Day',
      "5-27 Eid'l Adha",
      '6-12 Independence Day',
      '8-31 National Heroes Day',
      '11-30 Bonifacio Day',
      '12-25 Christmas Day',
      '12-30 Rizal Day',
    ]);
    expect(of(2026, HolidayType.special), [
      '2-17 Chinese New Year',
      '4-04 Black Saturday',
      '8-21 Ninoy Aquino Day',
      "11-01 All Saints' Day",
      "11-02 All Souls' Day",
      '12-08 Feast of the Immaculate Conception',
      '12-24 Christmas Eve',
      '12-31 Last Day of the Year',
    ]);
    expect(of(2026, HolidayType.working), [
      '2-25 EDSA People Power Revolution Anniversary',
    ]);
  });

  test('2027 is as declared, but for the Eids, which are expected', () {
    expect(of(2027, HolidayType.regular), [
      "1-01 New Year's Day",
      "3-10 Eid'l Fitr?",
      '3-25 Maundy Thursday',
      '3-26 Good Friday',
      '4-09 Araw ng Kagitingan',
      '5-01 Labor Day',
      "5-17 Eid'l Adha?",
      '6-12 Independence Day',
      '8-30 National Heroes Day',
      '11-30 Bonifacio Day',
      '12-25 Christmas Day',
      '12-30 Rizal Day',
    ]);
    expect(of(2027, HolidayType.special), [
      '2-06 Chinese New Year',
      '3-27 Black Saturday',
      '8-21 Ninoy Aquino Day',
      "11-01 All Saints' Day",
      "11-02 All Souls' Day",
      '12-08 Feast of the Immaculate Conception',
      '12-24 Christmas Eve',
      '12-31 Last Day of the Year',
    ]);
    expect(of(2027, HolidayType.working), [
      '2-25 EDSA People Power Revolution Anniversary',
    ]);
    expect(PhilippineHolidays.declaredTo, 2027);
  });

  test('a year that is not declared yet says which days may move', () {
    expect(of(2028, HolidayType.regular), [
      "1-01 New Year's Day",
      "2-27 Eid'l Fitr?",
      '4-09 Araw ng Kagitingan?',
      '4-13 Maundy Thursday',
      '4-14 Good Friday',
      '5-01 Labor Day?',
      "5-05 Eid'l Adha?",
      '6-12 Independence Day?',
      '8-28 National Heroes Day',
      '11-30 Bonifacio Day?',
      '12-25 Christmas Day',
      '12-30 Rizal Day?',
    ]);
    expect(of(2028, HolidayType.special), [
      '1-26 Chinese New Year?',
      '4-15 Black Saturday?',
      '8-21 Ninoy Aquino Day?',
      "11-01 All Saints' Day",
      "11-02 All Souls' Day?",
      '12-08 Feast of the Immaculate Conception',
      '12-24 Christmas Eve?',
      '12-31 Last Day of the Year',
    ]);
  });

  test('Good Friday follows Easter', () {
    String goodFriday(int year) =>
        PhilippineHolidays.inYear(year)
            .singleWhere((holiday) => holiday.id == 'goodFriday')
            .day;
    // Easter is on Apr 1, Apr 21, Apr 13, Mar 28 and Mar 25.
    expect(goodFriday(2029), '2029-03-30');
    expect(goodFriday(2030), '2030-04-19');
    expect(goodFriday(2031), '2031-04-11');
    expect(goodFriday(2032), '2032-03-26');
    expect(goodFriday(2035), '2035-03-23');
  });

  test('every year has each of them, in order', () {
    for (var year = 2026; year <= 2040; year++) {
      final holidays = PhilippineHolidays.inYear(year);
      expect(
        {for (final holiday in holidays) holiday.id},
        PhilippineHolidays.ids,
        reason: '$year',
      );
      for (final (i, holiday) in holidays.indexed) {
        expect(holiday.date.year, year);
        expect(holiday.date.hour, 0);
        if (i > 0) {
          expect(holiday.date.isBefore(holidays[i - 1].date), isFalse);
        }
      }
      // National Heroes Day is always the last Monday of August.
      final heroes = holidays.singleWhere((holiday) => holiday.id == 'heroes');
      expect(heroes.date.weekday, DateTime.monday);
      expect(heroes.date.month, 8);
      expect(heroes.date.day, greaterThan(24));
    }
  });

  test('a year can have an Eid twice, as the Islamic one is shorter', () {
    List<String> days(int year, String id) => [
      for (final holiday in PhilippineHolidays.inYear(year))
        if (holiday.id == id) holiday.day,
    ];
    expect(days(2033, 'eidAlFitr'), ['2033-01-03', '2033-12-23']);
    expect(days(2039, 'eidAlAdha'), ['2039-01-06', '2039-12-26']);
  });

  test('there are none from before they are known', () {
    expect(PhilippineHolidays.inYear(2025), isEmpty);
    expect(PhilippineHolidays.inYear(-400), isEmpty);
    // Long after, there's still something, only no Chinese New Year.
    expect(
      PhilippineHolidays.inYear(2100).map((holiday) => holiday.id),
      isNot(contains('chineseNewYear')),
    );
    expect(PhilippineHolidays.inYear(2100), hasLength(greaterThan(15)));
  });

  test('the next of each comes from the day on', () {
    final coming = PhilippineHolidays.comingUp(DateTime(2026, 12, 25));
    expect(coming.take(5).map((holiday) => holiday.day), [
      '2026-12-25',
      '2026-12-30',
      '2026-12-31',
      '2027-01-01',
      '2027-02-06',
    ]);
    expect(coming.map((holiday) => holiday.id).toSet(), PhilippineHolidays.ids);
    expect(coming, hasLength(PhilippineHolidays.ids.length));
    // The day before is over.
    expect(coming.last.day, '2027-12-24');
  });
}
