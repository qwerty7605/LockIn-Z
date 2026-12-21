import 'dart:convert';
import 'dart:math' as math;

import 'package:drift/drift.dart';
import 'package:fsrs/fsrs.dart' as fsrs;
import 'package:uuid/uuid.dart';

import '../../domain/models/ai_usage.dart';
import '../../domain/models/flashcard.dart';
import '../../domain/models/notebook_text.dart';
import '../../domain/models/quiz.dart';
import '../../domain/models/summary.dart';
import '../database/app_database.dart';
import 'ai_repository.dart';
import 'notebook_text_repository.dart';

/// Thrown when a notebook has no words for the AI to study.
class NothingToStudyException implements Exception {
  const NothingToStudyException(this.notebookText);

  /// What was read, to say why there was nothing.
  final NotebookText notebookText;
}

/// What the AI made, what it used, and what it read.
class Made<T> {
  const Made(this.value, {required this.tokens, required this.source});

  final T value;
  final AiTokens tokens;
  final NotebookText source;
}

/// Study material the AI makes from a notebook's notes, and keeps.
class StudyRepository {
  StudyRepository(
    this._db, {
    required this._aiRepository,
    required this._notebookTextRepository,
    this._uuid = const Uuid(),
    math.Random? random,
    DateTime Function()? clock,
  }) : _random = random ?? math.Random(),
       _clock = clock ?? (() => DateTime.now().toUtc());

  final AppDatabase _db;
  final AiRepository _aiRepository;
  final NotebookTextRepository _notebookTextRepository;
  final Uuid _uuid;
  final math.Random _random;
  final DateTime Function() _clock;

  /// Schedules reviews with FSRS: each card comes back just before it
  /// would likely be forgotten, 90% of the time remembered. Without FSRS's
  /// random variation, so a card comes back when its button said.
  static final _scheduler = fsrs.Scheduler(enableFuzzing: false);

  /// How many questions a quiz has, at most, unless more are asked for.
  static const quizLength = 10;

  /// The most questions one quiz can have.
  static const maxQuizLength = 50;

  /// About how many flashcards to ask for at a time, unless more are asked
  /// for.
  static const flashcardsAtOnce = 15;

  /// The most flashcards to ask for at a time.
  static const maxFlashcardsAtOnce = 50;

  /// What every request tells the AI about the notes it gets, before
  /// them. It's the same for every request, and what to make comes after
  /// the notes, so OpenAI can reuse what it read for the next request on
  /// the same notes (see [AiRepository.ask]).
  static const _aboutNotes =
      'You help a student study. You get the text of one of their '
      'notebooks, page by page: typed notes, handwriting read by a computer, '
      'which may have small reading mistakes, and the text of PDF pages. '
      'After the notes, you are told what to make from them. '
      "Use only what the notes say: don't add facts from elsewhere. Keep "
      'names, numbers, dates, formulas and definitions exactly as written, '
      'but fix obvious reading mistakes. Start with the language the notes '
      'are mostly in, then write everything in that language.';

  /// Says which part of the answer's shape to fill in: the shape has room
  /// for every kind of answer (see [_study]).
  static String _only(String part) =>
      ' Fill in `$part`, and set the other parts of the answer to null.';

  /// The most a student's request about what to focus on can be.
  static const maxFocusLength = 500;

  /// [instructions] with the student's own request added, if they made
  /// one: a topic to focus on, a style, a level.
  static String _withFocus(String instructions, String? focus) {
    var asked = focus?.trim() ?? '';
    if (asked.isEmpty) return instructions;
    if (asked.length > maxFocusLength) {
      asked = asked.substring(0, maxFocusLength);
    }
    return '$instructions\n\nThe student asked for this, in their own '
        'words. Follow it as closely as the notes allow, within the rules '
        'above. If it names a topic, cover that topic and leave out the '
        "rest; if the notes say nothing about it, say so in what you write "
        'and work on the closest parts of the notes instead.\n'
        'Student: ${jsonEncode(asked)}';
  }

