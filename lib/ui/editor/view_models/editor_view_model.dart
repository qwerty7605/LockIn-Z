import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/notebook_repository.dart';
import '../../../domain/models/notebook.dart';

/// State for the editor: the open notebook. Drawing state comes in step 2.
class EditorViewModel extends ChangeNotifier {
  EditorViewModel(NotebookRepository repository, String notebookId) {
    _subscription = repository
        .watchNotebook(notebookId)
        .listen(
          (notebook) {
            _notebook = notebook;
            _isLoading = false;
            notifyListeners();
          },
          onError: (Object error, StackTrace stackTrace) {
            FlutterError.reportError(
              FlutterErrorDetails(
                exception: error,
                stack: stackTrace,
                library: 'editor',
              ),
            );
            _isLoading = false;
            _hasError = true;
            notifyListeners();
          },
        );
  }

  late final StreamSubscription<Notebook?> _subscription;

  Notebook? _notebook;
  bool _isLoading = true;
  bool _hasError = false;

  /// Null while loading, or when the notebook doesn't exist.
  Notebook? get notebook => _notebook;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
