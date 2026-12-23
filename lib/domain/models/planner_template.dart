import 'page_paper.dart';

export 'day_page_layout.dart';
export 'planner_tab.dart';

/// The kinds of page a planner notebook has. Stored by name, so values can
/// be added but never renamed. The first four are about dates, biggest
/// first; then a binder planner's sections: a to-do list, a page for
/// stickers, the notes section's first page, which adds pages of the paper
/// picked on it, and those pages; and last, pages of notes for a day, which
/// follow its page.
enum PlannerPageKind {
  year,
  month,
  week,
  day,
  todo,
  stickers,
  notes,
  paper,
  dayNotes;

  /// Whether pages of this kind are about dates.
  bool get isDated => index <= day.index;
}

/// Where a binder planner's page sits: alone, or on the left or the right
/// of a two-page spread. Stored by name.
enum PlannerSide { single, left, right }

/// What a planner notebook's page is printed with: a year, a month, a week
/// or a day, starting on [date].
class PlannerTemplate {
  const PlannerTemplate({
    required this.kind,
    required this.date,
    this.weekStartsMonday = true,
    this.accent = defaultAccent,
    this.hasDays = false,
    this.binder = false,
    this.rainbow = false,
    this.side = PlannerSide.single,
    this.undated = false,
    this.day = const DayPageLayout(),
    this.clock24 = false,
    this.tabs = const [],
    this.section,
    DateTime? start,
  }) : start = start ?? date;

  /// The year an undated planner's pages are laid out in, so links between
  /// them work; it never shows. 2001 starts on a Monday.
  static const undatedYear = 2001;

  /// Soft colors for the days of the week, Monday first, in a rainbow
  /// planner.
  static const rainbowDays = [
    0xFFF6D6E2,
    0xFFF9DDD2,
    0xFFF5EBC6,
    0xFFDCEFD7,
    0xFFD3ECEA,
    0xFFD6E3F5,
    0xFFE3DAF3,
  ];

  /// Soft colors for the months in a rainbow planner, January first.
  static const rainbowMonths = [
    0xFFE3DAF3,
    0xFFF6D6E2,
    0xFFF7D4D2,
    0xFFF9DDD2,
    0xFFF5EBC6,
    0xFFE8F0CB,
    0xFFDCEFD7,
    0xFFD3ECEA,
    0xFFD3E6F2,
    0xFFD6E3F5,
    0xFFDDDDF6,
    0xFFE9D8F0,
  ];

  /// The headings' color in a rainbow planner.
  static const rainbowAccent = 0xFF6E5A80;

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

  /// Whether pages look like a ring binder: a colored cover around them,
  /// rings down the spine, and tabs to the months and sections.
  final bool binder;

  /// Whether each day of the week, and each month, has its own soft color.
  final bool rainbow;

  /// Where the page sits. A spread splits a year, month or week in two.
  final PlannerSide side;

  /// Whether the dates are left for the user to write: no year, and no day
  /// numbers.
  final bool undated;

  /// The planner's first month, which its month tabs start from.
  final DateTime start;

  /// What the planner's day pages have.
  final DayPageLayout day;

  /// Whether times print on a 24-hour clock, as 15:00, rather than 3 PM.
  final bool clock24;

  /// A binder planner's tabs of the user's own, after its own.
  final List<PlannerTab> tabs;

  /// For a page of one of [tabs]' sections, its ID: the section's first
  /// page is of kind [PlannerPageKind.notes], and the pages added to it of
  /// [PlannerPageKind.paper]. Null for the planner's own notes section.
  final String? section;

  /// The planner's twelve months, for its tabs.
  List<DateTime> get months => [
    for (var m = 0; m < 12; m++) DateTime(start.year, start.month + m),
  ];

  /// The date the week holding [day] starts on.
  DateTime weekOf(DateTime day) {
    final back = weekStartsMonday ? day.weekday - 1 : day.weekday % 7;
    return DateTime(day.year, day.month, day.day - back);
  }

  /// Another page of the same planner, in [section] if given.
  PlannerTemplate other(
    PlannerPageKind kind,
    DateTime date, {
    PlannerSide side = PlannerSide.single,
    String? section,
  }) => PlannerTemplate(
    kind: kind,
    date: date,
    weekStartsMonday: weekStartsMonday,
    accent: accent,
    hasDays: hasDays,
    binder: binder,
    rainbow: rainbow,
    side: side,
    undated: undated,
    day: day,
    clock24: clock24,
    tabs: tabs,
    section: section,
    start: start,
  );