  /// The latest summary of [notebookId]; null if there's none.
  Future<NotebookSummary?> summary(String notebookId) async {
    final row = await (_db.select(
      _db.summaries,
    )..where((row) => row.notebookId.equals(notebookId))).getSingleOrNull();
    if (row == null) return null;
    return NotebookSummary(
      notebookId: row.notebookId,
      sections: NotebookSummary.sectionsFromJson(jsonDecode(row.content)),
      createdAt: row.createdAt,
    );
  }

  /// Has the AI summarize [notebookId]'s notes, and keeps the summary in
  /// place of the one before. Throws [NothingToStudyException] if the
  /// notebook has no words, or [AiException] if the AI can't answer.
  Future<Made<NotebookSummary>> makeSummary(
    String notebookId, {
    String? focus,
  }) async {
    final notes = await _notes(notebookId);
    final answer = await _aiRepository.ask(
      instructions: _aboutNotes,
      text: notes.text,
      task: _withFocus(
        'Summarize the main ideas for revising. Group them into sections, '
        'in the order the notes cover them, each with a short heading and a '
        'few short points of one sentence or less. Use more sections for '
        'longer notes, and leave nothing important out.${_only('sections')}',
        focus,
      ),
      schemaName: _studyName,
      schema: _study,
    );
    final sections = NotebookSummary.sectionsFromJson(answer.json['sections']);
    if (sections.isEmpty) {
      throw AiException(
        AiProblem.failed,
        detail: 'The summary was empty',
        tokens: answer.tokens,
      );
    }
    final summary = NotebookSummary(
      notebookId: notebookId,
      sections: sections,
      createdAt: _clock(),
    );
    await _db.transaction(() async {
      await _db
          .into(_db.summaries)
          .insertOnConflictUpdate(
            SummariesCompanion.insert(
              notebookId: notebookId,
              content: jsonEncode(summary.sectionsJson()),
              createdAt: summary.createdAt,
            ),
          );
      await _touch(notebookId, summary.createdAt);
    });
    return Made(summary, tokens: answer.tokens, source: notes);
  }

  /// [notebookId]'s flashcards, oldest first.
  Future<List<Flashcard>> flashcards(String notebookId) async => [
    for (final row
        in await (_db.select(_db.flashcards)
              ..where((row) => row.notebookId.equals(notebookId))
              ..orderBy([
                (row) => OrderingTerm(expression: row.createdAt),
                (row) => OrderingTerm(expression: row.id),
              ]))
            .get())
      _flashcard(row),
  ];

  /// Has the AI make [count] flashcards of [notebookId]'s notes (at most
  /// [maxFlashcardsAtOnce]), unlike the ones it has, and adds them, no more
  /// than [count] even if it made more. Throws [NothingToStudyException] or
  /// [AiException] like [makeSummary].
  Future<Made<List<Flashcard>>> makeFlashcards(
    String notebookId, {
    String? focus,
    int count = flashcardsAtOnce,
  }) async {
    final asked = count.clamp(1, maxFlashcardsAtOnce);
    final notes = await _notes(notebookId);
    final existing = await flashcards(notebookId);
    final fronts = [for (final card in existing) '- ${card.front}'];
    final unlike = fronts.isEmpty
        ? ''
        : "\n\nThe student already has cards with these fronts. Don't "
              'repeat them; cover other things:\n${fronts.join('\n')}';
    final answer = await _aiRepository.ask(
      instructions: _aboutNotes,
      text: notes.text,
      task: _withFocus(
        'Make $asked flashcards for remembering the most important ideas, '
        'spread over all of the notes: no more than $asked, and fewer only '
        'if the notes are too short for that many. Each card tests one '
        'thing. The front is a clear question or a term; the back is the '
        'answer, as short as it can be while still complete.'
        '${_only('cards')}$unlike',
        focus,
      ),
      schemaName: _studyName,
      schema: _study,
    );
    final known = {for (final card in existing) _plain(card.front)};
    final now = _time();
    final made = <Flashcard>[];
    final cards = answer.json['cards'];
    for (final card in cards is List ? cards : const []) {
      if (card is! Map) continue;
      final front = card['front'];
      final back = card['back'];
      if (front is! String || back is! String) continue;
      if (front.trim().isEmpty || back.trim().isEmpty) continue;
      if (!known.add(_plain(front))) continue;
      made.add(
        Flashcard(
          id: _uuid.v4(),
          notebookId: notebookId,
          front: front.trim(),
          back: back.trim(),
          due: now,
          // Keeps the AI's order.
          createdAt: now.add(Duration(milliseconds: made.length)),
        ),
      );
    }
    if (made.isEmpty) {
      throw AiException(
        AiProblem.failed,
        detail: 'No new flashcards',
        tokens: answer.tokens,
      );
    }
    final kept = _spreadOut(made, asked);
    await _db.transaction(() async {
      await _db.batch(
        (batch) => batch.insertAll(_db.flashcards, [
          for (final card in kept) _row(card, updatedAt: now),
        ]),
      );
      await _touch(notebookId, now);
    });
    return Made(kept, tokens: answer.tokens, source: notes);
  }

