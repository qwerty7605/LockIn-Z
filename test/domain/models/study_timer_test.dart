import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/study_timer.dart';

void main() {
  final start = DateTime.utc(2026, 12, 20, 9);
  DateTime at(int minutes) => start.add(Duration(minutes: minutes));

  test('goes focus, break, and a long break after the last round', () {
    var timer = const StudyTimer(rounds: 2).started(start);
    expect(timer.leftAt(at(10)), const Duration(minutes: 15));
    expect(timer.isOverAt(at(24)), isFalse);

    timer = timer.finishedAt(at(25));
    expect(timer.phase, TimerPhase.shortBreak);
    expect(timer.isWaiting, isTrue);
    expect(timer.leftAt(at(40)), const Duration(minutes: 5));

    timer = timer.started(at(30)).finishedAt(at(35));
    expect((timer.phase, timer.round), (TimerPhase.focus, 2));
    timer = timer.started(at(35)).finishedAt(at(60));
    expect(timer.phase, TimerPhase.longBreak);
    timer = timer.skipped(at(61));
    expect((timer.phase, timer.round), (TimerPhase.focus, 1));
    expect(timer.focusMinutesOn(at(61)), 50);
  });

  test('pausing keeps what was left, and stopping counts the focus done', () {
    var timer = const StudyTimer().started(start).paused(at(10));
    expect(timer.isPaused, isTrue);
    expect(timer.leftAt(at(100)), const Duration(minutes: 15));

    timer = timer.started(at(100));
    expect(timer.leftAt(at(105)), const Duration(minutes: 10));
    timer = timer.stopped(at(105));
    expect(timer.isWaiting, isTrue);
    expect(timer.focusMinutesOn(at(105)), 15);
    expect(timer.leftAt(at(106)), StudyTimer.defaultFocus);
  });

  test('is saved, end time and all, and damaged values are left out', () {
    final timer = const StudyTimer(
      focus: Duration(minutes: 50),
      rounds: 3,
    ).started(start);
    final read = StudyTimer.fromJson(timer.toJson());
    expect(read.focus, const Duration(minutes: 50));
    expect(read.rounds, 3);
    expect(read.endsAt, start.add(const Duration(minutes: 50)));

    final damaged = StudyTimer.fromJson({
      'focus': -4,
      'rounds': 'many',
      'phase': 'nap',
      'endsAt': 'soon',
    });
    expect(damaged.focus, StudyTimer.defaultFocus);
    expect(damaged.rounds, StudyTimer.defaultRounds);
    expect(damaged.phase, TimerPhase.focus);
    expect(damaged.isWaiting, isTrue);
  });

  test('focus counts for the subject studied while it went on', () {
    final start = DateTime.utc(2026, 12, 22, 1);
    var timer = const StudyTimer(subjectId: 'math').started(start);
    // Ten minutes of math, then biology.
    timer = timer.withSubject('bio', start.add(const Duration(minutes: 10)));
    expect(timer.subjectId, 'bio');
    expect(timer.counted, const Duration(minutes: 10));
    expect(timer.focusLog.values.single, 600);
    // Five more minutes, then stopped: those count for biology.
    timer = timer.stopped(start.add(const Duration(minutes: 15)));
    final day = timer.focusLog.keys.single;
    expect(timer.focusLog[day], 900);
    expect(timer.subjectLog[day], {'math': 600, 'bio': 300});
    expect(timer.counted, Duration.zero);

    // No subject: only the total.
    timer = timer
        .withSubject(null, start)
        .started(start.add(const Duration(hours: 1)))
        .skipped(start.add(const Duration(hours: 1, minutes: 5)));
    expect(timer.focusLog[day], 1200);
    expect(timer.subjectLog[day], {'math': 600, 'bio': 300});
  });

  test('the subject and its log are saved', () {
    const timer = StudyTimer(
      subjectId: 'math',
      counted: Duration(minutes: 3),
      subjectLog: {
        '2026-12-22': {'math': 600},
      },
    );
    final saved = StudyTimer.fromJson(timer.toJson());
    expect(saved.subjectId, 'math');
    expect(saved.counted, const Duration(minutes: 3));
    expect(saved.subjectLog, timer.subjectLog);
    expect(
      StudyTimer.subjectLogFromJson({
        '2026-12-22': {'math': 60, 'bad': -1, 'worse': 'x'},
        '2026-12-23': 5,
      }),
      {
        '2026-12-22': {'math': 60},
      },
    );
  });

  test('with auto start, each part starts as the one before ends, until '
      'the long break is over', () {
    var timer = const StudyTimer(rounds: 2, autoStart: true).started(start);
    // Ends at 25, 30, 55 and 70 minutes.
    expect(
      [for (final part in timer.comingParts) part.endsAt],
      [at(30), at(55), at(70)],
    );

    timer = timer.finishedAt(at(26));
    expect((timer.phase, timer.isRunning), (TimerPhase.shortBreak, true));
    expect(timer.leftAt(at(26)), const Duration(minutes: 4));

    // The app was closed through two parts.
    timer = timer.finishedAt(at(56));
    expect((timer.phase, timer.round), (TimerPhase.longBreak, 2));
    expect(timer.leftAt(at(56)), const Duration(minutes: 14));
    expect(timer.focusMinutesOn(at(56)), 50);

    timer = timer.finishedAt(at(90));
    expect((timer.phase, timer.round), (TimerPhase.focus, 1));
    expect(timer.isWaiting, isTrue);
    expect(timer.comingParts, isEmpty);
  });

  test('without auto start, nothing comes after the part that runs', () {
    final timer = const StudyTimer().started(start);
    expect(timer.comingParts, isEmpty);
    expect(timer.finishedAt(at(90)).isWaiting, isTrue);
  });

  test('keeps the sounds and auto start, leaving out what is as it was', () {
    const plain = StudyTimer();
    expect(
      plain.toJson().keys,
      isNot(contains(anyOf('autoStart', 'alarm', 'calm', 'calmVolume'))),
    );
    final timer = plain.withChoices(
      autoStart: true,
      alarm: TimerAlarm.bell,
      calm: CalmSound.rain,
      calmVolume: 0.3,
    );
    final read = StudyTimer.fromJson(timer.toJson());
    expect(read.autoStart, isTrue);
    expect(read.alarm, TimerAlarm.bell);
    expect(read.calm, CalmSound.rain);
    expect(read.calmVolume, 0.3);

    final damaged = StudyTimer.fromJson({
      'autoStart': 'yes',
      'alarm': 'siren',
      'calm': 'thunder',
      'calmVolume': 9,
    });
    expect(damaged.autoStart, isFalse);
    expect(damaged.alarm, TimerAlarm.phone);
    expect(damaged.calm, CalmSound.none);
    expect(damaged.calmVolume, 1);
  });

  test("the widget's button starts, pauses, and moves on from a part that "
      'ended', () {
    var timer = const StudyTimer().toggledAt(start);
    expect(timer.isRunning, isTrue);
    expect(timer.partLabel, 'Focus · round 1 of 4');
    timer = timer.toggledAt(at(10));
    expect(timer.isPaused, isTrue);
    timer = timer.toggledAt(at(20)).toggledAt(at(40));
    // Focus ended at 35 minutes; the break starts.
    expect((timer.phase, timer.isRunning), (TimerPhase.shortBreak, true));
    expect(timer.partLabel, 'Break');
  });
}
