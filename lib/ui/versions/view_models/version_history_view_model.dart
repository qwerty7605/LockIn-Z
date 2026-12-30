import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/settings_repository.dart';
import '../../../data/repositories/version_repository.dart';
import '../../../domain/models/notebook.dart';
import '../../../domain/models/notebook_version.dart';

/// State and actions for a notebook's version history.
class VersionHistoryViewModel extends ChangeNotifier {
  VersionHistoryViewModel({
    required this._versionRepository,
    required this._settingsRepository,
    required this.notebookId,
  }) {
    _subscription = _versionRepository
        .watchVersions(notebookId)
        .listen(
          (versions) {
            _versions = versions;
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

  final String notebookId;
  final VersionRepository _versionRepository;
  final SettingsRepository _settingsRepository;
  late final StreamSubscription<List<NotebookVersion>> _subscription;

  List<NotebookVersion> _versions = const [];
  bool _isLoading = true;
  bool _hasError = false;
  bool _isBusy = false;
  bool _isRestoring = false;

  /// Newest first.
  List<NotebookVersion> get versions => _versions;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;

  /// Whether a version is being saved or brought back.
  bool get isBusy => _isBusy;

  /// Whether a version is being brought back or made into a copy. The
  /// notebook opens again once it is: ink drawn there before that would be
  /// on pages that are about to go.
  bool get isRestoring => _isRestoring;

  /// Saves the notebook as it is now. Returns false if it hasn't changed
  /// since the last version.
  Future<bool> saveNow() =>
      _busy(() => _versionRepository.saveIfChanged(notebookId, always: true));

  /// Puts the notebook back as [version] has it, after saving it as it is
  /// now.
  Future<void> restore(NotebookVersion version) =>
      _busy(() => _versionRepository.restore(version.id), restoring: true);

  /// Makes a new notebook from [version], called [title], in the same
  /// folder as this one, and returns it.
  Future<Notebook> restoreAsCopy(NotebookVersion version, String title) =>
      _busy(restoring: true, () async {
        final copy = await _versionRepository.restoreAsCopy(
          version.id,
          title: title,
        );
        final library = await _settingsRepository.library();
        final folder = library.folderOf(notebookId);
        if (folder != null) {
          await _settingsRepository.setLibrary(
            library.withNotebookIn(copy.id, folder),
          );
        }
        return copy;
      });

  Future<void> delete(NotebookVersion version) =>
      _versionRepository.delete(version.id);

  Future<T> _busy<T>(
    Future<T> Function() task, {
    bool restoring = false,
  }) async {
    _isBusy = true;
    _isRestoring = restoring;
    notifyListeners();
    try {
      return await task();
    } finally {
      _isBusy = false;
      _isRestoring = false;
      if (!_disposed) notifyListeners();
    }
  }

  bool _disposed = false;

  static void _report(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'versions',
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _subscription.cancel();
    super.dispose();
  }
}