  /// Adds a flashcard the user wrote, due now.
  Future<Flashcard> addFlashcard(
    String notebookId, {
    required String front,
    required String back,
  }) async {
    final now = _time();
    final card = Flashcard(
      id: _uuid.v4(),
      notebookId: notebookId,
      front: front.trim(),
      back: back.trim(),
      due: now,
      createdAt: now,
    );
    await _db.transaction(() async {
      await _db.into(_db.flashcards).insert(_row(card, updatedAt: now));
      await _touch(notebookId, now);
    });
    return card;
  }

  /// Changes the words of the flashcard [id], keeping when it's due.
  Future<void> editFlashcard(
    String id, {
    required String front,
    required String back,
  }) => _db.transaction(() async {
    final now = _time();
    await (_db.update(_db.flashcards)..where((row) => row.id.equals(id))).write(
      FlashcardsCompanion(
        front: Value(front.trim()),
        back: Value(back.trim()),
        updatedAt: Value(now),
      ),
    );
    await _touchNotebookOfCard(id, now);
  });

  Future<void> deleteFlashcard(String id) => _db.transaction(() async {
    await _touchNotebookOfCard(id, _time());
    await (_db.delete(_db.flashcards)..where((row) => row.id.equals(id))).go();
  });

  /// Records that [card] was remembered as [rating] says, and returns it
  /// with when it's next due.
  Future<Flashcard> review(Flashcard card, ReviewRating rating) async {
    final now = _time();
    final scheduled = _scheduler
        .reviewCard(_scheduleOf(card), _ratings[rating]!, reviewDateTime: now)
        .card;
    final reviewed = Flashcard(
      id: card.id,
      notebookId: card.notebookId,
      front: card.front,
      back: card.back,
      due: _rounded(scheduled.due.toUtc()),
      schedule: scheduled.toMap(),
      createdAt: card.createdAt,
    );
    await _db.transaction(() async {
      await (_db.update(
        _db.flashcards,
      )..where((row) => row.id.equals(card.id))).write(
        FlashcardsCompanion(
          due: Value(reviewed.due),
          schedule: Value(jsonEncode(reviewed.schedule)),
          updatedAt: Value(now),
        ),
      );
      await _touch(card.notebookId, now);
    });
    return reviewed;
  }

  /// How long until [card] would come back after each rating, to show on
  /// the buttons.
  Map<ReviewRating, Duration> nextReviews(Flashcard card) {
    final now = _clock();
    return {
      for (final MapEntry(key: rating, value: fsrsRating) in _ratings.entries)
        rating: _scheduler
            .reviewCard(_scheduleOf(card), fsrsRating, reviewDateTime: now)
            .card
            .due
            .difference(now),
    };
  }

  static const _ratings = {
    ReviewRating.again: fsrs.Rating.again,
    ReviewRating.hard: fsrs.Rating.hard,
    ReviewRating.good: fsrs.Rating.good,
    ReviewRating.easy: fsrs.Rating.easy,
  };

