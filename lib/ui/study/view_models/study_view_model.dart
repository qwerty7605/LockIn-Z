import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/ai_repository.dart';
import '../../../data/repositories/notebook_repository.dart';
import '../../../data/repositories/study_repository.dart';
import '../../../domain/models/flashcard.dart';
import '../../../domain/models/quiz.dart';
import '../../../domain/models/summary.dart';

/// The study screen of a notebook: what the AI made from its notes.
class StudyViewModel extends ChangeNotifier {
  StudyViewModel({
    required this._studyRepository,
    required this._aiRepository,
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
  final String notebookId;
  late final StreamSubscription<Object?> _title;
  bool _isDisposed = false;

  bool _isLoading = true;
  String _notebookTitle = '';
  bool _hasKey = true;
  String _model = AiRepository.defaultModel;
  NotebookSummary? _summary;
  bool _isMakingSummary = false;
  List<Flashcard> _flashcards = const [];
  bool _isMakingFlashcards = false;
  List<Flashcard> _reviewQueue = const [];
  int _reviewed = 0;
  bool _answerShown = false;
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

  /// Whether an OpenAI key has been pasted, so the AI can be asked.
  bool get hasKey => _hasKey;

  /// The OpenAI model in use, to tell what requests cost.
  String get model => _model;

  NotebookSummary? get summary => _summary;

  bool get isMakingSummary => _isMakingSummary;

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

  /// The card being reviewed; null when the review is done.
  Flashcard? get reviewCard => _reviewQueue.isEmpty ? null : _reviewQueue.first;

  /// How many cards are left in the review.
  int get reviewLeft => _reviewQueue.length;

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
    if (_isDisposed) return;
    _quiz = quiz;
    _summary = summary;
    _flashcards = flashcards;
    await checkKey();
    _isLoading = false;
    _notify();
  }

  /// Looks again for an OpenAI key, as after the AI settings were open.
  Future<void> checkKey() async {
    final hasKey = await _aiRepository.hasKey();
    final model = await _aiRepository.model();
    _hasKey = hasKey;
    _model = model;
    _notify();
  }

  /// Has the AI summarize the notes, in place of the summary before.
  /// Throws [NothingToStudyException] or [AiException] if it can't.
  Future<Made<NotebookSummary>> makeSummary() => _making(
    () => _isMakingSummary,
    (making) => _isMakingSummary = making,
    () async {
      final made = await _studyRepository.makeSummary(notebookId);
      _summary = made.value;
      return made;
    },
  );

  /// Has the AI make flashcards of the notes, unlike the ones there are.
  /// Throws like [makeSummary].
  Future<Made<List<Flashcard>>> makeFlashcards() => _making(
    () => _isMakingFlashcards,
    (making) => _isMakingFlashcards = making,
    () async {
      final made = await _studyRepository.makeFlashcards(notebookId);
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
    _reviewed = 0;
    _answerShown = false;
    _notify();
  }

  void showAnswer() {
    _answerShown = true;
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

  /// Has the AI write a new quiz on the notes. Throws like [makeSummary].
  Future<Made<Quiz>> makeQuiz() => _making(
    () => _isMakingQuiz,
    (making) => _isMakingQuiz = making,
    () async {
      final made = await _studyRepository.makeQuiz(notebookId);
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
