import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/ai_repository.dart';
import '../../../data/repositories/notebook_repository.dart';
import '../../../data/repositories/study_repository.dart';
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

  bool get isLoading => _isLoading;

  String get notebookTitle => _notebookTitle;

  /// Whether an OpenAI key has been pasted, so the AI can be asked.
  bool get hasKey => _hasKey;

  /// The OpenAI model in use, to tell what requests cost.
  String get model => _model;

  NotebookSummary? get summary => _summary;

  bool get isMakingSummary => _isMakingSummary;

  Future<void> _load() async {
    final summary = await _studyRepository.summary(notebookId);
    if (_isDisposed) return;
    _summary = summary;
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
