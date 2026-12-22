import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/days_off.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/repeat.dart';

void main() {
  // Biology, every Monday at 9.
  final monday = DateTime(2026, 12, 21, 9);
  PlanItem item(
    String title,
    PlanKind kind,
    DateTime startsAt, {
    DateTime? endsAt,
    bool allDay = false,
    Repeat? repeat,
    String? subjectId,
  }) => PlanItem(
    id: title,
    title: title,
    kind: kind,
    startsAt: startsAt.toUtc(),
    endsAt: endsAt?.toUtc(),
    allDay: allDay,
    repeat: repeat,
    subjectId: subjectId,
    createdAt: DateTime.utc(2026),
    updatedAt: DateTime.utc(2026),
  );
  final biology = item(
    'Biology',
    PlanKind.lesson,
    monday,
    repeat: Repeat.weekly,
    subjectId: 'bio',
  );
  PlanItem dayOff(
    DateTime startsAt, {
    DateTime? endsAt,
    bool allDay = true,
    Repeat? repeat,
    String? subjectId,
  }) => item(
    'No class',
    PlanKind.dayOff,
    startsAt,
    endsAt: endsAt,
    allDay: allDay,
    repeat: repeat,
    subjectId: subjectId,
  );

  test('a day off stops the classes on its day, and nothing else', () {
    final off = dayOff(DateTime(2026, 12, 21));
    final exam = item('Midterm', PlanKind.exam, monday);
    final daysOff = DaysOff([biology, exam, off]);
    expect(daysOff.cancels(biology, DateTime(2026, 12, 21)), isTrue);
    expect(daysOff.cancels(biology, DateTime(2026, 12, 28)), isFalse);
    expect(daysOff.cancels(exam, DateTime(2026, 12, 21)), isFalse);
    expect(daysOff.cancels(off, DateTime(2026, 12, 21)), isFalse);
    expect(daysOff.wholeDay(DateTime(2026, 12, 21)), off);
    expect(daysOff.wholeDay(DateTime(2026, 12, 22)), isNull);

    // A kind the user says is off too.
    final stopping = PlanKind.exam.copyWith(stopsOnDaysOff: true);
    expect(
      daysOff.cancels(exam.copyWith(kind: stopping), DateTime(2026, 12, 21)),
      isTrue,
    );
  });

  test('a break lasts until its last day, and a holiday comes every year', () {
    final christmas = dayOff(
      DateTime(2026, 12, 19),
      repeat: Repeat(every: RepeatEvery.day, until: DateTime(2027, 1, 3)),
    );
    expect(christmas.lastDate, DateTime(2027, 1, 3));
    final daysOff = DaysOff([christmas]);
    expect(daysOff.cancels(biology, DateTime(2026, 12, 28)), isTrue);
    expect(daysOff.cancels(biology, DateTime(2027, 1, 4)), isFalse);

    final holiday = dayOff(
      DateTime(2026, 6, 12),
      repeat: const Repeat(every: RepeatEvery.year),
    );
    expect(holiday.lastDate, isNull);
    // June 12, 2028 is a Monday.
    expect(DaysOff([holiday]).cancels(biology, DateTime(2028, 6, 12)), isTrue);
    expect(DaysOff([holiday]).cancels(biology, DateTime(2028, 6, 19)), isFalse);
  });

  test('part of a day off stops what starts while it lasts', () {
    final day = DateTime(2026, 12, 21);
    final afternoon = item(
      'Chemistry',
      PlanKind.lesson,
      DateTime(2026, 12, 21, 13),
    );
    final fromNoon = DaysOff([
      dayOff(DateTime(2026, 12, 21, 12), allDay: false),
    ]);
    expect(fromNoon.cancels(biology, day), isFalse);
    expect(fromNoon.cancels(afternoon, day), isTrue);
    expect(fromNoon.wholeDay(day), isNull);

    final morning = DaysOff([
      dayOff(
        DateTime(2026, 12, 21, 7),
        endsAt: DateTime(2026, 12, 21, 13),
        allDay: false,
      ),
    ]);
    expect(morning.cancels(biology, day), isTrue);
    expect(morning.cancels(afternoon, day), isFalse);
    // Something all day isn't off for part of it.
    final trip = item('Field trip', PlanKind.lesson, day, allDay: true);
    expect(morning.cancels(trip, day), isFalse);
  });

  test("a day off for a subject stops that subject's classes alone", () {
    final day = DateTime(2026, 12, 21);
    final daysOff = DaysOff([dayOff(day, subjectId: 'bio')]);
    expect(daysOff.cancels(biology, day), isTrue);
    expect(daysOff.cancels(biology.copyWith(subjectId: 'chem'), day), isFalse);
    expect(daysOff.cancels(biology.copyWith(subjectId: null), day), isFalse);
    expect(daysOff.wholeDay(day), isNull);
  });

  test('a day shows days off first, then all-day entries, then by time', () {
    final day = DateTime(2026, 12, 21);
    final items = [
      item('Study', PlanKind.study, DateTime(2026, 12, 21, 19)),
      item('Fair', PlanKind.event, day, allDay: true),
      biology,
      item('Quiz', PlanKind.exam, monday),
      dayOff(day),
      item('Tomorrow', PlanKind.event, DateTime(2026, 12, 22), allDay: true),
    ];
    expect(DaysOff.inOrder(items, day).map((item) => item.title), [
      'No class',
      'Fair',
      'Biology',
      'Quiz',
      'Study',
    ]);
  });
}
