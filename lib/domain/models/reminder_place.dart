/// Where a tapped reminder leads in the app. Any other app can pretend that
/// one was tapped, so there are only these places.
sealed class ReminderPlace {
  const ReminderPlace();

  /// The place that [words] says, as [inWords] does; null if there's no such
  /// place.
  static ReminderPlace? from(String? words) {
    if (words == null) return null;
    if (words == const DueFlashcards().inWords) return const DueFlashcards();
    final date = _plannerDay.firstMatch(words);
    if (date == null) return null;
    final [year, month, day] = [
      for (var i = 1; i < 4; i++) int.parse(date[i]!),
    ];
    final place = PlannerDay(DateTime(year, month, day));
    // There's no February 30, which would be a day in March.
    return year >= 1900 && year <= 2200 && place.inWords == words
        ? place
        : null;
  }

  static final _plannerDay = RegExp(r'^planner (\d{4})-(\d\d)-(\d\d)$');

  /// What the phone keeps with the reminder to know the place by.
  String get inWords;
}

/// The flashcards that are due, of all notebooks.
class DueFlashcards extends ReminderPlace {
  const DueFlashcards();

  @override
  String get inWords => 'flashcards';
}

/// The planner, on the local date of [day]. Alarms.kt says it the same way.
class PlannerDay extends ReminderPlace {
  PlannerDay(DateTime day) : day = DateTime(day.year, day.month, day.day);

  final DateTime day;

  @override
  String get inWords => 'planner ${day.toIso8601String().substring(0, 10)}';

  @override
  bool operator ==(Object other) => other is PlannerDay && other.day == day;

  @override
  int get hashCode => day.hashCode;
}
