import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/domain/models/day_reminder.dart';
import 'package:lockin_z/domain/models/holiday_settings.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/repeat.dart';

void main() {
  late AppDatabase db;
  late PlannerRepository planner;
  final now = DateTime.utc(2027, 1, 4, 6);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    planner = PlannerRepository(db);
  });
  tearDown(() => db.close());

  PlanItem item({bool allDay = true, Duration? before}) => PlanItem(
    id: '',
    title: 'Project',
    kind: PlanKind.due,
    startsAt: DateTime(2027, 1, 6).toUtc(),
    allDay: allDay,
    remindBefore: before,
    createdAt: now,
    updatedAt: now,
  );

  test('a reminder of a whole day keeps its time', () async {
    final before = const DayReminder(1, minute: 19 * 60 + 5).before;
    final added = await planner.add(item(before: before));
    expect((await planner.items()).single.remindBefore, before);
    final onTheDay = const DayReminder(0, minute: 15).before;
    await planner.update(added.copyWith(remindBefore: onTheDay));
    expect((await planner.items()).single.remindBefore, onTheDay);
  });

  test('what is deleted can be put back just as it was', () async {
    final added = await planner.add(
      item(allDay: false, before: const Duration(minutes: 30)).copyWith(
        note: 'Room 204',
        alarm: true,
        endsAt: DateTime(2027, 1, 6, 1).toUtc(),
        repeat: Repeat(
          every: RepeatEvery.week,
          interval: 2,
          weekdays: const {3},
          until: DateTime(2027, 5, 5),
        ),
      ),
    );
    Future<Object?> saved() async => (await planner.toJson()).single;
    final before = await saved();
    await planner.delete(added.id);
    expect(await planner.items(), isEmpty);
    await planner.putBack(added);
    expect(await saved(), before);
    // Twice makes no second one.
    await planner.putBack(added);
    expect(await saved(), before);
  });

  test('a new kind keeps everything picked for it', () async {
    final kind = await planner.saveKind(
      const PlanKind(
        id: '',
        label: 'Suspension',
        color: 0xFF1E5BD8,
        isDayOff: true,
        stopsOnDaysOff: true,
        canBeDone: true,
        isDeadline: true,
        hidden: true,
      ),
    );
    final kept = (await planner.kinds()).singleWhere(
      (kept) => kept.id == kind.id,
    );
    expect(kept.toJson(), {...kind.toJson(), 'id': kind.id});
    expect(kept.label, 'Suspension');
    expect([
      kept.isDayOff,
      kept.stopsOnDaysOff,
      kept.canBeDone,
      kept.isDeadline,
      kept.hidden,
    ], everyElement(isTrue));
  });

  test('one from before it had a time comes in the morning, not at '
      'midnight', () async {
    Future<Duration?> read(int minutes, {bool allDay = true}) async {
      await db.delete(db.planItems).go();
      final added = await planner.add(
        item(allDay: allDay, before: Duration.zero),
      );
      await (db.update(db.planItems)..where((row) => row.id.equals(added.id)))
          .write(PlanItemsCompanion(remindBefore: Value(minutes)));
      return (await planner.items()).single.remindBefore;
    }

    expect(await read(0), const DayReminder(0).before);
    expect(await read(24 * 60), const DayReminder(1).before);
    // 10 minutes before midnight, as it said.
    expect(await read(10), const Duration(minutes: 10));
    // What starts at a time is as it was.
    expect(await read(0, allDay: false), Duration.zero);
    expect(await read(24 * 60, allDay: false), const Duration(days: 1));
  });

  test('a backup brings them back, within a year and the day', () async {
    final before = const DayReminder(0, minute: 7 * 60).before;
    final timed = await planner.add(
      item(allDay: false, before: const Duration(minutes: 5)),
    );
    await planner.add(item(before: before));
    final json = (await planner.toJson()).cast<Map<String, Object?>>();

    Future<List<Duration?>> restored(int? spoiled) async {
      final other = AppDatabase(NativeDatabase.memory());
      final there = PlannerRepository(other);
      await there.restore([
        for (final row in json)
          spoiled == null ? row : {...row, 'remindBefore': spoiled},
      ]);
      final items = await there.items();
      await other.close();
      return [
        items.singleWhere((item) => item.id == timed.id).remindBefore,
        items.singleWhere((item) => item.id != timed.id).remindBefore,
      ];
    }

    expect(await restored(null), [const Duration(minutes: 5), before]);
    expect(await restored(-600), [
      Duration.zero,
      const DayReminder(0, minute: 600).before,
    ]);
    expect(await restored(-(1 << 40)), [
      Duration.zero,
      const DayReminder(0, minute: 1439).before,
    ]);
    const year = Duration(days: 366);
    expect(await restored(1 << 40), [year, DayReminder.fixed(year)]);
  });

  test('a newer backup also takes away what was removed since', () async {
    final added = await planner.add(
      item(
        allDay: false,
        before: const Duration(minutes: 5),
      ).copyWith(endsAt: DateTime(2027, 1, 6, 2).toUtc()),
    );
    final json = (await planner.toJson()).cast<Map<String, Object?>>().single;
    final newer = {
      ...json,
      'endsAt': null,
      'remindBefore': null,
      'updatedAt': now.add(const Duration(days: 1)).toIso8601String(),
    };

    await planner.restore([newer]);

    final restored = (await planner.items()).single;
    expect(restored.id, added.id);
    expect(restored.updatedAt.isAfter(added.updatedAt), isTrue);
    expect((restored.endsAt, restored.remindBefore), (null, null));
  });

  group('holidays', () {
    setUp(() => planner = PlannerRepository(db, clock: () => now));

    test('come among the entries, earliest first, once turned on', () async {
      final seen = <List<String>>[];
      final watching = planner.watchItems().listen(
        (items) => seen.add([
          for (final item in items)
            if (item.firstDate.year == 2027 && item.firstDate.month < 4)
              item.title,
        ]),
      );
      await planner.add(item());
      await pumpEventQueue();
      expect(seen.last, ['Project']);

      await planner.saveHolidays(const HolidaySettings(on: true));
      await pumpEventQueue();
      const all = [
        "New Year's Day",
        'Project',
        'Chinese New Year',
        'EDSA People Power Revolution Anniversary',
        "Eid'l Fitr",
        'Maundy Thursday',
        'Good Friday',
        'Black Saturday',
      ];
      expect(seen.last, all);
      expect([
        for (final item in await planner.items())
          if (item.firstDate.year == 2027 && item.firstDate.month < 4)
            item.title,
      ], all);
      // As they're watched.
      final items = await planner.items();
      for (var i = 1; i < items.length; i++) {
        expect(items[i].startsAt.isBefore(items[i - 1].startsAt), isFalse);
      }

      await planner.saveHolidays(const HolidaySettings());
      await pumpEventQueue();
      expect(seen.last, ['Project']);
      await watching.cancel();
    });

    test('are never kept, changed or backed up as entries', () async {
      await planner.saveHolidays(const HolidaySettings(on: true));
      final holiday = (await planner.items()).first;
      await planner.update(holiday.copyWith(title: 'Mine'));
      await planner.setDone(holiday.id, true);
      await planner.delete(holiday.id);
      expect((await planner.items()).first.title, holiday.title);
      expect(await db.select(db.planItems).get(), isEmpty);
      expect(await planner.toJson(), isEmpty);
    });

    test('choices that are damaged are the first ones again', () async {
      for (final value in ['', '{', '[]', '7', '{"on":"yes"}']) {
        await db
            .into(db.settings)
            .insertOnConflictUpdate(
              SettingRow(key: PlannerRepository.holidaysKey, value: value),
            );
        expect(await planner.holidays(), const HolidaySettings());
        expect(await planner.items(), isEmpty);
      }
    });
  });
}
