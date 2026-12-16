import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/notebook_repository.dart';
import '../../../data/repositories/pdf_repository.dart';
import '../../../data/repositories/recording_repository.dart';
import '../../../domain/models/notebook.dart';

/// State and actions for the notebook list. Follows the database, so the list
/// updates by itself after every change.
class NotebookListViewModel extends ChangeNotifier {
  NotebookListViewModel({
    required this._notebookRepository,
    required this._pdfRepository,
    required this._recordingRepository,
  }) {
    _subscription = _notebookRepository.watchNotebooks().listen(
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

  final NotebookRepository _notebookRepository;
  final PdfRepository _pdfRepository;
  final RecordingRepository _recordingRepository;
  late final StreamSubscription<List<Notebook>> _subscription;

  List<Notebook> _notebooks = const [];
  bool _isLoading = true;
  bool _hasError = false;
  bool _isImporting = false;
  bool _isDisposed = false;

  /// Most recently edited first.
  List<Notebook> get notebooks => _notebooks;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;

  /// Whether a PDF is being imported.
  bool get isImporting => _isImporting;

  Future<Notebook> createNotebook(String title) =>
      _notebookRepository.createNotebook(title);

  Future<void> renameNotebook(String id, String title) =>
      _notebookRepository.renameNotebook(id, title);

  /// Makes a notebook from the PDF at [path], named after [fileName], with
  /// one page per PDF page. Returns null if the file isn't a PDF the app
  /// can read: damaged, or locked with a password.
  Future<Notebook?> importPdf(String path, {required String fileName}) async {
    _isImporting = true;
    notifyListeners();
    try {
      return await _pdfRepository.importPdf(path, fileName: fileName);
    } on PdfImportException {
      return null;
    } finally {
      _isImporting = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  /// Deletes the notebook, then the PDFs and recordings no notebook uses
  /// any more.
  Future<void> deleteNotebook(String id) async {
    await _notebookRepository.deleteNotebook(id);
    for (final deleteUnusedFiles in [
      _pdfRepository.deleteUnusedFiles,
      _recordingRepository.deleteUnusedFiles,
    ]) {
      try {
        await deleteUnusedFiles();
      } catch (error, stackTrace) {
        // The notebook is gone; the next delete will try the files again.
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'notebooks',
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _subscription.cancel();
    super.dispose();
  }
}
