import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/phone_calendar_repository.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/services/phone_calendar_service.dart';
import 'package:lockin_z/domain/models/holiday_settings.dart';
import 'package:lockin_z/domain/models/phone_calendar.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/repeat.dart';
import 'package:lockin_z/ui/core/color_choice.dart';
import 'package:lockin_z/ui/planner/widgets/month_calendar.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/database.dart';
import '../../helpers/phone_calendar.dart';
import '../../helpers/phone_region.dart';
import '../../helpers/planner.dart';
import '../../helpers/reminders.dart';

/// A Monday.
final _now = DateTime(2027, 4, 5, 6);

/// Araw ng Kagitingan, that week's Friday.
final _kagitingan = DateTime(2027, 4, 9);

Future<FakeReminders> _pump(
  WidgetTester tester,
  AppDatabase db, {
  DateTime? day,
  bool here = true,
  PhoneCalendarRepository? phoneCalendar,
  Size size = const Size(1280, 800),
}) => pumpPlanner(
  tester,
  db,
  day: day,
  clock: () => _now,
  phoneRegion: FakePhoneRegion(isPhilippines: here),
  phoneCalendar: phoneCalendar,
  size: size,
);

/// Math at 8 on Fridays, with a reminder half an hour before.
Future<void> _addMath(AppDatabase db) => PlannerRepository(db).add(
  PlanItem(
    id: '',
    title: 'Math',
    kind: PlanKind.lesson,
    startsAt: DateTime(2027, 4, 2, 8).toUtc(),
    repeat: Repeat.weekly,
    remindBefore: const Duration(minutes: 30),
    createdAt: _now.toUtc(),
    updatedAt: _now.toUtc(),
  ),
);

