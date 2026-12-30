import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/flashcard_reminder_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/repositories/study_repository.dart';
import 'package:lockin_z/data/services/reminders.dart';
import 'package:lockin_z/domain/models/flashcard.dart';
import 'package:lockin_z/domain/models/flashcard_reminder.dart';
import 'package:lockin_z/domain/models/reminder_place.dart';
import 'package:lockin_z/domain/models/study_timer.dart';

import '../../helpers/ai.dart';
import '../../helpers/reminders.dart';
import '../../helpers/study.dart';

void main() {
  late AppDatabase db;
  late DateTime now;
  late FakeReminders reminders;
  late StudyRepository study;
  late SettingsRepository settings;
  late ReminderRepository reminderRepository;
  late FlashcardReminderRepository repository;

  setUp(() {
    // At noon.
    now = DateTime(2026, 12, 27, 12).toUtc();
    db = AppDatabase(NativeDatabase.memory());
    reminders = FakeReminders();
    study = studyRepository(db, openAi: FakeOpenAi(), clock: () => now);
    settings = SettingsRepository(db);
    reminderRepository = ReminderRepository(reminders, clock: () => now);
    repository = FlashcardReminderRepository(
      study,
      settings,
      reminderRepository,
      clock: () => now,
    );
  });
  tearDown(() async {
    repository.dispose();
    await db.close();
  });

  Future<String> notebook(String title, {int cards = 0}) async {
    final notebook = await NotebookRepository(db).createNotebook(title);
    for (var i = 0; i < cards; i++) {
      await study.addFlashcard(notebook.id, front: 'Question $i', back: 'So');
    }
    return notebook.id;
  }

  /// Lets everything that was just changed reach the phone.
  Future<void> settle() async {
    for (var i = 0; i < 20; i++) {
      await pumpEventQueue();
      await repository.finish();
    }
  }

  Future<void> turnOn([
    FlashcardReminder reminder = const FlashcardReminder(on: true),
  ]) async {
    await settings.setFlashcardReminder(reminder);
    await settle();
  }

  /// What the phone would say, soonest first.
  List<String> said() => [
    for (final id in reminders.scheduled.keys.toList()..sort())
      '${reminders.scheduled[id]!.at.toLocal().day}: '
          '${reminders.scheduled[id]!.title}, '
          '${reminders.scheduled[id]!.body}',
  ];

  test('reminds each day of the cards that are due', () async {
    await notebook('Biology', cards: 2);
    repository.startSyncing();
    await settle();
    // The phone isn't even asked before the user wants it.
    expect(reminders.changes, 0);

    await turnOn();

    expect(reminders.scheduled, hasLength(FlashcardReminder.most));
    expect(said().first, '27: 2 flashcards to review, Biology');
    for (final MapEntry(key: id, :value) in reminders.scheduled.entries) {
      expect(value.channel, ReminderChannel.flashcards);
      expect(value.at.toLocal().hour, 19);
      expect(reminders.leadsTo[id], const DueFlashcards());
      // One day's is gone when the next one's comes.
      expect(reminders.goesAfter[id], lessThan(const Duration(days: 1)));
    }
  });

  test('a review moves the reminder to when the cards come back', () async {
    final id = await notebook('Biology', cards: 1);
    repository.startSyncing();
    await turnOn();
    final [card] = await study.flashcards(id);

    final reviewed = await study.review(card, ReviewRating.easy);
    await settle();

    final due = reviewed.due.toLocal();
    expect(due.difference(now).inDays, greaterThan(1));
    final first = reminders.scheduled.values
        .map((reminder) => reminder.at)
        .reduce((a, b) => a.isBefore(b) ? a : b)
        .toLocal();
    expect(first.isAfter(due), isTrue);
    expect(first.difference(due), lessThan(const Duration(days: 1)));
    // The one that shows now has nothing to say any more.
    expect(reminders.cancelled, isNotEmpty);
  });

  test('keeps what shows while cards are still due', () async {
    final id = await notebook('Biology', cards: 2);
    repository.startSyncing();
    await turnOn();
    // It came, and the user opens the app.
    now = DateTime(2026, 12, 27, 19, 5).toUtc();
    final today = reminders.scheduled.keys.reduce((a, b) => a < b ? a : b);
    reminders.scheduled.remove(today);
    reminders.cancelled.clear();
    final [first, second] = await study.flashcards(id);

    await study.review(first, ReviewRating.easy);
    await settle();
    expect(reminders.cancelled, isNot(contains(today)));

    await study.review(second, ReviewRating.easy);
    await settle();
    expect(reminders.cancelled, contains(today));
  });

  test('sets only what a review changes', () async {
    final id = await notebook('Biology', cards: 1);
    // Due in three days.
    await (db.update(
      db.flashcards,
    )..where((f) => f.notebookId.equals(id))).write(
      FlashcardsCompanion(due: Value(now.add(const Duration(days: 3)))),
    );
    repository.startSyncing();
    await turnOn();
    expect(said().first, '30: 1 flashcard to review, Biology');
    final before = reminders.changes;

    // The words don't matter to the reminder.
    final [card] = await study.flashcards(id);
    await study.editFlashcard(card.id, front: 'Else?', back: 'So');
    await settle();

    // Nothing's due now, so what might show from today and yesterday goes.
    expect(reminders.changes - before, 2);
  });

  test('leaves out notebooks in Recently deleted', () async {
    final biology = await notebook('Biology', cards: 1);
    await notebook('Physics', cards: 3);
    repository.startSyncing();
    await turnOn();
    expect(said().first, '27: 4 flashcards to review, Physics and Biology');

    final notebooks = NotebookRepository(db);
    await notebooks.moveToBin(biology);
    await settle();
    expect(said().first, '27: 3 flashcards to review, Physics');

    await notebooks.restoreFromBin(biology);
    await settle();
    expect(said().first, '27: 4 flashcards to review, Physics and Biology');

    await notebooks.deleteNotebook(biology);
    await settle();
    expect(said().first, '27: 3 flashcards to review, Physics');
  });

  test('says nothing more once it is turned off', () async {
    await notebook('Biology', cards: 1);
    repository.startSyncing();
    await turnOn();
    expect(reminders.scheduled, isNotEmpty);

    await turnOn(const FlashcardReminder());
    expect(reminders.scheduled, isEmpty);

    // Nor when cards change.
    await notebook('Physics', cards: 1);
    await settle();
    expect(reminders.scheduled, isEmpty);
  });

  test('goes even if the app was closed as it was turned off', () async {
    await notebook('Biology', cards: 1);
    repository.startSyncing();
    await turnOn();
    repository.dispose();
    await settings.setFlashcardReminder(const FlashcardReminder());

    // The next start of the app.
    repository = FlashcardReminderRepository(
      study,
      settings,
      ReminderRepository(reminders, clock: () => now),
      clock: () => now,
    )..startSyncing();
    await settle();
    expect(reminders.scheduled, isEmpty);
  });

  test('needs Smart review, as no card is due without it', () async {
    await notebook('Biology', cards: 1);
    repository.startSyncing();
    await turnOn();

    await settings.setSpacedReview(false);
    await settle();
    expect(reminders.scheduled, isEmpty);
    expect(await repository.coming(), isEmpty);

    await settings.setSpacedReview(true);
    await settle();
    expect(reminders.scheduled, isNotEmpty);
  });

  test('names two notebooks at most, and no long title in full', () async {
    await notebook('A${'a' * 100}\n\n  notes', cards: 4);
    await notebook('Physics', cards: 3);
    await notebook('Chemistry', cards: 2);
    await notebook('History', cards: 1);
    repository.startSyncing();
    await turnOn();
    expect(
      said().first,
      '27: 10 flashcards to review, A${'a' * 39}…, Physics and 2 more',
    );
  });

  test('leaves the study timer and the planner alone', () async {
    await notebook('Biology', cards: 1);
    final timer = StudyTimer(
      phase: TimerPhase.focus,
      endsAt: now.add(const Duration(minutes: 25)),
    );
    await reminderRepository.syncTimer(timer);
    final others = {...reminders.scheduled};
    expect(others, isNotEmpty);
    repository.startSyncing();
    await turnOn();
    final cards = {...reminders.scheduled}
      ..removeWhere((id, _) => others.containsKey(id));
    expect(cards, hasLength(FlashcardReminder.most));

    // And they leave it alone.
    await reminderRepository.syncPlanner(const []);
    await reminderRepository.syncTimer(const StudyTimer());
    expect(reminders.scheduled.keys, containsAll(cards.keys));

    await reminderRepository.syncTimer(timer);
    await turnOn(const FlashcardReminder());
    expect(reminders.scheduled.keys.toSet(), others.keys.toSet());
  });
}
