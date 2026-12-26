import 'package:flutter/foundation.dart';

import '../../../data/repositories/study_repository.dart';
import '../../../domain/models/flashcard.dart';

/// Going through flashcards one at a time: in a review, where how well each
/// was remembered says when it comes back, or in practice, which only flips
/// through them.
mixin CardReview on ChangeNotifier {
  List<Flashcard> _queue = const [];
  int _reviewed = 0;
  bool _answerShown = false;
  bool _isPracticing = false;
  int _practiceAt = 0;
  bool _isRating = false;

  /// Cards forgotten in a review come back at its end: they're due again
  /// within a minute. Others wait for the time their button showed.
  static const sameReview = Duration(minutes: 2);

  /// Where reviews are kept.
  @protected
  StudyRepository get studyRepository;

  /// Takes in [card] as it is after its review.
  @protected
  void onReviewed(Flashcard card);

  /// Shows what changed, unless the screen is gone.
  @protected
  void changed();

  /// When the next card that isn't due now will be; null if none.
  DateTime? get nextDue;

  /// The title of [card]'s notebook, where cards of several are reviewed;
  /// null where it's clear.
  String? notebookOf(Flashcard card) => null;

  /// Whether the cards are being flipped through, unrated, rather than
  /// reviewed.
  bool get isPracticing => _isPracticing;

  /// The card being reviewed; null when the review is done.
  Flashcard? get reviewCard => _isPracticing
      ? (_practiceAt < _queue.length ? _queue[_practiceAt] : null)
      : (_queue.isEmpty ? null : _queue.first);

  /// How many cards are left in the review, counting the one showing.
  int get reviewLeft =>
      _isPracticing ? _queue.length - _practiceAt : _queue.length;

  /// Where the practice is, from 1, and how many cards it has.
  ({int at, int of}) get practicePlace =>
      (at: _practiceAt + 1, of: _queue.length);

  /// How many cards have been answered in the review.
  int get reviewed => _reviewed;

  /// Whether the review card's answer shows.
  bool get answerShown => _answerShown;

  /// How long the review card would wait after each rating.
  Map<ReviewRating, Duration> get nextReviews {
    final card = reviewCard;
    return card == null ? const {} : studyRepository.nextReviews(card);
  }

  /// Starts reviewing [cards], in that order.
  @protected
  void reviewCards(List<Flashcard> cards) => _start(cards, practice: false);

  /// Starts flipping through [cards], in that order, without rating them or
  /// changing when they're due.
  @protected
  void practiceCards(List<Flashcard> cards) => _start(cards, practice: true);

  void _start(List<Flashcard> cards, {required bool practice}) {
    _queue = List.of(cards);
    _isPracticing = practice;
    _practiceAt = 0;
    _reviewed = 0;
    _answerShown = false;
    changed();
  }

  /// Practices the same cards once more.
  void practiceAgain() => _start(_queue, practice: true);

  /// Takes in [cards] as they are now: some may have been edited, deleted or
  /// reviewed on another screen meanwhile.
  @protected
  void updateReview(List<Flashcard> cards) {
    final showing = reviewCard;
    final byId = {for (final card in cards) card.id: card};
    _queue = [
      for (final Flashcard(:id) in _queue)
        if (byId[id] case final card? when _isPracticing || _isInReview(card))
          card,
    ];
    // Another card doesn't start with its answer.
    if (reviewCard?.id != showing?.id) _answerShown = false;
  }

  static bool _isInReview(Flashcard card) =>
      card.due.isBefore(DateTime.now().toUtc().add(sameReview));

  void showAnswer() {
    _answerShown = true;
    changed();
  }

  /// Turns the card over: shows the answer, or hides it again.
  void flipCard() {
    if (reviewCard == null) return;
    _answerShown = !_answerShown;
    changed();
  }

  /// In practice, goes on to the next card; after the last, it's done.
  void nextCard() {
    if (!_isPracticing || reviewCard == null) return;
    _practiceAt++;
    _reviewed = _practiceAt;
    _answerShown = false;
    changed();
  }

  /// In practice, goes back to the card before.
  void previousCard() {
    if (!_isPracticing || _practiceAt == 0) return;
    _practiceAt--;
    _answerShown = false;
    changed();
  }

  /// Records how well the review card's answer was remembered, and moves
  /// on. A card that's due again soon comes back at the end.
  Future<void> rate(ReviewRating rating) async {
    final card = reviewCard;
    // Tapping twice rates the card once, and not the next one unseen.
    if (card == null || _isRating) return;
    _isRating = true;
    final Flashcard reviewed;
    try {
      reviewed = await studyRepository.review(card, rating);
    } finally {
      _isRating = false;
    }
    onReviewed(reviewed);
    _queue = [
      for (final other in _queue)
        if (other.id != card.id) other,
      if (_isInReview(reviewed)) reviewed,
    ];
    _reviewed++;
    _answerShown = false;
    changed();
  }
}
