import 'package:flutter/foundation.dart';

/// When a flashcard is due, and which notebook it's in.
typedef CardDue = ({DateTime due, String notebookId, String notebook});

/// A day's reminder of due flashcards: when it comes, how many are due by
/// then, and the titles of their notebooks, the one with the most first.
typedef CardsDue = ({DateTime at, int count, List<String> notebooks});

/// Whether to be reminded, once a day, that flashcards are due, and when.
@immutable
class FlashcardReminder {
  const FlashcardReminder({
    this.on = false,
    this.minute = usualMinute,
    this.weekdays = everyDay,
  });

  /// What [toJson] made, and the usual for what isn't.
  factory FlashcardReminder.fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const FlashcardReminder();
    final weekdays = switch (json['weekdays']) {
      final List<Object?> days => {
        for (final day in days)
          if (day is int && everyDay.contains(day)) day,
      },
      _ => const <int>{},
    };
    return FlashcardReminder(
      on: json['on'] == true,
      minute: switch (json['minute']) {
        final int minute when minute >= 0 && minute < 24 * 60 => minute,
        _ => usualMinute,
      },
      weekdays: weekdays.isEmpty ? everyDay : weekdays,
    );
  }

  /// 7 PM: school is over, and the day isn't yet.
  static const usualMinute = 19 * 60;

  static const everyDay = {1, 2, 3, 4, 5, 6, 7};

  /// The most reminders set at once. Who doesn't open the app on that many
  /// days isn't reminded again until they do.
  static const most = 14;

  /// How far ahead the first one can be.
  static const farthest = Duration(days: 366);

  final bool on;

  /// The time of the day, in minutes after midnight.
  final int minute;

  /// The days it may come, [DateTime.monday] to [DateTime.sunday]. Never
  /// empty: that's what [on] is for.
  final Set<int> weekdays;

  /// The next reminders after [now], soonest first, when the user's [cards]
  /// are due as they say. There's one on each day that has any due by then:
  /// cards stay due until they're reviewed, which sets the reminders again.
  List<CardsDue> coming(Iterable<CardDue> cards, DateTime now) {
    if (!on) return const [];
    final waiting = [...cards]..sort((a, b) => a.due.compareTo(b.due));
    if (waiting.isEmpty) return const [];
    // Before the first card is due, there's nothing to say.
    final from = waiting.first.due.isAfter(now) ? waiting.first.due : now;
    if (from.isAfter(now.add(farthest))) return const [];
    final start = from.toLocal();
    final titles = <String, String>{};
    final counts = <String, int>{};
    final found = <CardsDue>[];
    var due = 0;
    for (var day = 0; found.length < most && day <= most * 7; day++) {
      final at = DateTime(
        start.year,
        start.month,
        start.day + day,
        minute ~/ 60,
        minute % 60,
      );
      if (!weekdays.contains(at.weekday) || !at.isAfter(now)) continue;
      for (; due < waiting.length && !waiting[due].due.isAfter(at); due++) {
        final card = waiting[due];
        titles[card.notebookId] = card.notebook;
        counts[card.notebookId] = (counts[card.notebookId] ?? 0) + 1;
      }
      if (due == 0) continue;
      final notebooks = counts.keys.toList()
        ..sort((a, b) {
          final byCount = counts[b]!.compareTo(counts[a]!);
          return byCount != 0 ? byCount : titles[a]!.compareTo(titles[b]!);
        });
      found.add((
        at: at.toUtc(),
        count: due,
        notebooks: [for (final id in notebooks) titles[id]!],
      ));
    }
    return found;
  }

  Map<String, Object?> toJson() => {
    'on': on,
    'minute': minute,
    'weekdays': weekdays.toList()..sort(),
  };

  FlashcardReminder copyWith({bool? on, int? minute, Set<int>? weekdays}) =>
      FlashcardReminder(
        on: on ?? this.on,
        minute: minute ?? this.minute,
        weekdays: weekdays ?? this.weekdays,
      );

  @override
  bool operator ==(Object other) =>
      other is FlashcardReminder &&
      other.on == on &&
      other.minute == minute &&
      setEquals(other.weekdays, weekdays);

  @override
  int get hashCode =>
      Object.hash(on, minute, Object.hashAllUnordered(weekdays));
}
