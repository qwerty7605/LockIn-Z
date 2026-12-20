import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/image_repository.dart';
import '../../../data/repositories/notebook_repository.dart';
import '../../../data/repositories/pdf_repository.dart';
import '../../../data/repositories/recording_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../domain/models/binned_notebook.dart';

/// State and actions for Recently deleted.
class BinViewModel extends ChangeNotifier {
  BinViewModel({
    required this._notebookRepository,
    required this._settingsRepository,
    required this._pdfRepository,
    required this._recordingRepository,
    required this._imageRepository,
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc()) {
    _subscription = _notebookRepository.watchBin().listen(
      (notebooks) {
        _notebooks = notebooks;
        _isLoading = false;
        notifyListeners();
      },
      onError: (Object error, StackTrace stackTrace) {
        _report(error, stackTrace);
        _isLoading = false;
        _hasError = true;
        notifyListeners();
      },
    );
  }

  final NotebookRepository _notebookRepository;
  final SettingsRepository _settingsRepository;
  final PdfRepository _pdfRepository;
  final RecordingRepository _recordingRepository;
  final ImageRepository _imageRepository;
  final DateTime Function() _clock;
  late final StreamSubscription<List<BinnedNotebook>> _subscription;

  List<BinnedNotebook> _notebooks = const [];
  bool _isLoading = true;
  bool _hasError = false;

  /// Most recently deleted first.
  List<BinnedNotebook> get notebooks => _notebooks;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;

  /// Whole days until [notebook] is deleted for good, at least 1.
  int daysLeft(BinnedNotebook notebook) {
    final left = notebook.deletesAt.difference(_clock());
    return (left.inHours / 24).ceil().clamp(1, BinnedNotebook.keptFor.inDays);
  }

  /// Puts the notebook back in the list, in its folder if that's still
  /// there.
  Future<void> restore(String id) => _notebookRepository.restoreFromBin(id);

  /// Deletes the notebook for good.
  Future<void> deleteForever(String id) async {
    await _notebookRepository.deleteNotebook(id);
    await _forget([id]);
  }

  /// Deletes every notebook here for good.
  Future<void> emptyBin() async {
    await _forget(await _notebookRepository.emptyBin(all: true));
  }

  /// Takes deleted notebooks out of folders and pins, and deletes files
  /// nothing uses any more.
  Future<void> _forget(List<String> ids) async {
    if (ids.isEmpty) return;
    var library = await _settingsRepository.library();
    for (final id in ids) {
      library = library.withNotebookIn(id, null).withPinned(id, false);
    }
    await _settingsRepository.setLibrary(library);
    for (final deleteUnusedFiles in [
      _pdfRepository.deleteUnusedFiles,
      _recordingRepository.deleteUnusedFiles,
      _imageRepository.deleteUnusedFiles,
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
      FlutterErrorDetails(exception: error, stack: stackTrace, library: 'bin'),
    );
  }

  @override
  void dispose() {
    _subscription.cancel();
    super.dispose();
  }
}
