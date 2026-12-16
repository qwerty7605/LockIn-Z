import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/notebook_repository.dart';
import '../../../domain/models/notebook.dart';

/// State and actions for the notebook list. Follows the database, so the list
/// updates by itself after every change.
class NotebookListViewModel extends ChangeNotifier {
  NotebookListViewModel(this._repository) {
    _subscription = _repository.watchNotebooks().listen(
      (notebooks) {
        _notebooks = notebooks;
        _isLoading = false;
        _hasError = false;
        notifyListeners();
      },
      onError: (Object error, StackTrace stackTrace) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'notebooks',
          ),
        );
        _isLoading = false;
        _hasError = true;
        notifyListeners();
      },
    );
  }

  final NotebookRepository _repository;
  late final StreamSubscription<List<Notebook>> _subscription;

  List<Notebook> _notebooks = const [];
  bool _isLoading = true;
  bool _hasError = false;

  /// Most recently edited first.
  List<Notebook> get notebooks => _notebooks;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;

  Future<Notebook> createNotebook(String title) =>
      _repository.createNotebook(title);

  Future<void> renameNotebook(String id, String title) =>
      _repository.renameNotebook(id, title);

  Future<void> deleteNotebook(String id) => _repository.deleteNotebook(id);

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
