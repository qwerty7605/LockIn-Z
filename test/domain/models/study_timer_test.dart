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
}
