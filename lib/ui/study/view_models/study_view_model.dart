import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/ai_repository.dart';
import '../../../data/repositories/notebook_repository.dart';
import '../../../data/repositories/plan_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/study_repository.dart';
import '../../../domain/models/ai_usage.dart';
import '../../../domain/models/flashcard.dart';
import '../../../domain/models/notebook_text.dart';
import '../../../domain/models/quiz.dart';
import '../../../domain/models/study_plan.dart';
import '../../../domain/models/summary.dart';
import 'card_review.dart';

/// The study screen of a notebook: what the AI made from its notes.
class StudyViewModel extends ChangeNotifier with CardReview {
  StudyViewModel({
    required this.studyRepository,
    required this._aiRepository,
    required this._planRepository,
    required this._settingsRepository,
    required NotebookRepository notebookRepository,
    required this.notebookId,
  }) {
    _planRepository.addListener(_notify);
    unawaited(_planRepository.refresh());
    _title = notebookRepository.watchNotebook(notebookId).listen((notebook) {
      if (notebook == null) return;
      _notebookTitle = notebook.title;
      notifyListeners();
    });
    _cards = studyRepository.cardChanges.listen((_) => _reloadCards());
    _load();
    // The first time, the phone takes a second or two to answer this, in
    // which a button that asks it seems to do nothing.
    if (canUseAi) hasUnreadHandwriting().ignore();
  }

  @override
  final StudyRepository studyRepository;
  final AiRepository _aiRepository;
  final PlanRepository _planRepository;
  final SettingsRepository _settingsRepository;
  final String notebookId;
  late final StreamSubscription<Object?> _title;
  late final StreamSubscription<void> _cards;
  bool _isDisposed = false;

  bool _isLoading = true;
  String _notebookTitle = '';
  NotebookSummary? _summary;
  bool _isMakingSummary = false;
  List<Flashcard> _flashcards = const [];
  bool _isMakingFlashcards = false;
  bool _spacedReview = true;
  Quiz? _quiz;
  bool _isMakingQuiz = false;
  ScanProgress? _scanProgress;
  int? _question;
  int? _chosen;
  int _rightAnswers = 0;

  bool get isLoading => _isLoading;

  String get notebookTitle => _notebookTitle;

  /// Whether this build can ask the AI.
  bool get canUseAi => _aiRepository.isAvailable;

  /// Whether the user can have it make something now: once plans count,
  /// that takes one that isn't used up, or the free try.
  bool get canMake => canUseAi && _planRepository.canMake;

  /// The plans there are, and the user's.
  PlansOverview get plans => _planRepository.plans;

  /// What day it is for them.
  DateTime get planNow => _planRepository.now;

  /// How many pages the notebook has, and whether any are a PDF's.
  Future<({int count, bool hasPdf})> pages() =>
      studyRepository.pagesOf(notebookId);

  /// About how much there is on them for the AI to read.
  Future<NotesSize> sizeOfNotes() => studyRepository.sizeOfNotes(notebookId);

  /// Whether the user said to go on without the handwriting, which can't be
  /// read before its language is downloaded.
  bool leavesHandwritingOut = false;

  /// Whether to ask about that first: whether there is any.
  Future<bool> hasUnreadHandwriting() async =>
      !leavesHandwritingOut &&
      await studyRepository.hasUnreadHandwriting(notebookId);

  /// About how much of a plan it takes to make something of notes of [notes]
  /// tokens, in the PDFs plans are counted in; see [aboutTokensFor]. Null when
  /// what the AI costs isn't known.
  double? aboutPdfs(int notes, {int cards = 0, int questions = 0}) {
    final dollars = aboutTokensFor(
      notes: notes,
      cards: cards,
      questions: questions,
    ).costWith(model);
    return dollars == null ? null : dollars / dollarsOfPdf;
  }

  /// Whether to tell what the AI costs, and what's behind it when it doesn't
  /// work: only in the developer's own copy.
  bool get showsCosts => _aiRepository.showsCosts;

  /// The OpenAI model in use, to tell what requests cost.
  String get model => AiRepository.model;

  NotebookSummary? get summary => _summary;

  bool get isMakingSummary => _isMakingSummary;

  /// What the student last asked the AI to focus on, for each kind of
  /// thing it makes, while this screen is open.
  final Map<String, String> lastFocus = {};

  /// The pages the student last had something made of, while this screen is
  /// open; null for all of them.
  PageRange? lastPages;

  /// How many the student last asked for, for each kind of thing it makes
  /// that they can say how many of, while this screen is open.
  final Map<String, int> lastAmount = {};

  /// The flashcards, oldest first.
  List<Flashcard> get flashcards => _flashcards;

  bool get isMakingFlashcards => _isMakingFlashcards;

