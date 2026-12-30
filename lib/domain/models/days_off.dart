import 'plan_days.dart';
import 'plan_item.dart';

/// The times without class, such as holidays and suspended days, from the
/// planner's entries that say so: those of a [PlanKind.isDayOff] kind.
class DaysOff {
  DaysOff(Iterable<PlanItem> items)
    : _entries = PlanDays(items.where((item) => item.kind.isDayOff));

  final PlanDays _entries;

  /// Whether [item], which is on the local date of [day], is off then. Only
  /// classes are, and other kinds with [PlanKind.stopsOnDaysOff]. A day off
  /// that isn't all day is for what starts while it lasts, or after it
  /// starts if it has no end, and one with a subject is for that subject
  /// alone.
  bool cancels(PlanItem item, DateTime day) =>
      item.kind.stopsOnDaysOff &&
      _entries.on(day).any((off) => _covers(off, item, day));

  /// What says the whole of [day] is off, for every subject; null if
  /// nothing does.
  PlanItem? wholeDay(DateTime day) {
    for (final off in _entries.on(day)) {
      if (off.allDay && off.subjectId == null) return off;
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
}
