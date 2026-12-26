import 'plan_item.dart';

/// An entry, and which one it was of those given.
typedef _Placed = ({int place, PlanItem item});

/// The planner's entries by the day they're on. A calendar asks for each of
/// its days, and with the holidays there are many entries on one day only,
/// so going through all of them each time would hold it up.
class PlanDays {
  PlanDays(Iterable<PlanItem> items) {
    for (final (place, item) in items.indexed) {
      final others = item.repeats
          ? _repeating
          : _once.putIfAbsent(item.firstDate, () => []);
      others.add((place: place, item: item));
    }
  }

  final _once = <DateTime, List<_Placed>>{};
  final _repeating = <_Placed>[];

  /// Those on the local date of [day], in the order they came.
  List<PlanItem> on(DateTime day) {
    final found = [
      ...?_once[DateTime(day.year, day.month, day.day)],
      for (final each in _repeating)
        if (each.item.occursOn(day)) each,
    ]..sort((a, b) => a.place.compareTo(b.place));
    return [for (final (place: _, :item) in found) item];
  }

  /// Those on the local date of [day], in the order a day shows them: what
  /// says there's no class, what's on all day, and the rest by time.
  List<PlanItem> inOrder(DateTime day) {
    int place(PlanItem item) {
      if (item.kind.isDayOff && item.allDay) return -2;
      if (item.allDay) return -1;
      final start = item.startOn(day).toLocal();
      return start.hour * 60 + start.minute;
    }

    final found = on(day);
    final places = [for (final item in found) place(item)];
    // Those at the same time stay in the order they came.
    final order = [for (var i = 0; i < found.length; i++) i]
      ..sort((a, b) {
        final byPlace = places[a].compareTo(places[b]);
        return byPlace != 0 ? byPlace : a.compareTo(b);
      });
    return [for (final i in order) found[i]];
  }
}
