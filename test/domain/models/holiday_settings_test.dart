import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/days_off.dart';
import 'package:lockin_z/domain/models/holiday_settings.dart';
import 'package:lockin_z/domain/models/holidays.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/repeat.dart';

void main() {
  const on = HolidaySettings(on: true);
  final now = DateTime(2027, 1, 4, 9);

  Holiday holiday(String id, int year) =>
      PhilippineHolidays.inYear(year).firstWhere((holiday) => holiday.id == id);

  test('none show until the user wants them', () {
    expect(const HolidaySettings().itemsAround(now), isEmpty);
    final items = on.itemsAround(now);
    expect(items.first.title, "New Year's Day");
    expect(items.first.firstDate, DateTime(2026));
    expect(items.last.firstDate, DateTime(2030, 12, 31));
    expect(items.every((item) => item.isHoliday && item.allDay), isTrue);
    expect({for (final item in items) item.id}, hasLength(items.length));
    expect(items.any((item) => item.remindBefore != null), isFalse);
  });

  test('classes are off on days schools close', () {
    expect(on.isDayOff(holiday('kagitingan', 2027)), isTrue);
    expect(on.isDayOff(holiday('ninoyAquino', 2027)), isTrue);
    // A working day.
    expect(on.isDayOff(holiday('edsa', 2027)), isFalse);
    // Unless there's always class on holidays.
    expect(
      on.copyWith(noClass: false).isDayOff(holiday('kagitingan', 2027)),
      isFalse,
    );
  });

  test('a date that is not declared yet keeps no alarm quiet', () {
    final eid = holiday('eidAlFitr', 2027);
    expect(eid.isExpected, isTrue);
    expect(on.isDayOff(eid), isFalse);
    // The user hears it on the news.
    final said = on.withDayOff(eid, true);
    expect(said.isDayOff(eid), isTrue);
    // That's for this date alone: next year's is a guess again.
    expect(said.isDayOff(holiday('eidAlFitr', 2028)), isFalse);
    expect(on.isDayOff(holiday('rizal', 2028)), isFalse);
    expect(on.isDayOff(holiday('christmas', 2028)), isTrue);
  });

  test('the user says for each whether there is class, for every year', () {
    final edsa = holiday('edsa', 2027);
    final newYear = holiday('chineseNewYear', 2027);
    final said = on.withDayOff(edsa, true).withDayOff(newYear, false);
    expect(said.isDayOff(edsa), isTrue);
    expect(said.isDayOff(newYear), isFalse);
    expect(said.isDayOff(holiday('chineseNewYear', 2026)), isFalse);
    expect(said.withDayOff(newYear, true).isDayOff(newYear), isTrue);
  });

  test('hidden ones are gone every year', () {
    final edsa = holiday('edsa', 2027);
    final hidden = on.withShown(edsa, false);
    expect(hidden.shows(edsa), isFalse);
    expect(
      hidden.itemsAround(now).where((item) => item.title == edsa.name),
      isEmpty,
    );
    expect(hidden.withShown(edsa, true), on);
  });

  test('a class is off on a holiday, and on when there is class', () {
    final lesson = PlanItem(
      id: 'math',
      title: 'Math',
      kind: PlanKind.lesson,
      startsAt: DateTime(2027, 1, 8, 9).toUtc(),
      repeat: Repeat.weekly,
      createdAt: now,
      updatedAt: now,
    );
    bool isOff(HolidaySettings settings, DateTime day) =>
        DaysOff([lesson, ...settings.itemsAround(now)]).cancels(lesson, day);
    // A Friday.
    final kagitingan = DateTime(2027, 4, 9);
    expect(isOff(on, kagitingan), isTrue);
    expect(isOff(on, DateTime(2027, 4, 16)), isFalse);
    expect(isOff(on.copyWith(noClass: false), kagitingan), isFalse);
    expect(isOff(const HolidaySettings(), kagitingan), isFalse);
    expect(
      isOff(on.withShown(holiday('kagitingan', 2027), false), kagitingan),
      isFalse,
    );
  });

  test('what an entry shows is found again', () {
    for (final item in on.itemsAround(now)) {
      final found = HolidaySettings.holidayOf(item)!;
      expect(found.name, item.title);
      expect(found.date, item.firstDate);
    }
    final other = PlanItem(
      id: '${PlanItem.holidayPrefix}christmas:2027-12-24',
      title: '',
      kind: PlanKind.event,
      startsAt: DateTime(2027, 12, 25).toUtc(),
      createdAt: now,
      updatedAt: now,
    );
    expect(HolidaySettings.holidayOf(other), isNull);
  });

  test('they are kept as they are', () {
    final settings = on
        .copyWith(asked: true, noClass: false, color: 0xFF00796B)
        .withShown(holiday('edsa', 2027), false)
        .withDayOff(holiday('eidAlFitr', 2027), true)
        .withDayOff(holiday('chineseNewYear', 2027), false);
    final json = jsonDecode(jsonEncode(settings.toJson()));
    expect(HolidaySettings.fromJson(json), settings);
    expect(HolidaySettings.fromJson(null), const HolidaySettings());
    expect(HolidaySettings.fromJson([1]), const HolidaySettings());
  });

  test('only what they can be is kept', () {
    final read = HolidaySettings.fromJson({
      'on': 'yes',
      'asked': 1,
      'noClass': null,
      'color': 'red',
      'hidden': ['edsa', 'nothing', 7, null, '../edsa'],
      'dayOff': {
        'edsa': true,
        'rizal': 'no',
        'nothing': true,
        'eidAlFitr 2027-03-10': true,
        'eidAlFitr 2027-03-10 ': true,
        'eidAlFitr 99999-1-1': true,
        ' ': true,
        '': false,
      },
    });
    expect(read.on, isFalse);
    expect(read.asked, isFalse);
    expect(read.noClass, isTrue);
    expect(read.color, HolidaySettings.firstColor);
    expect(read.hidden, {'edsa'});
    expect(read.dayOff, {'edsa': true, 'eidAlFitr 2027-03-10': true});
  });
}
