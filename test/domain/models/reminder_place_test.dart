import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/reminder_place.dart';

void main() {
  test('a reminder leads where its words say', () {
    expect(ReminderPlace.from('flashcards'), isA<DueFlashcards>());
    expect(
      ReminderPlace.from('planner 2026-12-28'),
      PlannerDay(DateTime(2026, 12, 28)),
    );
    for (final place in [
      const DueFlashcards(),
      PlannerDay(DateTime(2028, 2, 29, 23, 59)),
    ]) {
      expect(ReminderPlace.from(place.inWords), place);
    }
  });

  test('words another app makes up lead nowhere', () {
    for (final words in [
      null,
      '',
      'Flashcards',
      'flashcards ',
      'planner',
      'planner ',
      'planner 2026-12-28 ',
      'planner 2026-12-28\n',
      'planner 2026-12-28T10:00',
      'planner 2026-02-30',
      'planner 2027-02-29',
      'planner 2026-13-01',
      'planner 2026-00-10',
      'planner 0000-01-01',
      'planner 1899-12-31',
      'planner 9999-12-31',
      'planner -2026-12-28',
      'planner 2026-1-2',
      'planner ٢٠٢٦-١٢-٢٨',
      'planner/../notebooks/1',
      '/planner?day=2026-12-28',
      'notebooks/1',
    ]) {
      expect(ReminderPlace.from(words), isNull, reason: '$words');
    }
  });
}
