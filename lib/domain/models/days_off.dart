import 'plan_item.dart';

/// The times without class, such as holidays and suspended days, from the
/// planner's entries that say so: those of a [PlanKind.isDayOff] kind.
class DaysOff {
  DaysOff(Iterable<PlanItem> items)
    : _entries = [
        for (final item in items)
          if (item.kind.isDayOff) item,
      ];

  final List<PlanItem> _entries;

  /// Whether [item], which is on the local date of [day], is off then. Only
  /// classes are, and other kinds with [PlanKind.stopsOnDaysOff]. A day off
  /// that isn't all day is for what starts while it lasts, or after it
  /// starts if it has no end, and one with a subject is for that subject
  /// alone.
  bool cancels(PlanItem item, DateTime day) =>
      item.kind.stopsOnDaysOff &&
      _entries.any((off) => off.occursOn(day) && _covers(off, item, day));

  /// What says the whole of [day] is off, for every subject; null if
  /// nothing does.
  PlanItem? wholeDay(DateTime day) {
    for (final off in _entries) {
      if (off.allDay && off.subjectId == null && off.occursOn(day)) return off;
    }
    return null;
  }

  static bool _covers(PlanItem off, PlanItem item, DateTime day) {
    if (off.subjectId != null && off.subjectId != item.subjectId) return false;
    if (off.allDay) return true;
    if (item.allDay) return false;
    final starts = item.startOn(day);
    final end = off.endOn(day);
    return !starts.isBefore(off.startOn(day)) &&
        (end == null || starts.isBefore(end));
  }

  /// [items] that are on the local date of [day], in the order a day shows
  /// them: what says there's no class, what's on all day, and the rest by
  /// time.
  static List<PlanItem> inOrder(Iterable<PlanItem> items, DateTime day) {
    int place(PlanItem item) {
      if (item.kind.isDayOff && item.allDay) return -2;
      if (item.allDay) return -1;
      final start = item.startOn(day).toLocal();
      return start.hour * 60 + start.minute;
    }

    final found = [
      for (final item in items)
        if (item.occursOn(day)) (item: item, place: place(item)),
    ];
    // Those at the same time stay in the order they came.
    final order = [for (var i = 0; i < found.length; i++) i]
      ..sort((a, b) {
        final byPlace = found[a].place.compareTo(found[b].place);
        return byPlace != 0 ? byPlace : a.compareTo(b);
      });
    return [for (final i in order) found[i].item];
  }
}
