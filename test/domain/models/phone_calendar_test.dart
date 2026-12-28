import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/phone_calendar.dart';
import 'package:lockin_z/domain/models/plan_item.dart';

void main() {
  const holidays = PhoneCalendar(
    id: '7',
    name: 'Holidays in the Philippines',
    color: 0xFF0B8043,
  );
  const mine = PhoneCalendar(
    id: '3',
    name: 'Mine',
    account: 'student@example.com',
    color: 0xFF3F51B5,
    hiddenOnPhone: true,
  );
  final calendars = {holidays.id: holidays, mine.id: mine};

  String day(PlanItem item) {
    final date = item.firstDate;
    return '${date.month}/${date.day}';
  }

  test('an all-day event shows on each of its days', () {
    final items = phonePlanItems([
      PhoneEvent(
        id: '41@1798156800000',
        calendarId: '7',
        title: 'Christmas Day',
        start: DateTime(2026, 12, 25),
        end: DateTime(2026, 12, 26),
        allDay: true,
      ),
      PhoneEvent(
        id: '42',
        calendarId: '3',
        title: 'Retreat',
        start: DateTime(2027, 1, 8),
        end: DateTime(2027, 1, 11),
        allDay: true,
        location: ' Tacloban ',
      ),
    ], calendars);

    expect(items.map(day), ['12/25', '1/8', '1/9', '1/10']);
    expect(items.every((item) => item.allDay && item.isFromPhone), isTrue);
    final christmas = items.first;
    expect(christmas.title, 'Christmas Day');
    expect(christmas.kind.label, 'Holidays in the Philippines');
    expect(christmas.kind.color, 0xFF0B8043);
    expect(christmas.kind.isFromPhone, isTrue);
    expect(christmas.kind.canBeDone, isFalse);
    expect(christmas.phoneEventId, '41@1798156800000');
    expect(christmas.occursOn(DateTime(2026, 12, 25)), isTrue);
    expect(christmas.occursOn(DateTime(2026, 12, 26)), isFalse);
    expect(items[1].note, 'Tacloban');
    expect(items.map((item) => item.id).toSet(), hasLength(4));
  });

  test('a timed event keeps its times, split at midnight', () {
    final items = phonePlanItems([
      PhoneEvent(
        id: '50',
        calendarId: '3',
        title: '  ',
        start: DateTime(2027, 2, 1, 9),
        end: DateTime(2027, 2, 1, 10, 30),
      ),
      PhoneEvent(
        id: '51',
        calendarId: '3',
        title: 'Night shift',
        start: DateTime(2027, 2, 3, 22),
        end: DateTime(2027, 2, 4, 2),
      ),
      PhoneEvent(
        id: '52',
        calendarId: '3',
        title: 'Camp',
        start: DateTime(2027, 2, 5, 8),
        end: DateTime(2027, 2, 7, 17),
      ),
      // Ends at midnight, so nothing shows the next day.
      PhoneEvent(
        id: '53',
        calendarId: '3',
        title: 'Late study',
        start: DateTime(2027, 2, 8, 21),
        end: DateTime(2027, 2, 9),
      ),
      // From a calendar not shown.
      PhoneEvent(
        id: '54',
        calendarId: '99',
        title: 'Hidden',
        start: DateTime(2027, 2, 1, 9),
        end: DateTime(2027, 2, 1, 10),
      ),
    ], calendars);

    String times(PlanItem item) {
      if (item.allDay) return '${day(item)} all day';
      final start = item.startsAt.toLocal();
      final end = item.endsAt!.toLocal();
      return '${day(item)} ${start.hour}:${start.minute}-'
          '${end.day == start.day ? '' : '+'}${end.hour}:${end.minute}';
    }

    expect(items.map(times), [
      '2/1 9:0-10:30',
      '2/3 22:0-+0:0',
      '2/4 0:0-2:0',
      '2/5 8:0-+0:0',
      '2/6 all day',
      '2/7 0:0-17:0',
      '2/8 21:0-+0:0',
    ]);
    expect(items.first.title, '(No title)');
  });

  test('settings remember the choice for each calendar', () {
    const settings = PhoneCalendarSettings();
    expect(settings.on, isFalse);
    expect(settings.shows(holidays), isTrue);
    // The phone's own calendar app hides it.
    expect(settings.shows(mine), isFalse);

    final changed = settings.copyWith(
      on: true,
      choices: {'3': true, '7': false},
    );
    final read = PhoneCalendarSettings.fromJson(changed.toJson());
    expect(read.on, isTrue);
    expect(read.shows(mine), isTrue);
    expect(read.shows(holidays), isFalse);
    expect(PhoneCalendarSettings.fromJson('nonsense').on, isFalse);
    expect(
      PhoneCalendarSettings.fromJson({
        'on': true,
        'choices': {'3': 'yes', '7': true},
      }).choices,
      {'7': true},
    );
  });

  test("a calendar with the Philippines' holidays is known by its name", () {
    bool isIt(String name) =>
        PhoneCalendar(id: '1', name: name, color: 0).isPhilippineHolidays;
    expect(isIt('Holidays in Philippines'), isTrue);
    expect(isIt('Philippine Holidays'), isTrue);
    expect(isIt('Mga Holiday sa Pilipinas'), isTrue);
    expect(isIt('Holidays in Japan'), isFalse);
    expect(isIt('Philippine History'), isFalse);
    expect(isIt('Holidays'), isFalse);
  });

  test('calendars are grouped by account, with the phone\'s own last', () {
    PhoneCalendar calendar(
      String id,
      String name, {
      String? account,
      bool isLocal = false,
    }) => PhoneCalendar(
      id: id,
      name: name,
      account: account,
      isLocal: isLocal,
      color: 0,
    );
    final accounts = PhoneAccount.of([
      // Xiaomi's phones have codes where names belong.
      calendar(
        '1',
        'calendar_displayname_local',
        account: 'account_name_local',
        isLocal: true,
      ),
      calendar('2', 'me@example.com', account: 'me@example.com'),
      calendar('3', 'School', account: 'work@example.com'),
      calendar('4', 'Holidays in Philippines', account: 'me@example.com'),
      calendar(
        '5',
        'calendar_displayname_birthday',
        account: 'account_name_birthday',
      ),
      calendar('6', 'My calendar'),
      calendar('7', 'Notes', account: '  '),
    ]);
    expect(
      [
        for (final account in accounts)
          (
            account.name,
            [for (final each in account.calendars) account.labelOf(each)],
          ),
      ].toString(),
      [
        ('me@example.com', ['Main calendar', 'Holidays in Philippines']),
        ('work@example.com', ['School']),
        (null, ['Calendar', 'Birthdays', 'My calendar', 'Notes']),
      ].toString(),
    );
    expect(PhoneAccount.of(const []), isEmpty);
  });

  test('only codes are put in other words', () {
    String label(String name) =>
        PhoneCalendar(id: '1', name: name, color: 0).label;
    expect(label('calendar_displayname_local'), 'Calendar');
    expect(label('calendar_displayname_birthday'), 'Birthdays');
    expect(label('local_holidays'), 'Holidays');
    for (final name in const [
      'School',
      'me@example.com',
      'first_last@example.com',
      'My_calendar',
      'Section 2_A',
      'class',
      '',
    ]) {
      expect(label(name), name);
    }
  });
}
