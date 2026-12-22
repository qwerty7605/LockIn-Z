/// Totals of focus time from a log of seconds per local day, keyed
/// `YYYY-MM-DD`, as the study timer keeps it.
class StudyStats {
  const StudyStats(this.log, {this.subjectLog = const {}});

  final Map<String, int> log;

  /// The same seconds by day, then by subject ID, for focus with a subject.
  final Map<String, Map<String, int>> subjectLog;

  /// Seconds of focus by subject on [day]'s local date.
  Map<String, int> subjectSecondsOn(DateTime day) =>
      subjectLog[dayKey(day)] ?? const {};

  /// Seconds of focus by subject from [from]'s date up to, not including,
  /// [to]'s.
  Map<String, int> subjectSecondsBetween(DateTime from, DateTime to) {
    final first = dayKey(from);
    final end = dayKey(to);
    final totals = <String, int>{};
    for (final MapEntry(:key, :value) in subjectLog.entries) {
      if (key.compareTo(first) < 0 || key.compareTo(end) >= 0) continue;
      for (final MapEntry(key: id, value: seconds) in value.entries) {
        totals[id] = (totals[id] ?? 0) + seconds;
      }
    }
    return totals;
  }

  /// Seconds of focus on [day]'s local date.
  int secondsOn(DateTime day) => log[dayKey(day)] ?? 0;

  /// Seconds of focus from [from]'s date up to, not including, [to]'s.
  int secondsBetween(DateTime from, DateTime to) {
    final first = dayKey(from);
    final end = dayKey(to);
    var total = 0;
    for (final MapEntry(:key, :value) in log.entries) {
      if (key.compareTo(first) >= 0 && key.compareTo(end) < 0) total += value;
    }
    return total;
  }

  /// Seconds of focus in the week, Monday to Sunday, that has [day].
  int secondsInWeekOf(DateTime day) {
    final monday = weekStart(day);
    return secondsBetween(monday, addDays(monday, 7));
  }

  /// Seconds of focus in [day]'s month.
  int secondsInMonthOf(DateTime day) => secondsBetween(
    DateTime(day.year, day.month),
    DateTime(day.year, day.month + 1),
  );

  /// Seconds of focus ever logged.
  int get totalSeconds => log.values.fold(0, (a, b) => a + b);

  /// How many days in a row, up to [today], had some focus. Today counts
  /// if it has some; if not, the run up to yesterday still counts.
  int streakTo(DateTime today) {
    var day = secondsOn(today) > 0 ? today : addDays(today, -1);
    var streak = 0;
    while (secondsOn(day) > 0) {
      streak++;
      day = addDays(day, -1);
    }
    return streak;
  }

  /// The Monday of [day]'s week, at midnight.
  static DateTime weekStart(DateTime day) {
    final date = DateTime(day.year, day.month, day.day);
    return addDays(date, -(date.weekday - DateTime.monday));
  }

  /// [day] moved [days] days, by the calendar, so daylight saving doesn't
  /// matter.
  static DateTime addDays(DateTime day, int days) =>
      DateTime(day.year, day.month, day.day + days);

  static String dayKey(DateTime time) {
    String two(int n) => n.toString().padLeft(2, '0');
    return '${time.year}-${two(time.month)}-${two(time.day)}';
  }
}