  static fsrs.Card _scheduleOf(Flashcard card) {
    final schedule = card.schedule;
    if (schedule == null) {
      return fsrs.Card(
        cardId: card.createdAt.millisecondsSinceEpoch,
        due: card.due.toUtc(),
      );
    }
    double? decimal(Object? value) => value is num ? value.toDouble() : null;
    return fsrs.Card.fromMap({
      ...schedule,
      'stability': decimal(schedule['stability']),
      'difficulty': decimal(schedule['difficulty']),
    });
  }

  static Flashcard _flashcard(FlashcardRow row) {
    final schedule = row.schedule == null ? null : jsonDecode(row.schedule!);
    return Flashcard(
      id: row.id,
      notebookId: row.notebookId,
      front: row.front,
      back: row.back,
      due: row.due,
      schedule: schedule is Map<String, Object?> ? schedule : null,
      createdAt: row.createdAt,
    );
  }

  static FlashcardsCompanion _row(
    Flashcard card, {
    required DateTime updatedAt,
  }) => FlashcardsCompanion.insert(
    id: card.id,
    notebookId: card.notebookId,
    front: card.front,
    back: card.back,
    due: card.due,
    schedule: Value(card.schedule == null ? null : jsonEncode(card.schedule)),
    createdAt: card.createdAt,
    updatedAt: updatedAt,
  );

  /// The latest quiz on [notebookId]; null if there's none.
  Future<Quiz?> quiz(String notebookId) async {
    final row = await (_db.select(
      _db.quizzes,
    )..where((row) => row.notebookId.equals(notebookId))).getSingleOrNull();
    if (row == null) return null;
    return Quiz(
      notebookId: row.notebookId,
      questions: Quiz.questionsFromJson(jsonDecode(row.questions)),
      createdAt: row.createdAt,
      lastScore: row.lastScore,
    );
  }

  /// Has the AI write a multiple-choice quiz of up to [count] questions on
  /// [notebookId]'s notes (at most [maxQuizLength]), and keeps it in place
  /// of the one before. Throws like [makeSummary].
  Future<Made<Quiz>> makeQuiz(
    String notebookId, {
    String? focus,
    int count = quizLength,
  }) async {
    final asked = count.clamp(1, maxQuizLength);
    final notes = await _notes(notebookId);
    final answer = await _aiRepository.ask(
      instructions: _aboutNotes,
      text: notes.text,
      task: _withFocus(
        'Write a multiple-choice quiz of $asked questions, spread over all '
        'of the notes (fewer only if the notes are too short for that '
        'many), that checks understanding of the most important ideas, not '
        'just wording. Each question has 4 choices, exactly one of them '
        'right; the wrong ones are believable mistakes. Give the number of '
        'the right choice, counting from 0, and a one or two sentence '
        "explanation of why it's right.${_only('questions')}",
        focus,
      ),
      schemaName: _studyName,
      schema: _study,
    );
    final questions = _spreadOut([
      for (final question in Quiz.questionsFromJson(answer.json['questions']))
        _shuffled(question),
    ], asked);
    if (questions.isEmpty) {
      throw AiException(
        AiProblem.failed,
        detail: 'The quiz was empty',
        tokens: answer.tokens,
      );
    }
    final quiz = Quiz(
      notebookId: notebookId,
      questions: questions,
      createdAt: _clock(),
    );
    await _db.transaction(() async {
      await _db
          .into(_db.quizzes)
          .insertOnConflictUpdate(
            QuizzesCompanion.insert(
              notebookId: notebookId,
              questions: jsonEncode([
                for (final question in questions) question.toJson(),
              ]),
              lastScore: const Value(null),
              createdAt: quiz.createdAt,
            ),
          );
      await _touch(notebookId, quiz.createdAt);
    });
    return Made(quiz, tokens: answer.tokens, source: notes);
  }

  /// Keeps how many of [notebookId]'s quiz questions were answered right.
  Future<void> setQuizScore(String notebookId, int score) =>
      _db.transaction(() async {
        await (_db.update(_db.quizzes)
              ..where((row) => row.notebookId.equals(notebookId)))
            .write(QuizzesCompanion(lastScore: Value(score)));
        await _touch(notebookId, _clock());
      });

