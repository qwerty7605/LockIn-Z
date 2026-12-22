import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/image_repository.dart';
import '../../../data/repositories/pdf_repository.dart';
import '../../../data/repositories/recording_repository.dart';
import '../../../data/repositories/storage_repository.dart';
import '../../../data/repositories/version_repository.dart';
import '../../../domain/models/storage_use.dart';

/// State and actions for the Storage screen.
class StorageViewModel extends ChangeNotifier {
  StorageViewModel({
    required this._storageRepository,
    required this._versionRepository,
    required this._pdfRepository,
    required this._recordingRepository,
    required this._imageRepository,
  }) {
    unawaited(refresh());
  }

  final StorageRepository _storageRepository;
  final VersionRepository _versionRepository;
  final PdfRepository _pdfRepository;
  final RecordingRepository _recordingRepository;
  final ImageRepository _imageRepository;

  StorageUse? _use;
  bool _isBusy = true;
  bool _hasError = false;
  bool _disposed = false;

  /// What takes room, or null until it's known.
  StorageUse? get use => _use;

  /// Whether it's being measured, or something is being deleted.
  bool get isBusy => _isBusy;

  /// Whether the last time it was measured failed.
  bool get hasError => _hasError;

  /// Measures again.
  Future<void> refresh() => _busy(() async {});

  /// Deletes the old versions of notebook [notebookId], or of every
  /// notebook, and the files only they had. Returns how much room that made,
  /// in bytes, or null if it failed.
  Future<int?> deleteVersions([String? notebookId]) => _busy(() async {
    final notebooks = [
      for (final notebook in _use?.notebooks ?? const <NotebookStorage>[])
        notebook.id,
    ];
    await _versionRepository.deleteAll(notebookId);
    for (final deleteFiles in [
      for (final id in notebooks)
        if (notebookId == null || id == notebookId)
          () => _imageRepository.deleteUnused(id),
      _imageRepository.deleteUnusedFiles,
      _pdfRepository.deleteUnusedFiles,
      _recordingRepository.deleteUnusedFiles,
    ]) {
      try {
        await deleteFiles();
      } catch (error, stackTrace) {
        // The next cleanup will try the files again.
        _report(error, stackTrace);
      }
    }
  });

  /// Deletes the files made to share or save. Returns how much room that
  /// made, in bytes, or null if it failed.
  Future<int?> deleteShared() => _busy(_storageRepository.deleteShared);

  /// Does [work], then measures, and returns how much room it made, or null
  /// if it failed.
  Future<int?> _busy(Future<void> Function() work) async {
    final before = _use?.total;
    _isBusy = true;
    _hasError = false;
    _notify();
    try {
      await work();
      final use = await _storageRepository.measure();
      _use = use;
      if (before == null || use.total > before) return 0;
      return before - use.total;
    } catch (error, stackTrace) {
      _hasError = true;
      _report(error, stackTrace);
      return null;
    } finally {
      _isBusy = false;
      _notify();
    }
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  static void _report(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'storage',
      ),
    );
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
