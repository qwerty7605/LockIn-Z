import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/domain/models/day_reminder.dart';
import 'package:lockin_z/domain/models/plan_item.dart';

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
}
