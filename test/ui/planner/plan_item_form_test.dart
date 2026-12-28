import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/day_reminder.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/repeat.dart';
import 'package:lockin_z/domain/models/subject.dart';
import 'package:lockin_z/ui/planner/view_models/plan_item_form.dart';

void main() {
  // A Tuesday.
  final today = DateTime(2027, 1, 12);
  late DateTime now;

  setUp(() => now = DateTime(2027, 1, 12, 13, 45));

  PlanItemForm form({
    PlanItem? item,
    DateTime? day,
    int? start,
    PlanKind? kind,
    bool allDay = false,
    Duration? remindBefore,
    bool ring = false,
    List<Subject> subjects = const [],
  }) => PlanItemForm(
    item: item,
    day: day ?? today,
    start: start,
    kind: kind,
    allDay: allDay,
    remindBefore: remindBefore,
    ring: ring,
    kinds: PlanKind.builtIn,
    subjects: subjects,
    clock: () => now,
  );

  PlanItem entry({
    required DateTime start,
    DateTime? end,
    bool allDay = false,
    Repeat? repeat,
    Duration? remindBefore,
    bool alarm = false,
    bool done = false,
  }) => PlanItem(
    id: 'a',
    title: 'Biology quiz',
    kind: PlanKind.study,
    startsAt: start.toUtc(),
    endsAt: end?.toUtc(),
    allDay: allDay,
    repeat: repeat,
    remindBefore: remindBefore,
    alarm: alarm,
    done: done,
    createdAt: today,
    updatedAt: today,
  );

  const half = Duration(minutes: 30);
  int at(int hour, [int minute = 0]) => hour * 60 + minute;

  group('a new entry', () {
    test('starts at the next whole hour today, and at 9 on other days', () {
      expect((form().start, form().end), (at(14), at(15)));
      final other = form(day: DateTime(2027, 1, 13));
      expect((other.start, other.end), (at(9), at(10)));
    });

    test('stays on today in the last hour before midnight', () {
      for (final (minute, start) in [(0, 5), (22, 25), (55, 59), (59, 59)]) {
        now = DateTime(2027, 1, 12, 23, minute);
        final late = form();
        expect(late.start, at(23, start), reason: '$now');
        expect(late.entered().firstDate, today);
        expect(late.entered().startsAt.isBefore(now.toUtc()), isFalse);
        // An hour long, over midnight.
        expect(
          late.entered().endsAt!.difference(late.entered().startsAt),
          const Duration(hours: 1),
        );
      }
    });

    test('without a title is called what its subject or kind is', () {
      final math = Subject(id: 'm', name: 'Math', color: 0xFF000000);
      final exam = form(kind: PlanKind.exam, subjects: [math]);
      expect(exam.entered(title: '  ').title, 'Exam');
      exam.pickSubject('m');
      expect(exam.entered().title, 'Math');
      expect(exam.entered(title: 'Midterms').title, 'Midterms');
      exam.pickKind(PlanKind.dayOff);
      expect(exam.entered().title, 'No class');
    });
  });

  group('when it ends', () {
    test('may be after midnight, up to half a day later', () {
      final night = form(start: at(21));
      night.pickEnd(at(0));
      expect((night.endProblem, night.endsNextDay), (null, true));
      expect(night.entered().endsAt, DateTime(2027, 1, 13).toUtc());
      night.pickEnd(at(9));
      expect(night.endProblem, isNull);
      expect(night.entered().endsAt, DateTime(2027, 1, 13, 9).toUtc());
      expect(night.canSave, isTrue);
    });

    test('is wrong when AM and PM are mixed up', () {
      // Up to half a day long, as it was meant, whatever hour it starts.
      for (var start = 0; start < 24; start++) {
        for (var length = 1; length < 12; length++) {
          final mixed = form(start: at(start));
          mixed.pickEnd(at((start + length) % 24));
          expect(mixed.endProblem, isNull);
          mixed.pickEnd(at((start + length + 12) % 24));
          final end = (start + length + 12) % 24;
          // On the same day it's only a long one.
          expect(
            mixed.endProblem,
            end > start ? null : EndProblem.before,
            reason: 'from $start to $end',
          );
        }
      }
    });

    test('is wrong when it is when it starts, and stops a save', () {
      final wrong = form(start: at(10));
      wrong.pickEnd(at(10));
      expect(wrong.endProblem, EndProblem.sameTime);
      expect(wrong.canSave, isFalse);
      wrong.pickEnd(null);
      expect((wrong.endProblem, wrong.canSave), (null, true));
      expect(wrong.entered().endsAt, isNull);
      wrong.pickEnd(at(9));
      expect(wrong.endProblem, EndProblem.before);
      // All day there's no end to be wrong.
      wrong.setAllDay(true);
      expect((wrong.endProblem, wrong.canSave), (null, true));
      expect(wrong.entered().endsAt, isNull);
    });

    test('moves with when it starts, also over midnight', () {
      final late = form(start: at(20));
      late.pickEnd(at(22, 30));
      late.pickStart(at(22));
      expect((late.end, late.endsNextDay), (at(0, 30), true));
      late.pickStart(at(8));
      expect((late.end, late.endsNextDay), (at(10, 30), false));
      // A wrong one stays as it was picked, and may be right now.
      late.pickEnd(at(7));
      late.pickStart(at(6));
      expect((late.end, late.endProblem), (at(7), null));
    });

    test('is kept for one that went on after midnight', () {
      final old = entry(
        start: DateTime(2027, 1, 12, 21),
        end: DateTime(2027, 1, 13),
      );
      final same = form(item: old);
      expect((same.start, same.end), (at(21), at(0)));
      expect(same.entered(title: old.title).endsAt, old.endsAt);
    });
  });

  test('something for the whole day has times once it no longer is', () {
    final day = form(item: entry(start: today, allDay: true));
    day.setAllDay(false);
    expect(day.entered().startsAt, DateTime(2027, 1, 12, 9).toUtc());
    expect(day.entered().endsAt, DateTime(2027, 1, 12, 10).toUtc());
  });

  test("can't stop repeating before it first happens", () {
    final weekly = form();
    weekly.pickEvery(RepeatEvery.week);
    expect(weekly.repeat!.weekdays, {DateTime.tuesday});
    weekly.pickUntil(DateTime(2027, 1, 20));
    expect(weekly.stopsBeforeStart, isFalse);
    // Its first Friday is the 15th.
    weekly
      ..toggleWeekday(DateTime.friday)
      ..toggleWeekday(DateTime.tuesday)
      ..pickUntil(DateTime(2027, 1, 14));
    expect(weekly.firstDate, DateTime(2027, 1, 15));
    expect((weekly.stopsBeforeStart, weekly.canSave), (true, false));
    weekly.pickUntil(DateTime(2027, 1, 15));
    expect((weekly.stopsBeforeStart, weekly.canSave), (false, true));
    weekly.pickDate(DateTime(2027, 2, 1));
    expect(weekly.canSave, isFalse);
    weekly.pickUntil(null);
    expect(weekly.canSave, isTrue);
    // One day of the week stays on.
    weekly.toggleWeekday(DateTime.friday);
    expect(weekly.repeat!.weekdays, {DateTime.friday});
  });

  group('a reminder', () {
    test('can only be one that is still to come', () {
      // It's 1:45 PM.
      final soon = form(start: at(14));
      expect(soon.closestReminder(half), const Duration(minutes: 15));
      expect(
        soon.closestReminder(const Duration(minutes: 15)),
        const Duration(minutes: 15),
      );
      expect(soon.canRemind, isTrue);
      now = now.add(const Duration(seconds: 1));
      expect(soon.closestReminder(half), const Duration(minutes: 10));
      now = DateTime(2027, 1, 12, 14);
      expect(soon.closestReminder(half), Duration.zero);
      now = now.add(const Duration(seconds: 1));
      expect((soon.closestReminder(half), soon.canRemind), (null, false));
    });

    test('that comes by itself is one still to come, or none', () {
      expect(form(start: at(16), remindBefore: half).remindBefore, half);
      expect(
        form(start: at(14), remindBefore: half).remindBefore,
        const Duration(minutes: 15),
      );
      expect(form(start: at(13), remindBefore: half).remindBefore, isNull);
    });

    test('whose time passes as the user changes the time is told', () {
      final moved = form(start: at(16), ring: true);
      moved.pickReminder(half, alarm: true);
      expect(moved.lateReminder, isNull);
      expect(moved.nextReminder, DateTime(2027, 1, 12, 15, 30).toUtc());
      moved.pickStart(at(14));
      expect(moved.nextReminder, isNull);
      expect(moved.lateReminder, DateTime(2027, 1, 12, 13, 30).toUtc());
      // It can still be saved, without the reminder.
      expect((moved.canSave, moved.canRemind), (true, true));
      moved.pickReminder(null, alarm: true);
      expect(moved.lateReminder, isNull);
      expect(
        (moved.entered().remindBefore, moved.entered().alarm),
        (null, false),
      );
    });

    test('of an old entry is no news until its time changes', () {
      final old = form(
        item: entry(start: DateTime(2027, 1, 5, 9), remindBefore: half),
      );
      expect((old.lateReminder, old.nextReminder), (null, null));
      old.pickKind(PlanKind.exam);
      old.pickEnd(at(12));
      expect(old.lateReminder, isNull);
      old.pickDate(DateTime(2027, 1, 6));
      expect(old.lateReminder, DateTime(2027, 1, 6, 8, 30).toUtc());
      old.pickDate(DateTime(2027, 1, 20));
      expect(old.lateReminder, isNull);
      expect(old.nextReminder, DateTime(2027, 1, 20, 8, 30).toUtc());
    });

    test("isn't missed for what's done", () {
      final done = form(
        item: entry(
          start: DateTime(2027, 1, 5, 9),
          remindBefore: half,
          done: true,
        ),
      );
      done.pickDate(DateTime(2027, 1, 6));
      expect((done.lateReminder, done.nextReminder), (null, null));
    });

    test('of something that repeats comes the next time', () {
      final weekly = form(start: at(9), remindBefore: half);
      expect(weekly.remindBefore, isNull);
      weekly.pickEvery(RepeatEvery.week);
      weekly.pickReminder(half, alarm: false);
      expect(weekly.canRemind, isTrue);
      expect(weekly.nextReminder, DateTime(2027, 1, 19, 8, 30).toUtc());
      expect(weekly.lateReminder, isNull);
      // Unless it stops before that.
      weekly.pickUntil(DateTime(2027, 1, 18));
      expect((weekly.canRemind, weekly.nextReminder), (false, null));
      expect(weekly.lateReminder, isNotNull);
    });

    test('of a whole day comes later that day once its time has passed', () {
      final day = form(allDay: true);
      const eight = DayReminder(0);
      expect(
        day.closestReminder(eight.before),
        const DayReminder(0, minute: 14 * 60).before,
      );
      // The day before can't come any more, but the day itself still can.
      expect(
        DayReminder.of(day.closestReminder(const DayReminder(1).before)!).days,
        0,
      );
      expect(day.canRemind, isTrue);
      now = DateTime(2027, 1, 12, 7);
      expect(day.closestReminder(eight.before), eight.before);
      // Yesterday is over.
      day.pickDate(DateTime(2027, 1, 11));
      expect(day.canRemind, isFalse);
    });

    test('starts over when the whole day is picked, and back', () {
      final day = form(start: at(16));
      day.pickReminder(const Duration(hours: 1), alarm: true);
      day.setAllDay(true);
      expect(day.remindBefore, const DayReminder(0, minute: 14 * 60).before);
      expect(day.lateReminder, isNull);
      day.setAllDay(false);
      expect(day.remindBefore, half);
      expect(day.alarm, isTrue);
    });
  });

  test('days off stay as many when they move, and need no times', () {
    final off = form(kind: PlanKind.dayOff);
    expect(off.allDay, isTrue);
    off.pickLastDay(DateTime(2027, 1, 15));
    expect(off.lastDay, DateTime(2027, 1, 15));
    off.pickDate(DateTime(2027, 3, 1));
    expect(off.lastDay, DateTime(2027, 3, 4));
    off.pickLastDay(DateTime(2027, 3, 1));
    expect(off.repeat, isNull);
    // Other kinds have their times back, unless the user chose the whole day.
    off.pickKind(PlanKind.exam);
    expect(off.allDay, isFalse);
    off.setAllDay(true);
    off.pickKind(PlanKind.study);
    expect(off.allDay, isTrue);
  });
}
