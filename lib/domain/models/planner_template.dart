/// The kinds of page a planner notebook has. Stored by name, so values can
/// be added but never renamed.
enum PlannerPageKind { year, month, week, day }

/// What a planner notebook's page is printed with: a year, a month, a week
/// or a day, starting on [date].
class PlannerTemplate {
  const PlannerTemplate({
    required this.kind,
    required this.date,
    this.weekStartsMonday = true,
    this.accent = defaultAccent,
    this.hasDays = false,
  });

  static const defaultAccent = 0xFF8E6BA8;

  /// Colors to pick from for a planner's headings.
  static const accents = [
    0xFF8E6BA8,
    0xFFD98BA6,
    0xFF5B8DBE,
    0xFF5E9E8B,
    0xFFE0A458,
    0xFFC0645B,
    0xFF7A869A,
    0xFF3B2449,
  ];

  final PlannerPageKind kind;

  /// The local date the page starts on: the year's first month, the
  /// month's first day, the week's first day, or the day.
  final DateTime date;

  /// Whether weeks start on Monday rather than Sunday.
  final bool weekStartsMonday;

  /// 32-bit ARGB of headings.
  final int accent;

  /// Whether the planner has a page for each day, which days link to.
  final bool hasDays;

  /// The date the week holding [day] starts on.
  DateTime weekOf(DateTime day) {
    final back = weekStartsMonday ? day.weekday - 1 : day.weekday % 7;
    return DateTime(day.year, day.month, day.day - back);
  }

  /// Another page of the same planner.
  PlannerTemplate other(PlannerPageKind kind, DateTime date) => PlannerTemplate(
    kind: kind,
    date: date,
    weekStartsMonday: weekStartsMonday,
    accent: accent,
    hasDays: hasDays,
  );

  /// The last day the page covers.
  DateTime get lastDay => switch (kind) {
    PlannerPageKind.year => DateTime(date.year, date.month + 12, 0),
    PlannerPageKind.month => DateTime(date.year, date.month + 1, 0),
    PlannerPageKind.week => DateTime(date.year, date.month, date.day + 6),
    PlannerPageKind.day => date,
  };

  /// Whether the page covers the local date [day].
  bool covers(DateTime day) {
    final date = DateTime(day.year, day.month, day.day);
    return !date.isBefore(this.date) && !date.isAfter(lastDay);
  }

  Map<String, Object> toJson() => {
    'kind': kind.name,
    'date': _dayKey(date),
    'weekStartsMonday': weekStartsMonday,
    'accent': accent,
    'hasDays': hasDays,
  };

  /// Reads a saved template; null if it's missing or from a newer app.
  static PlannerTemplate? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final kind = PlannerPageKind.values.asNameMap()[json['kind']];
    final date = DateTime.tryParse('${json['date']}');
    if (kind == null || date == null) return null;
    return PlannerTemplate(
      kind: kind,
      date: DateTime(date.year, date.month, date.day),
      weekStartsMonday: json['weekStartsMonday'] != false,
      accent: json['accent'] is int ? json['accent']! as int : defaultAccent,
      hasDays: json['hasDays'] == true,
    );
  }

  /// The pages of a planner for the 12 months from [start]'s month, in
  /// order: the year, then each month followed by the weeks that start in
  /// it, each week followed by its days if [hasDays].
  static List<PlannerTemplate> book({
    required DateTime start,
    bool weekStartsMonday = true,
    int accent = defaultAccent,
    bool hasWeeks = true,
    bool hasDays = false,
  }) {
    final first = DateTime(start.year, start.month);
    final year = PlannerTemplate(
      kind: PlannerPageKind.year,
      date: first,
      weekStartsMonday: weekStartsMonday,
      accent: accent,
      hasDays: hasDays,
    );
    final end = year.lastDay;
    final pages = [year];
    var week = year.weekOf(first);
    for (var m = 0; m < 12; m++) {
      final month = DateTime(first.year, first.month + m);
      pages.add(year.other(PlannerPageKind.month, month));
      final next = DateTime(month.year, month.month + 1);
      // Weeks that start in this month, and the first one, which may
      // start in the month before.
      while (week.isBefore(next) && !week.isAfter(end)) {
        if (hasWeeks) pages.add(year.other(PlannerPageKind.week, week));
        if (hasDays) {
          for (var d = 0; d < 7; d++) {
            final day = DateTime(week.year, week.month, week.day + d);
            if (!day.isBefore(first) && !day.isAfter(end)) {
              pages.add(year.other(PlannerPageKind.day, day));
            }
          }
        }
        week = DateTime(week.year, week.month, week.day + 7);
      }
    }
    return pages;
  }

  @override
  bool operator ==(Object other) =>
      other is PlannerTemplate &&
      other.kind == kind &&
      other.date == date &&
      other.weekStartsMonday == weekStartsMonday &&
      other.accent == accent &&
      other.hasDays == hasDays;

  @override
  int get hashCode =>
      Object.hash(kind, date, weekStartsMonday, accent, hasDays);
}

String _dayKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';