  /// How many flashcards are due to review now.
  int get dueCount => _flashcards.where((card) => card.isDue(_now())).length;

  /// When the next flashcard that isn't due now will be; null if none.
  @override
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

  /// Which scanned page of the notes is being read, before the AI gets
  /// them; null if none is.
  ScanProgress? get scanProgress => _scanProgress;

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

  Future<void> _load() async {
    final summary = await studyRepository.summary(notebookId);
    final flashcards = await studyRepository.flashcards(notebookId);
    final quiz = await studyRepository.quiz(notebookId);
    final spacedReview = await _settingsRepository.spacedReview();
    if (_isDisposed) return;
    _spacedReview = spacedReview;
    _quiz = quiz;
    _summary = summary;
    _flashcards = flashcards;
    _isLoading = false;
    _notify();
  }

  /// The cards may be reviewed on another screen too, which opens over this
  /// one when a reminder is tapped.
  Future<void> _reloadCards() async {
    final cards = await studyRepository.flashcards(notebookId);
    if (_isDisposed) return;
    _flashcards = cards;
    updateReview(cards);
    _notify();
  }

  /// Has the AI summarize the notes, or only [pages] of them, in place of the
  /// summary before. Throws [NothingToStudyException] or [AiException] if it
  /// can't, or [ReadingStoppedException] if the user left while scanned pages
  /// were being read.
  Future<Made<NotebookSummary>> makeSummary({
    String? focus,
    PageRange? pages,
  }) => _making(
    () => _isMakingSummary,
    (making) => _isMakingSummary = making,
    () async {
      final made = await studyRepository.makeSummary(
        notebookId,
        focus: focus,
        pages: pages,
        onScan: _onScan,
      );
      _summary = made.value;
      return made;
    },
  );

  /// Has the AI make about [count] flashcards of the notes, or only [pages]
  /// of them, unlike the ones there are. Throws like [makeSummary].
  Future<Made<List<Flashcard>>> makeFlashcards({
    String? focus,
    PageRange? pages,
    int count = StudyRepository.flashcardsAtOnce,
  }) => _making(
    () => _isMakingFlashcards,
    (making) => _isMakingFlashcards = making,
    () async {
      final made = await studyRepository.makeFlashcards(
        notebookId,
        focus: focus,
        pages: pages,
        count: count,
        onScan: _onScan,
      );
      _flashcards = [..._flashcards, ...made.value];
      return made;
    },
  );

  Future<void> addFlashcard({
    required String front,
    required String back,
  }) async {
    final card = await studyRepository.addFlashcard(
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
    await studyRepository.editFlashcard(card.id, front: front, back: back);
    await _reloadCards();
  }

  Future<void> deleteFlashcard(Flashcard card) async {
    await studyRepository.deleteFlashcard(card.id);
    await _reloadCards();
  }

  /// Puts [card], which was deleted, back as it was.
  Future<void> putBackFlashcard(Flashcard card) async {
    await studyRepository.putBackFlashcard(card);
    await _reloadCards();
  }

  /// Starts reviewing the cards due now, the longest due first.
  void startReview() {
    final now = _now();
    reviewCards(
      [
        for (final card in _flashcards)
          if (card.isDue(now)) card,
      ]..sort((a, b) => a.due.compareTo(b.due)),
    );
  }

  /// Starts flipping through every card, in order.
  void startPractice() => practiceCards(_flashcards);

  @override
  void onReviewed(Flashcard card) => _flashcards = [
    for (final other in _flashcards) other.id == card.id ? card : other,
  ];

  @override
  void changed() => _notify();

  /// Has the AI write a new quiz of up to [count] questions on the notes, or
  /// only [pages] of them. Throws like [makeSummary].
  Future<Made<Quiz>> makeQuiz({
    String? focus,
    PageRange? pages,
    int count = StudyRepository.quizLength,
  }) => _making(
    () => _isMakingQuiz,
    (making) => _isMakingQuiz = making,
    () async {
      final made = await studyRepository.makeQuiz(
        notebookId,
        focus: focus,
        pages: pages,
        count: count,
        onScan: _onScan,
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
      await studyRepository.setQuizScore(notebookId, _rightAnswers);
    }
    _notify();
  }

  /// Leaves the quiz or its score.
  void closeQuiz() {
    _question = null;
    _chosen = null;
    _notify();
  }

  /// Shows which scanned page is being read. That can take minutes, so
  /// leaving the screen stops it, before anything goes to the AI.
  bool _onScan(ScanProgress? progress) {
    _scanProgress = progress;
    _notify();
    return !_isDisposed;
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
    _planRepository.removeListener(_notify);
    _title.cancel();
    _cards.cancel();
    super.dispose();
  }
}
