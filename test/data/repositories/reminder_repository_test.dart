import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/services/reminders.dart';
import 'package:lockin_z/domain/models/study_timer.dart';

import '../../helpers/reminders.dart';

void main() {
  final start = DateTime.utc(2026, 12, 22, 9);
  DateTime at(int minutes) => start.add(Duration(minutes: minutes));

  test('the study timer reminds when the part ends, with its sound', () async {
    final reminders = FakeReminders();
    final repository = ReminderRepository(reminders, clock: () => start);
    final timer = const StudyTimer(alarm: TimerAlarm.chime).started(start);

    await repository.syncTimer(timer);
    final reminder = reminders.scheduled.values.single;
    expect(reminder.title, 'Focus done');
    expect(reminder.body, 'Time for a 5-minute break.');
    expect(reminder.at, at(25));
    expect(reminder.channel.sound, 'timer_chime');
    expect(reminder.channel.id, isNot(ReminderChannel.studyTimer.id));

    await repository.syncTimer(timer.paused(at(1)));
    expect(reminders.scheduled, isEmpty);
  });

  test('parts that start by themselves each get a reminder, until the long '
      'break is over', () async {
    final reminders = FakeReminders();
    final repository = ReminderRepository(reminders, clock: () => start);
    final timer = const StudyTimer(rounds: 2, autoStart: true).started(start);

    await repository.syncTimer(timer);
    expect(
      [
        for (final reminder in reminders.scheduled.values)
          (reminder.at, reminder.title, reminder.body),
      ],
      [
        (at(25), 'Focus done', 'Your 5-minute break has started.'),
        (at(30), 'Break over', 'Focus has started: 25 minutes.'),
        (at(55), 'Focus done', 'Your 15-minute long break has started.'),
        (at(70), 'Long break over', 'Ready to focus again?'),
      ],
    );
    expect(
      reminders.scheduled.values.map((reminder) => reminder.channel).toSet(),
      {ReminderChannel.studyTimer},
    );

    // Stopping takes them all away.
    await repository.syncTimer(timer.stopped(at(3)));
    expect(reminders.scheduled, isEmpty);
  });

  test('a silent alarm makes no sound', () async {
    final reminders = FakeReminders();
    await ReminderRepository(
      reminders,
      clock: () => start,
    ).syncTimer(const StudyTimer(alarm: TimerAlarm.silent).started(start));
    expect(reminders.scheduled.values.single.channel.silent, isTrue);
  });

  test(
    "the timer's reminder from before goes, and recording's ID with it",
    () async {
      final reminders = FakeReminders();
      await reminders.schedule(
        id: 1,
        title: 'Focus done',
        body: 'Ready to focus again?',
        at: at(5),
        channel: ReminderChannel.studyTimer,
      );
      await ReminderRepository(
        reminders,
        clock: () => start,
      ).syncTimer(const StudyTimer().started(start));
      expect(reminders.scheduled.keys, isNot(contains(1)));
      expect(reminders.scheduled, hasLength(1));
    },
  );
}