  /// Marks [notebookId] changed at [now], so backups take what changed.
  Future<void> _touch(String notebookId, DateTime now) =>
      (_db.update(_db.notebooks)..where((row) => row.id.equals(notebookId)))
          .write(NotebooksCompanion(updatedAt: Value(now)));

  Future<void> _touchNotebookOfCard(String cardId, DateTime now) async {
    final card = await (_db.select(
      _db.flashcards,
    )..where((row) => row.id.equals(cardId))).getSingleOrNull();
    if (card != null) await _touch(card.notebookId, now);
  }

  /// [question] with its choices in a random order, as AIs tend to put the
  /// right one in the same place.
  /// [items], cut down to [count] if there are more, by leaving out some
  /// from all along them rather than the last ones: the AI goes through
  /// the notes in order, so what's kept still covers all of them.
  static List<T> _spreadOut<T>(List<T> items, int count) => [
    if (items.length <= count)
      ...items
    else if (count == 1)
      items.first
    else
      for (var i = 0; i < count; i++)
        items[i * (items.length - 1) ~/ (count - 1)],
  ];

  QuizQuestion _shuffled(QuizQuestion question) {
    final order = [for (var i = 0; i < question.choices.length; i++) i]
      ..shuffle(_random);
    return QuizQuestion(
      question: question.question,
      choices: [for (final i in order) question.choices[i]],
      answer: order.indexOf(question.answer),
      explanation: question.explanation,
    );
  }

  /// Now, to the millisecond. Times are kept as text, which sorts as time
  /// only when all have the same digits.
  DateTime _time() => _rounded(_clock());

  static DateTime _rounded(DateTime time) =>
      time.subtract(Duration(microseconds: time.microsecond));

  /// [text] without case, spaces or punctuation, to tell repeats.
  static String _plain(String text) => text.toLowerCase().replaceAll(
    RegExp(r'[^\p{L}\p{N}]', unicode: true),
    '',
  );

  Future<NotebookText> _notes(String notebookId) async {
    final notes = await _notebookTextRepository.read(notebookId);
    if (notes.isEmpty) throw NothingToStudyException(notes);
    return notes;
  }

  // JSON schemas, in the strict form OpenAI's structured answers need:
  // every property required, and no others allowed.
  static const _string = {'type': 'string'};

  static Map<String, Object?> _list(Map<String, Object?> items) => {
    'type': 'array',
    'items': items,
  };

  /// The shape of an answer with [properties], after the language the
  /// notes are in. Naming it first keeps the AI writing in it: asked only
  /// to keep to the notes' language, it wrote summaries of English notes in
  /// Spanish or Italian four times out of four.
  static Map<String, Object?> _answer(Map<String, Object?> properties) =>
      _object({'language': _string, ...properties});

  /// The name of [_study].
  static const _studyName = 'study';

  /// The shape of every answer, with room for a summary's sections,
  /// flashcards and quiz questions; each request fills in one and leaves
  /// the others null. OpenAI reuses what it read only for a request whose
  /// shape is the same too, so with one shape for all three, making cards
  /// or a quiz soon after a summary of the same notes reads them again for
  /// a tenth of the price.
  static final _study = _answer({
    'sections': _orNull(
      _list(_object({'heading': _string, 'points': _list(_string)})),
    ),
    'cards': _orNull(_list(_object({'front': _string, 'back': _string}))),
    'questions': _orNull(
      _list(
        _object({
          'question': _string,
          'choices': _list(_string),
          'answer': {'type': 'integer'},
          'explanation': _string,
        }),
      ),
    ),
  });

  /// [schema], or null.
  static Map<String, Object?> _orNull(Map<String, Object?> schema) => {
    'anyOf': [
      schema,
      {'type': 'null'},
    ],
  };

  static Map<String, Object?> _object(Map<String, Object?> properties) => {
    'type': 'object',
    'properties': properties,
    'required': properties.keys.toList(),
    'additionalProperties': false,
  };
}
