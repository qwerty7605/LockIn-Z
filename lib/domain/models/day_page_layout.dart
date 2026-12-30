/// A part a planner's day pages can have.
enum DayPart {
  schedule('Schedule'),
  todo('To-do list'),
  notes('Notes'),
  top3('Top 3 today'),
  water('Water'),
  mood('Mood'),
  sleep('Sleep');

  const DayPart(this.label);

  final String label;

  /// The parts at the foot of the page, to fill in each day.
  static const trackers = [water, mood, sleep];
}

/// What a planner's day pages have: the hours their schedule shows, and
/// their parts.
class DayPageLayout {
  const DayPageLayout({
    this.firstHour = 6,
    this.lastHour = 22,
    this.parts = standardParts,
  });

  /// The parts day pages have unless the user picks others.
  static const standardParts = {DayPart.schedule, DayPart.todo, DayPart.notes};

  /// The earliest and latest first hour, and the fewest hours shown.
  static const earliest = 0;
  static const latestStart = 12;
  static const fewestHours = 4;

  /// The schedule's first and last hours, as printed: 6 and 22 show 6 AM to
  /// 10 PM.
  final int firstHour;
  final int lastHour;

  final Set<DayPart> parts;

  bool has(DayPart part) => parts.contains(part);

  /// The hours the schedule shows, in order.
  List<int> get hours => [for (var h = firstHour; h <= lastHour; h++) h];

  DayPageLayout copyWith({
    int? firstHour,
    int? lastHour,
    Set<DayPart>? parts,
  }) => DayPageLayout(
    firstHour: firstHour ?? this.firstHour,
    lastHour: lastHour ?? this.lastHour,
    parts: parts ?? this.parts,
  );

  /// The layout with [part] in it, or out of it.
  DayPageLayout withPart(DayPart part, bool on) =>
      copyWith(parts: on ? {...parts, part} : ({...parts}..remove(part)));

  Map<String, Object> toJson() => {
    'firstHour': firstHour,
    'lastHour': lastHour,
    'parts': [
      for (final part in DayPart.values)
        if (parts.contains(part)) part.name,
    ],
  };

  /// Reads a saved layout; the usual one if it's missing or can't be read.
  static DayPageLayout fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const DayPageLayout();
    final first = json['firstHour'];
    final last = json['lastHour'];
    final names = json['parts'];
    final firstHour = first is int && first >= earliest && first <= latestStart
        ? first
        : 6;
    final lastHour =
        last is int && last <= 23 && last >= firstHour + fewestHours - 1
        ? last
        : (firstHour + 16).clamp(firstHour + fewestHours - 1, 23);
    return DayPageLayout(
      firstHour: firstHour,
      lastHour: lastHour,
      parts: names is List
          ? {for (final name in names) ?DayPart.values.asNameMap()[name]}
          : standardParts,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is DayPageLayout &&
      other.firstHour == firstHour &&
      other.lastHour == lastHour &&
      other.parts.length == parts.length &&
      other.parts.containsAll(parts);

  @override
  int get hashCode =>
      Object.hash(firstHour, lastHour, Object.hashAllUnordered(parts));
}