void main() {
  /// Whether [reminders] has one for the class on [day].
  bool remindsOn(FakeReminders reminders, DateTime day) => reminders
      .scheduled
      .values
      .any((reminder) => DateUtils.isSameDay(reminder.at.toLocal(), day));

  final offer = find.text('Show Philippine holidays?');

  testWidgetsWithDatabase('are offered once where they are, and quiet the '
      'classes on them', (tester, db) async {
    await _addMath(db);
    final reminders = await _pump(tester, db, day: _kagitingan);
    await settle(tester);
    expect(offer, findsOneWidget);
    expect(find.text('Araw ng Kagitingan'), findsNothing);
    expect(remindsOn(reminders, _kagitingan), isTrue);

    await tester.tap(find.text('Show them'));
    await settle(tester);
    expect(offer, findsNothing);
    expect(
      find.textContaining('Holidays are in your calendar'),
      findsOneWidget,
    );
    // On its day, and as what's next.
    expect(find.text('Araw ng Kagitingan'), findsNWidgets(2));
    expect(find.text('Regular holiday'), findsOneWidget);
    expect(find.text('Next holiday'), findsOneWidget);
    expect(find.text('In 4 days'), findsOneWidget);
    // The class is off, and says so.
    expect(inRow('Math', 'No class · Class'), findsOneWidget);
    expect(remindsOn(reminders, _kagitingan), isFalse);
    expect(remindsOn(reminders, DateTime(2027, 4, 16)), isTrue);

    final kept = await PlannerRepository(db).holidays();
    expect((kept.on, kept.asked), (true, true));
  });

  testWidgetsWithDatabase('no is an answer, and they can still be turned '
      'on', (tester, db) async {
    await _pump(tester, db, day: _kagitingan);
    await settle(tester);
    await tester.tap(find.text('Not now'));
    await settle(tester);
    expect(offer, findsNothing);
    expect(find.text('Araw ng Kagitingan'), findsNothing);
    final kept = await PlannerRepository(db).holidays();
    expect((kept.on, kept.asked), (false, true));

    await openFromMenu(tester, 'Philippine holidays');
    expect(find.text('Which ones'), findsNothing);
    await tester.tap(find.text('Show them in the calendar'));
    await settle(tester);
    expect(find.text('Which ones'), findsOneWidget);
    // The boxes to tick end where the switches over them do.
    expect(
      tester.getCenter(find.byType(Checkbox).first).dx + Checkbox.width / 2,
      tester.getRect(find.byType(Switch).first).right,
    );
    await tester.tapAt(const Offset(20, 20));
    await settle(tester);
    expect(find.text('Araw ng Kagitingan'), findsNWidgets(2));

    // Off again, and not asked again.
    await openFromMenu(tester, 'Philippine holidays');
    await tester.tap(find.text('Show them in the calendar'));
    await settle(tester);
    await tester.tapAt(const Offset(20, 20));
    await settle(tester);
    expect(find.text('Araw ng Kagitingan'), findsNothing);
    expect(find.text('Next holiday'), findsNothing);
    expect(offer, findsNothing);
  });

  testWidgetsWithDatabase('are not offered elsewhere', (tester, db) async {
    await _pump(tester, db, here: false);
    await settle(tester);
    expect(offer, findsNothing);
  });

  testWidgetsWithDatabase('one can be hidden, or have class on it', (
    tester,
    db,
  ) async {
    await _addMath(db);
    await PlannerRepository(db).saveHolidays(const HolidaySettings(on: true));
    final reminders = await _pump(tester, db, day: _kagitingan);
    await settle(tester);
    expect(remindsOn(reminders, _kagitingan), isFalse);

    // The one on the day: what it is, not the form of an entry.
    await tester.tap(find.text('Regular holiday'));
    await settle(tester);
    expect(
      find.text('Day of Valor\nFriday, April 9, 2027\nRegular holiday'),
      findsOneWidget,
    );
    expect(find.text('Save'), findsNothing);
    await tester.tap(find.text('No class that day'));
    await settle(tester);
    expect(remindsOn(reminders, _kagitingan), isTrue);

    // All of them are a tap away.
    await tester.tap(find.text('All Philippine holidays'));
    await settle(tester);
    expect(find.text('Which ones'), findsOneWidget);
    expect(find.text('Fri, Apr 9, 2027 · Classes stay on'), findsOneWidget);
    expect(find.bySemanticsLabel('Show Labor Day'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Show Araw ng Kagitingan'));
    await settle(tester);
    await tester.tapAt(const Offset(20, 20));
    await settle(tester);
    expect(find.text('Araw ng Kagitingan'), findsNothing);
    // The next one takes its place.
    expect(find.text('Labor Day'), findsOneWidget);
    final kept = await PlannerRepository(db).holidays();
    expect(kept.hidden, {'kagitingan'});
    expect(kept.dayOff, {'kagitingan': false});
  });

  testWidgetsWithDatabase('a date that is not declared yet says so, and '
      'keeps classes on', (tester, db) async {
    // The Monday Eid'l Adha is expected on.
    final eid = DateTime(2027, 5, 17);
    await PlannerRepository(db).add(
      PlanItem(
        id: '',
        title: 'Art',
        kind: PlanKind.lesson,
        startsAt: DateTime(2027, 4, 5, 10).toUtc(),
        repeat: Repeat.weekly,
        createdAt: _now.toUtc(),
        updatedAt: _now.toUtc(),
      ),
    );
    await PlannerRepository(db).saveHolidays(const HolidaySettings(on: true));
    await _pump(tester, db, day: eid);
    await settle(tester);
    expect(find.text('Regular holiday · Not declared yet'), findsOneWidget);
    expect(find.textContaining('No class ·'), findsNothing);

    await tester.tap(find.text("Eid'l Adha"));
    await settle(tester);
    expect(
      find.text("This date isn't declared yet, and may change."),
      findsOneWidget,
    );
    await tester.tap(find.text('No class that day'));
    await settle(tester);
    await tester.tapAt(const Offset(20, 20));
    await settle(tester);
    expect(inRow('Art', 'No class · Class'), findsOneWidget);
  });

  testWidgetsWithDatabase('their color can be changed, and classes left on '
      'for all', (tester, db) async {
    await _addMath(db);
    await PlannerRepository(db).saveHolidays(const HolidaySettings(on: true));
    await _pump(tester, db, day: _kagitingan);
    await settle(tester);
    bool isDayOff() => tester
        .widget<MonthCalendar>(find.byType(MonthCalendar))
        .isDayOff!(_kagitingan);
    expect(isDayOff(), isTrue);

    await openFromMenu(tester, 'Philippine holidays');
    await tester.tap(find.widgetWithText(ListTile, 'Color'));
    await settle(tester);
    await tester.tap(
      find
          .byWidgetPredicate(
            (widget) => widget is ColorDot && widget.color == 0xFF00796B,
          )
          .last,
    );
    await settle(tester);
    await tester.tap(find.text('No class on holidays'));
    await settle(tester);
    await tester.tapAt(const Offset(20, 20));
    await settle(tester);
    // There's class, so the day isn't free.
    expect(isDayOff(), isFalse);
    expect(find.textContaining('No class ·'), findsNothing);
    expect(find.text('Araw ng Kagitingan'), findsNWidgets(2));
    expect((await PlannerRepository(db).holidays()).color, 0xFF00796B);
  });

  testWidgetsWithDatabase("the phone's calendar of them doesn't show too", (
    tester,
    db,
  ) async {
    final phone = PhoneCalendarRepository(
      db,
      service: FakePhoneCalendar(
        allowed: CalendarAccess.allowed,
        calendars: [
          const PhoneCalendar(
            id: '1',
            name: 'Holidays in Philippines',
            color: 0xFF0B8043,
          ),
        ],
        events: [
          PhoneEvent(
            id: 'a',
            calendarId: '1',
            title: 'The Day of Valor',
            start: _kagitingan,
            end: DateTime(2027, 4, 10),
            allDay: true,
          ),
        ],
      ),
    );
    await phone.saveSettings(const PhoneCalendarSettings(on: true));
    await _pump(tester, db, day: _kagitingan, phoneCalendar: phone);
    await settle(tester);
    expect(find.text('The Day of Valor'), findsOneWidget);

    await tester.tap(find.text('Show them'));
    await settle(tester);
    expect(find.text('The Day of Valor'), findsNothing);
    expect(find.text('Araw ng Kagitingan'), findsNWidgets(2));

    // The sheet says why.
    await openFromMenu(tester, "Your tablet's calendar");
    expect(find.text('LockIn Z already shows these.'), findsOneWidget);
    await tester.tap(find.text('Holidays in Philippines'));
    await settle(tester);
    await tester.tapAt(const Offset(20, 20));
    await settle(tester);
    expect(find.text('The Day of Valor'), findsOneWidget);
  });

  testWidgetsWithDatabase('are not in the menu elsewhere, unless they were '
      'turned on before', (tester, db) async {
    final item = find.text('Philippine holidays');
    Future<void> openMenu({required bool here}) async {
      await tester.pumpWidget(const SizedBox());
      await _pump(tester, db, here: here);
      await settle(tester);
      await tester.tap(find.byTooltip('More'));
      await tester.pumpAndSettle();
      expect(find.text('Kinds and colors'), findsOneWidget);
    }

    await openMenu(here: false);
    expect(item, findsNothing);
    await openMenu(here: true);
    expect(item, findsOneWidget);

    // Who had them can still turn them off abroad, and on again.
    final planner = PlannerRepository(db);
    await planner.saveHolidays(const HolidaySettings(on: true));
    await openMenu(here: false);
    expect(item, findsOneWidget);
    await planner.saveHolidays(const HolidaySettings(asked: true));
    await openMenu(here: false);
    expect(item, findsOneWidget);
  });

  testWidgetsWithDatabase('phones have them in the menu', (tester, db) async {
    await _pump(tester, db, size: const Size(360, 800));
    await settle(tester);
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Philippine holidays'));
    await settle(tester);
    expect(find.text('Show them in the calendar'), findsOneWidget);
  });
}
