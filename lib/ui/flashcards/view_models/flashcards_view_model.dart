import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/study_repository.dart';
import '../../../domain/models/flashcard.dart';
import '../../../domain/models/flashcard_reminder.dart';
import '../../study/view_models/card_review.dart';

/// A notebook's flashcards: how many it has, how many are due, and when the
/// next one is; null if none is still to come.
typedef NotebookCards = ({
  String id,
  String title,
  int count,
  int due,
  DateTime? nextDue,
});

/// The flashcards of all notebooks: how many are due, and reviewing those in
/// one go.
class FlashcardsViewModel extends ChangeNotifier with CardReview {
  FlashcardsViewModel({
    required this.studyRepository,
    required this._settingsRepository,
    DateTime Function()? clock,
  }) : _clock = clock ?? DateTime.now {
    _changes = studyRepository.cardChanges.listen((_) => refresh());
    // Says it at once too.
    _spaced = _settingsRepository.watchSpacedReview().listen((spaced) {
      _spacedReview = spaced;
      unawaited(refresh());
    });
  }

  @override
  final StudyRepository studyRepository;
  final SettingsRepository _settingsRepository;
  final DateTime Function() _clock;
  late final StreamSubscription<void> _changes;
  late final StreamSubscription<bool> _spaced;
  Timer? _nextDueTimer;
  bool _isDisposed = false;

  bool _isLoading = true;
  bool _spacedReview = true;
  List<NotebookCards> _notebooks = const [];

  bool get isLoading => _isLoading;

  /// The notebooks with flashcards: those with the most due first, then the
  /// others by title.
  List<NotebookCards> get notebooks => _notebooks;

  /// Whether cards come back on a schedule. Without it, none is ever due.
  bool get spacedReview => _spacedReview;

  int get count => _notebooks.fold(0, (sum, each) => sum + each.count);

  /// How many cards are due now.
  int get dueCount => _notebooks.fold(0, (sum, each) => sum + each.due);

  @override
  DateTime? get nextDue {
    DateTime? next;
    for (final NotebookCards(:nextDue) in _notebooks) {
      if (nextDue != null && (next == null || nextDue.isBefore(next))) {
        next = nextDue;
      }
    }
    return next;
  }

  /// Counts the cards again, as time goes by too.
  Future<void> refresh() async {
    final cards = await studyRepository.cardsDue();
    if (reviewCard != null) {
      updateReview(
        await studyRepository.dueFlashcards(within: CardReview.sameReview),
      );
    }
    if (_isDisposed) return;
    _notebooks = _byNotebook(cards);
    _isLoading = false;
    // The count goes up by itself when the next card is due.
    _nextDueTimer?.cancel();
    if (nextDue?.difference(_clock()) case final wait?
        when wait < const Duration(days: 1)) {
      _nextDueTimer = Timer(wait + const Duration(seconds: 1), refresh);
    }
    notifyListeners();
  }

  List<NotebookCards> _byNotebook(List<CardDue> cards) {
    final now = _clock();
    final byId = <String, List<CardDue>>{};
    for (final card in cards) {
      (byId[card.notebookId] ??= []).add(card);
    }
    return [
      for (final MapEntry(key: id, value: cards) in byId.entries)
        (
          id: id,
          title: cards.first.notebook,
          count: cards.length,
          due: cards.where((card) => !card.due.isAfter(now)).length,
          // They come the longest due first.
          nextDue: cards
              .where((card) => card.due.isAfter(now))
              .firstOrNull
              ?.due,
        ),
    ]..sort((a, b) {
      final byDue = b.due.compareTo(a.due);
      return byDue != 0
          ? byDue
          : a.title.toLowerCase().compareTo(b.title.toLowerCase());
    });
  }

  /// Turns Smart review on, so cards come back on a schedule.
  Future<void> turnOnSpacedReview() =>
      _settingsRepository.setSpacedReview(true);

  /// Starts reviewing the due cards of all notebooks, the longest due first.
  Future<void> startReview() async {
    final due = await studyRepository.dueFlashcards();
    if (!_isDisposed) reviewCards(due);
  }

  @override
  String? notebookOf(Flashcard card) => _notebooks
      .where((notebook) => notebook.id == card.notebookId)
      .firstOrNull
      ?.title;

  // The repository says that cards changed.
  @override
  void onReviewed(Flashcard card) {}

  @override
  void changed() => notifyListeners();

  @override
  void notifyListeners() {
    if (!_isDisposed) super.notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _nextDueTimer?.cancel();
    unawaited(_changes.cancel());
    unawaited(_spaced.cancel());
    super.dispose();
  }
}
