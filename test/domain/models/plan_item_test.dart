import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/plan_item.dart';

void main() {
  // A Monday class, 9 to 10:30 in local time.
  final monday = DateTime(2026, 12, 21, 9);
  PlanItem item({bool weekly = false}) => PlanItem(
    id: 'a',
    title: 'Biology',
    kind: PlanKind.lesson,
    startsAt: monday.toUtc(),
    endsAt: monday.add(const Duration(minutes: 90)).toUtc(),
    repeatsWeekly: weekly,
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
}
