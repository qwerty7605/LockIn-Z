import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/ai_repository.dart';
import '../../../data/repositories/notebook_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/study_repository.dart';
import '../../../domain/models/flashcard.dart';
import '../../../domain/models/quiz.dart';
import '../../../domain/models/summary.dart';

/// The study screen of a notebook: what the AI made from its notes.
class StudyViewModel extends ChangeNotifier {
  StudyViewModel({
    required this._studyRepository,
    required this._aiRepository,
    required this._settingsRepository,
    required NotebookRepository notebookRepository,
    required this.notebookId,
  }) {
    _title = notebookRepository.watchNotebook(notebookId).listen((notebook) {
      if (notebook == null) return;
      _notebookTitle = notebook.title;
      notifyListeners();
    });
    _load();
  }

  final StudyRepository _studyRepository;
  final AiRepository _aiRepository;
  final SettingsRepository _settingsRepository;
  final String notebookId;
  late final StreamSubscription<Object?> _title;
  bool _isDisposed = false;

  bool _isLoading = true;
  bool _isUnlocked = false;
  String _notebookTitle = '';
  NotebookSummary? _summary;
  bool _isMakingSummary = false;
  List<Flashcard> _flashcards = const [];
  bool _isMakingFlashcards = false;
  List<Flashcard> _reviewQueue = const [];
  int _reviewed = 0;
  bool _answerShown = false;
  bool _spacedReview = true;
  bool _isPracticing = false;
  int _practiceAt = 0;
  Quiz? _quiz;
  bool _isMakingQuiz = false;
  int? _question;
  int? _chosen;
  int _rightAnswers = 0;

  /// Cards forgotten in a review come back at its end: they're due again
  /// within a minute. Others wait for the time their button showed.
  static const _sameReview = Duration(minutes: 2);

  bool get isLoading => _isLoading;

  String get notebookTitle => _notebookTitle;

  /// Whether the AI can be asked: this build has an AI server, and a code
  /// has opened the study tools on this device.
  bool get canUseAi => _aiRepository.isAvailable && _isUnlocked;

  /// Whether the study tools are closed here until a code is entered.
  bool get isLocked => _aiRepository.isAvailable && !_isUnlocked;

  /// Opens the study tools with [code]. Throws [AiException], with
  /// [AiProblem.locked] if the code doesn't work.
  Future<void> unlock(String code) async {
    await _aiRepository.unlock(code);
    _isUnlocked = true;
    _notify();
  }

  /// The OpenAI model in use, to tell what requests cost.
  String get model => AiRepository.model;

  NotebookSummary? get summary => _summary;

  bool get isMakingSummary => _isMakingSummary;

  /// What the student last asked the AI to focus on, for each kind of
  /// thing it makes, while this screen is open.
  final Map<String, String> lastFocus = {};

  /// How many the student last asked for, for each kind of thing it makes
  /// that they can say how many of, while this screen is open.
  final Map<String, int> lastAmount = {};

  /// The flashcards, oldest first.
  List<Flashcard> get flashcards => _flashcards;

  bool get isMakingFlashcards => _isMakingFlashcards;

  /// How many flashcards are due to review now.
  int get dueCount => _flashcards.where((card) => card.isDue(_now())).length;

  /// When the next flashcard that isn't due now will be; null if none.
  DateTime? get nextDue {
    final now = _now();
    DateTime? next;
    for (final card in _flashcards) {
      if (!card.isDue(now) && (next == null || card.due.isBefore(next))) {
        next = card.due;
      }
    }
    return next;
  }

  Quiz? get quiz => _quiz;

  bool get isMakingQuiz => _isMakingQuiz;

  /// Whether the quiz is being taken, or its score shows.
  bool get isTakingQuiz => _question != null;

  /// The number of the question being answered, from 0; equal to the
  /// number of questions once the quiz is done.
  int get questionNumber => _question ?? 0;

  QuizQuestion? get question {
    final questions = _quiz?.questions ?? const [];
    final number = _question;
    return number == null || number >= questions.length
        ? null
        : questions[number];
  }

  /// The choice picked for [question]; null until one is.
  int? get chosen => _chosen;

