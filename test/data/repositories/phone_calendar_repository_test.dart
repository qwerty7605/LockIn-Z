import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/phone_calendar_repository.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/phone_calendar_service.dart';
import 'package:lockin_z/domain/models/holiday_settings.dart';
import 'package:lockin_z/domain/models/phone_calendar.dart';

import '../../helpers/phone_calendar.dart';

void main() {
  late AppDatabase db;
  late FakePhoneCalendar phone;
  late PhoneCalendarRepository repository;

  final from = DateTime(2027, 1);
  final to = DateTime(2027, 2);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    phone = FakePhoneCalendar(
      calendars: [
        const PhoneCalendar(id: '1', name: 'School', color: 0xFF3F51B5),
        const PhoneCalendar(id: '2', name: 'Holidays', color: 0xFF0B8043),
        const PhoneCalendar(
          id: '3',
          name: 'Birthdays',
          color: 0xFF795548,
          hiddenOnPhone: true,
        ),
      ],
      events: [
        PhoneEvent(
          id: 'a',
          calendarId: '1',
          title: 'Org meeting',
          start: DateTime(2027, 1, 12, 16),
          end: DateTime(2027, 1, 12, 17),
        ),
        PhoneEvent(
          id: 'b',
          calendarId: '2',
          title: 'Holiday',
          start: DateTime(2027, 1, 1),
          end: DateTime(2027, 1, 2),
          allDay: true,
        ),
        PhoneEvent(
          id: 'c',
          calendarId: '3',
          title: "Ana's birthday",
          start: DateTime(2027, 1, 20),
          end: DateTime(2027, 1, 21),
          allDay: true,
        ),
      ],
    );
    repository = PhoneCalendarRepository(db, service: phone);
  });

  tearDown(() => db.close());

  test('shows nothing until it is on and allowed', () async {
    expect(await repository.items(from, to), isEmpty);
    await repository.saveSettings(const PhoneCalendarSettings(on: true));
    expect(await repository.items(from, to), isEmpty);
    expect(phone.reads, isEmpty);
    expect(await repository.calendars(), isEmpty);
  });

  test('asks once, and not again after a no for good', () async {
    expect(await repository.askForAccess(), CalendarAccess.allowed);
    expect(await repository.askForAccess(), CalendarAccess.allowed);
    expect(phone.asked, 1);

    phone
      ..allowed = CalendarAccess.denied
      ..answer = CalendarAccess.allowed;
    expect(await repository.askForAccess(), CalendarAccess.denied);
    expect(phone.asked, 1);
  });

  test('reads the events of the calendars shown', () async {
    phone.allowed = CalendarAccess.allowed;
    await repository.saveSettings(const PhoneCalendarSettings(on: true));

    var items = await repository.items(from, to);
    expect(items.map((item) => item.title), ['Org meeting', 'Holiday']);
    expect(phone.reads.single, (from, to));

    await repository.saveSettings(
      const PhoneCalendarSettings(on: true, choices: {'2': false, '3': true}),
    );
    items = await repository.items(from, to);
    expect(items.map((item) => item.title), ['Org meeting', "Ana's birthday"]);

    await repository.open(items.first);
    expect(phone.shown, ['a']);
  });

  test('holidays the planner shows by itself are not there twice', () async {
    phone
      ..allowed = CalendarAccess.allowed
      ..calendarList.add(
        const PhoneCalendar(
          id: '4',
          name: 'Holidays in Philippines',
          color: 0xFF0B8043,
        ),
      )
      ..eventList.add(
        PhoneEvent(
          id: 'd',
          calendarId: '4',
          title: "New Year's Day",
          start: DateTime(2027, 1, 1),
          end: DateTime(2027, 1, 2),
          allDay: true,
        ),
      );
    const on = PhoneCalendarSettings(on: true);
    await repository.saveSettings(on);
    Future<List<String>> titles() async => [
      for (final item in await repository.items(from, to)) item.title,
    ];
    expect(await titles(), contains("New Year's Day"));

    final planner = PlannerRepository(db);
    await planner.saveHolidays(const HolidaySettings(on: true));
    // The school's own holidays stay.
    expect(await titles(), ['Org meeting', 'Holiday']);

    // Who wants them twice can have them.
    await repository.saveSettings(on.copyWith(choices: {'4': true}));
    expect(await titles(), contains("New Year's Day"));
  });

  test('settings are kept, watched, and left out of backups', () async {
    final seen = <bool>[];
    final subscription = repository.watchSettings().listen(
      (settings) => seen.add(settings.on),
    );
    await pumpEventQueue();
    await repository.saveSettings(
      const PhoneCalendarSettings(on: true, choices: {'1': false}),
    );
    await pumpEventQueue();
    await subscription.cancel();
    expect(seen, [false, true]);
    expect((await repository.settings()).choices, {'1': false});

    final backup = await SettingsRepository(db).userSettings();
    expect(backup.keys, isNot(contains(PhoneCalendarRepository.key)));
    expect('$backup', isNot(contains('choices')));
  });
}
