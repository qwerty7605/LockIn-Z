import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/notebook_file_repository.dart';
import '../../../data/repositories/notebook_repository.dart';
import '../../../data/repositories/pdf_repository.dart';
import '../../../data/repositories/recording_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../domain/models/notebook.dart';
import '../../../domain/models/notebook_file.dart';

/// State and actions for the notebook list. Follows the database, so the list
/// updates by itself after every change.
class NotebookListViewModel extends ChangeNotifier {
  NotebookListViewModel({
    required this._notebookRepository,
    required this._pdfRepository,
    required this._recordingRepository,
    required this._notebookFileRepository,
    required this._settingsRepository,
  }) {
    _subscription = _notebookRepository.watchNotebooks().listen(
      (notebooks) {
        _notebooks = notebooks;
        _isLoading = false;
        _hasError = false;
        notifyListeners();
      },
      onError: (Object error, StackTrace stackTrace) {
        _report(error, stackTrace);
        _isLoading = false;
        _hasError = true;
        notifyListeners();
      },
    );
    _openedSubscription = _notebookFileRepository.filesOpened.listen((_) {
      _fileWaiting = true;
      notifyListeners();
    });
  }

  final NotebookRepository _notebookRepository;
  final PdfRepository _pdfRepository;
  final RecordingRepository _recordingRepository;
  final NotebookFileRepository _notebookFileRepository;
  final SettingsRepository _settingsRepository;
  late final StreamSubscription<List<Notebook>> _subscription;
  late final StreamSubscription<void> _openedSubscription;

  List<Notebook> _notebooks = const [];
  bool _isLoading = true;
  bool _hasError = false;
  bool _isImporting = false;
  bool _isExporting = false;

  // The app may have been opened with a file.
  bool _fileWaiting = true;
  bool _isDisposed = false;

  /// Most recently edited first.
  List<Notebook> get notebooks => _notebooks;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;

  /// Whether a PDF or notebook file is being imported.
  bool get isImporting => _isImporting;

  /// Whether a notebook file is being made.
  bool get isExporting => _isExporting;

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

  /// Writes notebook [id] to a notebook file to share, and returns the
  /// file's path. Recordings cut off by a crash are finished first, so
  /// they go with it. Returns null while another file is being made.
  Future<String?> exportNotebook(String id) async {
    if (_isExporting) return null;
    _isExporting = true;
    notifyListeners();
    try {
      try {
        await _recordingRepository.finishCutOff(id);
      } catch (error, stackTrace) {
        // The finished recordings still go with it.
        _report(error, stackTrace);
      }
      return await _notebookFileRepository.exportNotebook(id);
    } finally {
      _isExporting = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  /// Writes every notebook and the user's settings to a backup file to
  /// share, and returns its path. Recordings cut off by a crash are
  /// finished first, so they go with it. Returns null while another file
  /// is being made.
  Future<String?> backUpEverything() async {
    if (_isExporting) return null;
    _isExporting = true;
    notifyListeners();
    try {
      try {
        await _recordingRepository.finishCutOff();
      } catch (error, stackTrace) {
        // The finished recordings still go with it.
        _report(error, stackTrace);
      }
      return await _notebookFileRepository.exportEverything(
        settings: await _settingsRepository.userSettings(),
      );
    } finally {
      _isExporting = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  /// Whether another app opened a file with this one, to import. Take it
  /// with [takeOpenedFile].
  bool get hasOpenedFile => _fileWaiting;

  /// Copies the file another app opened with this one into the app, and
  /// returns it; null if there's none.
  Future<OpenedFile?> takeOpenedFile() {
    _fileWaiting = false;
    return _notebookFileRepository.takeOpenedFile();
  }

  /// Reads which notebooks the notebook file at [path] holds, and which of
  /// them are here already. Throws [NotebookFileException] if it can't be
  /// imported.
  Future<NotebookFileSummary> readNotebookFile(String path) =>
      _notebookFileRepository.readSummary(path);

  /// Imports the notebooks in the notebook file at [path], and returns
  /// them. Those here already are replaced, or kept along with the copies,
  /// as [existing] says. A backup's settings are restored too. Throws
  /// [NotebookFileException] if the file can't be imported.
  Future<List<Notebook>> importNotebookFile(
    String path, {
    required ExistingNotebooks existing,
  }) async {
    _isImporting = true;
    notifyListeners();
    try {
      // Read first, so damaged settings stop the import before it starts.
      final settings = await _notebookFileRepository.readSettings(path);
      final notebooks = await _notebookFileRepository.importFile(
        path,
        existing: existing,
      );
      if (settings != null) {
        await _settingsRepository.restoreUserSettings(settings);
      }
      // Replaced notebooks leave their PDFs and recordings behind.
      await _deleteUnusedFiles();
      return notebooks;
    } finally {
      _isImporting = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  /// Deletes the notebook, then the PDFs and recordings no notebook uses
  /// any more.
  Future<void> deleteNotebook(String id) async {
    await _notebookRepository.deleteNotebook(id);
    await _deleteUnusedFiles();
  }

  Future<void> _deleteUnusedFiles() async {
    for (final deleteUnusedFiles in [
      _pdfRepository.deleteUnusedFiles,
      _recordingRepository.deleteUnusedFiles,
    ]) {
      try {
        await deleteUnusedFiles();
      } catch (error, stackTrace) {
        // The next cleanup will try the files again.
        _report(error, stackTrace);
      }
    }
  }

  static void _report(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'notebooks',
      ),
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    _subscription.cancel();
    _openedSubscription.cancel();
    super.dispose();
  }
}
