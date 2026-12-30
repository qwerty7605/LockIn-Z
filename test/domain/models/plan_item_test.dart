import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/repeat.dart';

void main() {
  // A Monday class, 9 to 10:30 in local time.
  final monday = DateTime(2026, 12, 21, 9);
  PlanItem item({bool weekly = false}) => PlanItem(
    id: 'a',
    title: 'Biology',
    kind: PlanKind.lesson,
    startsAt: monday.toUtc(),
    endsAt: monday.add(const Duration(minutes: 90)).toUtc(),
    repeat: weekly ? Repeat.weekly : null,
    createdAt: monday.toUtc(),
    updatedAt: monday.toUtc(),
  );

  test('a one-time entry is on its own day only', () {
    expect(item().occursOn(DateTime(2026, 12, 21)), isTrue);
    expect(item().occursOn(DateTime(2026, 12, 28)), isFalse);
  });

  test('a weekly entry is on the same weekday from its first day on', () {
    final weekly = item(weekly: true);
    expect(weekly.occursOn(DateTime(2026, 12, 14)), isFalse);
    expect(weekly.occursOn(DateTime(2027, 1, 4)), isTrue);
    expect(weekly.occursOn(DateTime(2027, 1, 5)), isFalse);
    expect(
      weekly.startOn(DateTime(2027, 1, 4)),
      DateTime(2027, 1, 4, 9).toUtc(),
    );
    expect(
      weekly.endOn(DateTime(2027, 1, 4)),
      DateTime(2027, 1, 4, 10, 30).toUtc(),
    );
    expect(
      weekly
          .startsBetween(
            DateTime(2027, 1, 1).toUtc(),
            DateTime(2027, 1, 19).toUtc(),
          )
          .toList(),
      [
        DateTime(2027, 1, 4, 9).toUtc(),
        DateTime(2027, 1, 11, 9).toUtc(),
        DateTime(2027, 1, 18, 9).toUtc(),
      ],
    );
  });

  test('a class on two weekdays until the end of term', () {
    final twice = item().copyWith(
      repeat: Repeat(
        every: RepeatEvery.week,
        weekdays: const {DateTime.monday, DateTime.thursday},
        until: DateTime(2027, 1, 7),
      ),
    );
    expect(twice.occursOn(DateTime(2026, 12, 24)), isTrue);
    expect(twice.occursOn(DateTime(2026, 12, 25)), isFalse);
    expect(twice.occursOn(DateTime(2027, 1, 7)), isTrue);
    expect(twice.occursOn(DateTime(2027, 1, 11)), isFalse);
    expect(
      twice.startsBetween(
        DateTime(2026, 12, 21, 12).toUtc(),
        DateTime(2027, 2, 1).toUtc(),
      ),
      [
        DateTime(2026, 12, 24, 9).toUtc(),
        DateTime(2026, 12, 28, 9).toUtc(),
        DateTime(2026, 12, 31, 9).toUtc(),
        DateTime(2027, 1, 4, 9).toUtc(),
        DateTime(2027, 1, 7, 9).toUtc(),
      ],
    );
  });

  test('kinds are kept as JSON, the built-in ones always there', () {
    final org = const PlanKind(
      id: 'org',
      label: 'Org meeting',
      color: 0xFF00796B,
      isDeadline: true,
      hidden: true,
    );
    expect(PlanKind.fromJson(org.toJson())!.sameAs(org), isTrue);
    expect(PlanKind.fromJson({'id': '', 'label': 'x', 'color': 1}), isNull);
    expect(PlanKind.fromJson('exam'), isNull);

    final kinds = PlanKind.listFromJson([
      org.toJson(),
      PlanKind.exam.copyWith(label: 'Long test').toJson(),
      'damaged',
    ]);
    expect(kinds.map((kind) => kind.id), [
      'org',
      'exam',
      'lesson',
      'due',
      'study',
      'event',
      'todo',
      'dayOff',
    ]);
    expect(kinds[1].label, 'Long test');
    expect(kinds[1].isDeadline, isTrue);
    expect(PlanKind.listFromJson(null), PlanKind.builtIn);
    // The same kind, renamed, is still that kind.
    expect(kinds[1], PlanKind.exam);
    expect(kinds[1].sameAs(PlanKind.exam), isFalse);
  });

  test("kinds kept before there were days off stop as the app's own do", () {
    PlanKind kept(String id) =>
        PlanKind.fromJson({'id': id, 'label': 'Kept', 'color': 1})!;
    expect(kept('lesson').stopsOnDaysOff, isTrue);
    expect(kept('exam').stopsOnDaysOff, isFalse);
    expect(kept('lab').stopsOnDaysOff, isFalse);
    expect(kept('lab').isDayOff, isFalse);
    // What the user picks is kept, either way.
    for (final kind in [
      PlanKind.lesson.copyWith(stopsOnDaysOff: false),
      PlanKind.exam.copyWith(stopsOnDaysOff: true),
      PlanKind.dayOff.copyWith(isDayOff: false),
      PlanKind.event.copyWith(isDayOff: true),
    ]) {
      expect(PlanKind.fromJson(kind.toJson())!.sameAs(kind), isTrue);
    }
  });

  test('a kind is said once when the entry is called the same', () {
    expect(item().titleWithKind(' · '), 'Class · Biology');
    expect(item().copyWith(title: 'Class').titleWithKind(': '), 'Class');
  });
}
