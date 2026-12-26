import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/flashcard_reminder.dart';

void main() {
  // A Sunday, at noon.
  final now = DateTime(2026, 12, 27, 12);
  CardDue card(DateTime due, [String notebook = 'Biology']) =>
      (due: due.toUtc(), notebookId: notebook, notebook: notebook);
  const on = FlashcardReminder(on: true);

  /// The days and counts of what comes, such as "27: 3".
  List<String> days(List<CardsDue> coming) => [
    for (final CardsDue(:at, :count) in coming) '${at.toLocal().day}: $count',
  ];

  test('comes every day that has cards due by then, and says how many', () {
    final coming = on.coming([
      card(DateTime(2026, 12, 30, 19)),
      card(DateTime(2026, 12, 20)),
      card(DateTime(2026, 12, 29, 20)),
      card(DateTime(2026, 12, 27, 18)),
    ], now);

    expect(days(coming).take(5), ['27: 2', '28: 2', '29: 2', '30: 4', '31: 4']);
    expect(coming, hasLength(FlashcardReminder.most));
    for (final CardsDue(:at) in coming) {
      expect(at.isUtc, isTrue);
      expect((at.toLocal().hour, at.toLocal().minute), (19, 0));
    }
  });

  test('is quiet when it is off, and without cards', () {
    final cards = [card(DateTime(2026, 12, 20))];
    expect(const FlashcardReminder().coming(cards, now), isEmpty);
    expect(on.coming(const [], now), isEmpty);
  });

  test('waits for cards that are only due in some weeks', () {
    final coming = on.coming([
      card(DateTime(2027, 1, 20, 8)),
      card(DateTime(2027, 1, 22, 8)),
    ], now);
    expect(days(coming).take(4), ['20: 1', '21: 1', '22: 2', '23: 2']);
    expect(coming.first.at, DateTime(2027, 1, 20, 19).toUtc());

    // Someone could send a card that's due in a thousand years.
    expect(on.coming([card(DateTime(2200))], now), isEmpty);
  });

  test('starts tomorrow once the time has passed', () {
    final cards = [card(DateTime(2026, 12, 20))];
    final evening = DateTime(2026, 12, 27, 19);
    expect(days(on.coming(cards, evening)).first, '28: 1');
    expect(
      days(on.coming(cards, evening.subtract(const Duration(minutes: 1))))
          .first,
      '27: 1',
    );
  });

  test('comes at the time and on the days the user picks', () {
    final coming = const FlashcardReminder(
      on: true,
      minute: 6 * 60 + 30,
      weekdays: {DateTime.monday, DateTime.friday},
    ).coming([card(DateTime(2026, 12, 20))], now);
    expect(
      [for (final CardsDue(:at) in coming.take(4)) at.toLocal()],
      [
        DateTime(2026, 12, 28, 6, 30),
        DateTime(2027, 1, 1, 6, 30),
        DateTime(2027, 1, 4, 6, 30),
        DateTime(2027, 1, 8, 6, 30),
      ],
    );
    expect(coming, hasLength(FlashcardReminder.most));
  });

  test('names the notebooks, the one with the most cards first', () {
    final old = DateTime(2026, 12, 20);
    final coming = on.coming([
      card(old, 'Physics'),
      card(old, 'Chemistry'),
      card(old),
      card(old, 'Chemistry'),
      card(DateTime(2026, 12, 28, 8), 'History'),
    ], now);
    expect(coming[0].notebooks, ['Chemistry', 'Biology', 'Physics']);
    expect(coming[1].notebooks, ['Chemistry', 'Biology', 'History', 'Physics']);
  });

  test('two notebooks can have the same title', () {
    final coming = on.coming([
      for (final id in ['1', '2'])
        (due: DateTime.utc(2026), notebookId: id, notebook: 'Notes'),
    ], now);
    expect(coming.first.notebooks, ['Notes', 'Notes']);
  });

  test('is kept as it was set', () {
    const reminder = FlashcardReminder(
      on: true,
      minute: 0,
      weekdays: {DateTime.sunday, DateTime.tuesday},
    );
    expect(FlashcardReminder.fromJson(reminder.toJson()), reminder);
    expect(reminder.toJson()['weekdays'], [2, 7]);
  });

  test('is the usual one for what was damaged', () {
    for (final json in [
      null,
      7,
      'on',
      <Object?>[],
      <String, Object?>{},
      {'on': 'yes', 'minute': -1, 'weekdays': 'all'},
      {'on': 1, 'minute': 24 * 60, 'weekdays': <Object?>[]},
      {
        'minute': 12.5,
        'weekdays': [0, 8, null, 'Monday', -1],
      },
    ]) {
      expect(
        FlashcardReminder.fromJson(json),
        const FlashcardReminder(),
        reason: '$json',
      );
    }
    expect(
      FlashcardReminder.fromJson({
        'on': true,
        'minute': 5,
        'weekdays': [1, 1, 9],
      }),
      const FlashcardReminder(on: true, minute: 5, weekdays: {1}),
    );
  });
}