  /// How many questions have been answered right.
  int get rightAnswers => _rightAnswers;

  /// Whether reviews are rated, so cards come back just before they'd be
  /// forgotten. Off, Practice flips through every card instead.
  bool get spacedReview => _spacedReview;

  Future<void> setSpacedReview(bool value) async {
    _spacedReview = value;
    _notify();
    await _settingsRepository.setSpacedReview(value);
  }

  /// Whether the cards are being flipped through, unrated, rather than
  /// reviewed.
  bool get isPracticing => _isPracticing;

  /// The card being reviewed; null when the review is done.
  Flashcard? get reviewCard => _isPracticing
      ? (_practiceAt < _reviewQueue.length ? _reviewQueue[_practiceAt] : null)
      : (_reviewQueue.isEmpty ? null : _reviewQueue.first);

  /// How many cards are left in the review, counting the one showing.
  int get reviewLeft =>
      _isPracticing ? _reviewQueue.length - _practiceAt : _reviewQueue.length;

  /// Where the practice is, from 1, and how many cards it has.
  ({int at, int of}) get practicePlace =>
      (at: _practiceAt + 1, of: _reviewQueue.length);

  /// How many cards have been answered in the review.
  int get reviewed => _reviewed;

  /// Whether the review card's answer shows.
  bool get answerShown => _answerShown;

  /// How long the review card would wait after each rating.
  Map<ReviewRating, Duration> get nextReviews {
    final card = reviewCard;
    return card == null ? const {} : _studyRepository.nextReviews(card);
  }

  Future<void> _load() async {
    final summary = await _studyRepository.summary(notebookId);
    final flashcards = await _studyRepository.flashcards(notebookId);
    final quiz = await _studyRepository.quiz(notebookId);
    final spacedReview = await _settingsRepository.spacedReview();
    final unlocked = await _aiRepository.isUnlocked();
    if (_isDisposed) return;
    _spacedReview = spacedReview;
    _isUnlocked = unlocked;
    _quiz = quiz;
    _summary = summary;
    _flashcards = flashcards;
    _isLoading = false;
    _notify();
  }

  /// Has the AI summarize the notes, in place of the summary before.
  /// Throws [NothingToStudyException] or [AiException] if it can't.
  Future<Made<NotebookSummary>> makeSummary({String? focus}) => _making(
    () => _isMakingSummary,
    (making) => _isMakingSummary = making,
    () async {
      final made = await _studyRepository.makeSummary(notebookId, focus: focus);
      _summary = made.value;
      return made;
    },
  );

  /// Has the AI make about [count] flashcards of the notes, unlike the
  /// ones there are. Throws like [makeSummary].
  Future<Made<List<Flashcard>>> makeFlashcards({
    String? focus,
    int count = StudyRepository.flashcardsAtOnce,
  }) => _making(
    () => _isMakingFlashcards,
    (making) => _isMakingFlashcards = making,
    () async {
      final made = await _studyRepository.makeFlashcards(
        notebookId,
        focus: focus,
        count: count,
      );
      _flashcards = [..._flashcards, ...made.value];
      return made;
    },
  );

  Future<void> addFlashcard({
    required String front,
    required String back,
  }) async {
    final card = await _studyRepository.addFlashcard(
      notebookId,
      front: front,
      back: back,
    );
    _flashcards = [..._flashcards, card];
    _notify();
  }

  Future<void> editFlashcard(
    Flashcard card, {
    required String front,
    required String back,
  }) async {
    await _studyRepository.editFlashcard(card.id, front: front, back: back);
    _flashcards = await _studyRepository.flashcards(notebookId);
    _notify();
  }

  Future<void> deleteFlashcard(Flashcard card) async {
    await _studyRepository.deleteFlashcard(card.id);
    _flashcards = [
      for (final other in _flashcards)
        if (other.id != card.id) other,
    ];
    _reviewQueue = [
      for (final other in _reviewQueue)
        if (other.id != card.id) other,
    ];
    _notify();
  }

