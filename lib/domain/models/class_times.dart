import 'days_off.dart';
import 'plan_item.dart';

/// When classes and exams go on, for keeping alarms quiet in the middle of
/// them.
class ClassTimes {
  ClassTimes(List<PlanItem> items, this._daysOff)
    : _classes = [
        for (final item in items)
          if (!item.allDay &&
              (item.kind.stopsOnDaysOff || item.kind == PlanKind.exam))
            // Those without an end count as over once they start.
            if (item.endsAt?.difference(item.startsAt) case final length?)
              (item: item, length: length < _longest ? length : _longest),
      ];

  /// No class is longer, whatever a damaged backup says.
  static const _longest = Duration(days: 1);

  final List<({PlanItem item, Duration length})> _classes;
  final DaysOff _daysOff;

  /// Whether a class or exam goes on at [time], other than [except].
  bool goOnAt(DateTime time, {PlanItem? except}) {
    const instant = Duration(microseconds: 1);
    return _classes.any(
      (each) =>
          !identical(each.item, except) &&
          each.item
              .startsBetween(
                time.subtract(each.length).add(instant),
                time.add(instant),
              )
              .any((start) => !_daysOff.cancels(each.item, start.toLocal())),
    );
  }
}
