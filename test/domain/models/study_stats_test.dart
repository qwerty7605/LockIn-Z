import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/study_stats.dart';

void main() {
  // Sunday, December 20, 2026.
  final today = DateTime(2026, 12, 20);
  const stats = StudyStats({
    '2026-11-30': 600, // Monday the week before
    '2026-12-14': 1200, // Monday
    '2026-12-18': 1800,
    '2026-12-19': 60,
    '2026-12-20': 3000,
  });

  test('adds up days, weeks and months', () {
    expect(stats.secondsOn(today), 3000);
    expect(StudyStats.weekStart(today), DateTime(2026, 12, 14));
    expect(stats.secondsInWeekOf(today), 1200 + 1800 + 60 + 3000);
    expect(stats.secondsInMonthOf(today), 1200 + 1800 + 60 + 3000);
    expect(stats.secondsInMonthOf(DateTime(2026, 11, 3)), 600);
    expect(stats.totalSeconds, 600 + 1200 + 1800 + 60 + 3000);
  });

  test('counts the days in a row with focus', () {
    expect(stats.streakTo(today), 3);
    // With nothing yet today, yesterday's run still counts.
    expect(stats.streakTo(DateTime(2026, 12, 21)), 3);
    expect(stats.streakTo(DateTime(2026, 12, 22)), 0);
  });
}