  /// Starts reviewing the cards due now, the longest due first.
  void startReview() {
    final now = _now();
    _reviewQueue = [
      for (final card in _flashcards)
        if (card.isDue(now)) card,
    ]..sort((a, b) => a.due.compareTo(b.due));
    _isPracticing = false;
    _reviewed = 0;
    _answerShown = false;
    _notify();
  }

  /// Starts flipping through every card, in order, without rating them or
  /// changing when they're due.
  void startPractice() {
    _reviewQueue = List.of(_flashcards);
    _isPracticing = true;
    _practiceAt = 0;
    _reviewed = 0;
    _answerShown = false;
    _notify();
  }

  void showAnswer() {
    _answerShown = true;
    _notify();
  }

  /// Turns the card over: shows the answer, or hides it again.
  void flipCard() {
    if (reviewCard == null) return;
    _answerShown = !_answerShown;
    _notify();
  }

  /// In practice, goes on to the next card; after the last, it's done.
  void nextCard() {
    if (!_isPracticing || reviewCard == null) return;
    _practiceAt++;
    _reviewed = _practiceAt;
    _answerShown = false;
    _notify();
  }

  /// In practice, goes back to the card before.
  void previousCard() {
    if (!_isPracticing || _practiceAt == 0) return;
    _practiceAt--;
    _answerShown = false;
    _notify();
  }

  /// Records how well the review card's answer was remembered, and moves
  /// on. A card that's due again soon comes back at the end.
  Future<void> rate(ReviewRating rating) async {
    final card = reviewCard;
    if (card == null) return;
    final reviewed = await _studyRepository.review(card, rating);
    _flashcards = [
      for (final other in _flashcards) other.id == card.id ? reviewed : other,
    ];
    _reviewQueue = [
      ..._reviewQueue.skip(1),
      if (reviewed.due.isBefore(_now().add(_sameReview))) reviewed,
    ];
    _reviewed++;
    _answerShown = false;
    _notify();
  }

  /// Has the AI write a new quiz of up to [count] questions on the notes.
  /// Throws like [makeSummary].
  Future<Made<Quiz>> makeQuiz({
    String? focus,
    int count = StudyRepository.quizLength,
  }) => _making(
    () => _isMakingQuiz,
    (making) => _isMakingQuiz = making,
    () async {
      final made = await _studyRepository.makeQuiz(
        notebookId,
        focus: focus,
        count: count,
      );
      _quiz = made.value;
      _question = null;
      return made;
    },
  );

  void startQuiz() {
    if (_quiz == null) return;
    _question = 0;
    _chosen = null;
    _rightAnswers = 0;
    _notify();
  }

  /// Answers the question with [choice], once.
  void choose(int choice) {
    final question = this.question;
    if (question == null || _chosen != null) return;
    _chosen = choice;
    if (choice == question.answer) _rightAnswers++;
    _notify();
  }

  /// Goes on to the next question, or to the score after the last, which
  /// is kept.
  Future<void> nextQuestion() async {
    final quiz = _quiz;
    final number = _question;
    if (quiz == null || number == null || _chosen == null) return;
    _question = number + 1;
    _chosen = null;
    if (_question == quiz.questions.length) {
      _quiz = Quiz(
        notebookId: quiz.notebookId,
        questions: quiz.questions,
        createdAt: quiz.createdAt,
        lastScore: _rightAnswers,
      );
      await _studyRepository.setQuizScore(notebookId, _rightAnswers);
    }
    _notify();
  }

  /// Leaves the quiz or its score.
  void closeQuiz() {
    _question = null;
    _chosen = null;
    _notify();
  }

  static DateTime _now() => DateTime.now().toUtc();

  /// Runs [make] while showing it's busy, one at a time per kind.
  Future<T> _making<T>(
    bool Function() isBusy,
    void Function(bool busy) setBusy,
    Future<T> Function() make,
  ) async {
    if (isBusy()) throw StateError('Already making it');
    setBusy(true);
    _notify();
    try {
      return await make();
    } on AiException catch (error) {
      // The server doesn't take this device's code anymore.
      if (error.problem == AiProblem.locked) _isUnlocked = false;
      rethrow;
    } finally {
      setBusy(false);
      _notify();
    }
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _title.cancel();
    super.dispose();
  }
}