  /// The same page, with what's the same on all of the planner's pages
  /// changed where given.
  PlannerTemplate _with({
    DayPageLayout? day,
    bool? clock24,
    List<PlannerTab>? tabs,
  }) => PlannerTemplate(
    kind: kind,
    date: date,
    weekStartsMonday: weekStartsMonday,
    accent: accent,
    hasDays: hasDays,
    binder: binder,
    rainbow: rainbow,
    side: side,
    undated: undated,
    day: day ?? this.day,
    clock24: clock24 ?? this.clock24,
    tabs: tabs ?? this.tabs,
    section: section,
    start: start,
  );

  /// The same page, with day pages that have [day] and times on a 24-hour
  /// clock if [clock24].
  PlannerTemplate withDayPages(DayPageLayout day, {required bool clock24}) =>
      _with(day: day, clock24: clock24);

  /// The same page, in a planner with [tabs] of the user's own.
  PlannerTemplate withTabs(List<PlannerTab> tabs) => _with(tabs: tabs);

  /// The tab of the user's own the page's section is, if it's one.
  PlannerTab? get tab {
    for (final tab in tabs) {
      if (tab.id == section) return tab;
    }
    return null;
  }

  /// The last day the page covers.
  DateTime get lastDay => switch (kind) {
    PlannerPageKind.year => DateTime(date.year, date.month + 12, 0),
    PlannerPageKind.month => DateTime(date.year, date.month + 1, 0),
    PlannerPageKind.week => DateTime(date.year, date.month, date.day + 6),
    PlannerPageKind.day => date,
    _ => date,
  };

  /// Whether the page covers the local date [day]. Only dated pages do.
  bool covers(DateTime day) {
    if (!kind.isDated) return false;
    final date = DateTime(day.year, day.month, day.day);
    return !date.isBefore(this.date) && !date.isAfter(lastDay);
  }

  Map<String, Object> toJson() => {
    'kind': kind.name,
    'date': _dayKey(date),
    'weekStartsMonday': weekStartsMonday,
    'accent': accent,
    'hasDays': hasDays,
    if (binder) 'binder': true,
    if (rainbow) 'rainbow': true,
    if (side != PlannerSide.single) 'side': side.name,
    if (undated) 'undated': true,
    if (start != date) 'start': _dayKey(start),
    if (day != const DayPageLayout()) 'day': day.toJson(),
    if (clock24) 'clock24': true,
    if (tabs.isNotEmpty) 'tabs': [for (final tab in tabs) tab.toJson()],
    'section': ?section,
  };

  /// The local date [text] is; null for none, and for one no planner has.
  static DateTime? _date(Object? text) {
    if (text is! String) return null;
    final date = DateTime.tryParse(text);
    return date == null || date.year < 1900 || date.year > 2200
        ? null
        : DateTime(date.year, date.month, date.day);
  }

  /// Reads a saved template; null if it's missing or from a newer app.
  static PlannerTemplate? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final kind = PlannerPageKind.values.asNameMap()[json['kind']];
    final date = _date(json['date']);
    if (kind == null || date == null) return null;
    final start = _date(json['start']);
    return PlannerTemplate(
      kind: kind,
      date: date,
      weekStartsMonday: json['weekStartsMonday'] != false,
      accent: json['accent'] is int ? json['accent']! as int : defaultAccent,
      hasDays: json['hasDays'] == true,
      binder: json['binder'] == true,
      rainbow: json['rainbow'] == true,
      side: PlannerSide.values.asNameMap()[json['side']] ?? PlannerSide.single,
      undated: json['undated'] == true,
      day: DayPageLayout.fromJson(json['day']),
      clock24: json['clock24'] == true,
      tabs: switch (json['tabs']) {
        final List<Object?> tabs => [
          for (final tab in tabs.take(PlannerTab.most))
            ?PlannerTab.fromJson(tab),
        ],
        _ => const [],
      },
      section: json['section'] is String ? json['section']! as String : null,
      start: start == null ? null : DateTime(start.year, start.month),
    );
  }

  /// The pages of a planner for the 12 months from [start]'s month, in
  /// order: the year, then each month followed by the weeks that start in
  /// it, each week followed by its days if [hasDays].
  ///
  /// A [binder] planner ends with a to-do list, a page for stickers and
  /// the notes section. With [spreads], its years, months and weeks are
  /// each split over two pages side by side, and its other pages take
  /// turns on the left and the right. An [undated] one has twelve months
  /// from January, each with five weeks if [hasWeeks], and no days. Its
  /// day pages have [day], and times print on a 24-hour clock if
  /// [clock24].
  static List<PlannerTemplate> book({
    required DateTime start,
    bool weekStartsMonday = true,
    int accent = defaultAccent,
    bool hasWeeks = true,
    bool hasDays = false,
    bool binder = false,
    bool rainbow = false,
    bool spreads = false,
    bool undated = false,
    DayPageLayout day = const DayPageLayout(),
    bool clock24 = false,
  }) {
    final first = undated
        ? DateTime(undatedYear)
        : DateTime(start.year, start.month);
    final twoSided = binder && spreads;
    final year = PlannerTemplate(
      kind: PlannerPageKind.year,
      date: first,
      weekStartsMonday: weekStartsMonday,
      accent: rainbow ? rainbowAccent : accent,
      hasDays: hasDays && !undated,
      binder: binder,
      rainbow: binder && rainbow,
      undated: undated,
      day: day,
      clock24: clock24,
    );
    final pages = <PlannerTemplate>[];
    // The side the next page that isn't split goes on.
    var next = PlannerSide.left;
    void add(PlannerPageKind kind, DateTime date, {bool split = false}) {
      if (!twoSided) {
        pages.add(year.other(kind, date));
      } else if (split) {
        pages
          ..add(year.other(kind, date, side: PlannerSide.left))
          ..add(year.other(kind, date, side: PlannerSide.right));
        next = PlannerSide.left;
      } else {
        pages.add(year.other(kind, date, side: next));
        next = next == PlannerSide.left ? PlannerSide.right : PlannerSide.left;
      }
    }

    add(PlannerPageKind.year, first, split: true);
    final end = year.lastDay;
    var week = year.weekOf(first);
    for (var m = 0; m < 12; m++) {
      final month = DateTime(first.year, first.month + m);
      add(PlannerPageKind.month, month, split: true);
      if (undated) {
        if (hasWeeks) {
          for (var w = 0; w < 5; w++) {
            add(
              PlannerPageKind.week,
              DateTime(month.year, month.month, 1 + w * 7),
              split: true,
            );
          }
        }
        continue;
      }
      final following = DateTime(month.year, month.month + 1);
      // Weeks that start in this month, and the first one, which may
      // start in the month before.
      while (week.isBefore(following) && !week.isAfter(end)) {
        if (hasWeeks) add(PlannerPageKind.week, week, split: true);
        if (hasDays) {
          for (var d = 0; d < 7; d++) {
            final day = DateTime(week.year, week.month, week.day + d);
            if (!day.isBefore(first) && !day.isAfter(end)) {
              add(PlannerPageKind.day, day);
            }
          }
        }
        week = DateTime(week.year, week.month, week.day + 7);
      }
    }
    if (binder) {
      // Each section starts on the left of a spread.
      next = PlannerSide.left;
      add(PlannerPageKind.todo, first);
      add(PlannerPageKind.stickers, first);
      next = PlannerSide.left;
      add(PlannerPageKind.notes, first);
    }
    return pages;
  }

  /// A page of the notes section, on [paper], to go after [before]: on the
  /// other side of a spread from it.
  PlannerTemplate notesPage(PlannerTemplate before) => other(
    PlannerPageKind.paper,
    start,
    side: switch (before.side) {
      PlannerSide.single => PlannerSide.single,
      PlannerSide.left => PlannerSide.right,
      PlannerSide.right => PlannerSide.left,
    },
    section: before.section,
  );

  /// The paper styles the notes section offers.
  static const notesPapers = [
    PaperStyle.lined,
    PaperStyle.grid,
    PaperStyle.dotted,
    PaperStyle.blank,
    PaperStyle.cornell,
    PaperStyle.checklist,
  ];

  @override
  bool operator ==(Object other) =>
      other is PlannerTemplate &&
      other.kind == kind &&
      other.date == date &&
      other.weekStartsMonday == weekStartsMonday &&
      other.accent == accent &&
      other.hasDays == hasDays &&
      other.binder == binder &&
      other.rainbow == rainbow &&
      other.side == side &&
      other.undated == undated &&
      other.start == start &&
      other.day == day &&
      other.clock24 == clock24 &&
      other.section == section &&
      _sameTabs(other.tabs, tabs);

  static bool _sameTabs(List<PlannerTab> a, List<PlannerTab> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
  }

  @override
  int get hashCode => Object.hash(
    kind,
    date,
    weekStartsMonday,
    accent,
    hasDays,
    binder,
    rainbow,
    side,
    undated,
    start,
    day,
    clock24,
    section,
    Object.hashAll(tabs),
  );
}

String _dayKey(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';
