import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../data/repositories/search_repository.dart';

/// Reads scanned pages while a search is on the screen, so that what's on
/// them is found too. Stops when it isn't, and goes on from there the next
/// time.
class ScanReading extends ChangeNotifier {
  ScanReading(this._searchRepository, {this.notebookId, required this._onRead});

  final SearchRepository _searchRepository;

  /// The notebook being searched; null for all of them.
  final String? notebookId;

  /// Looks for more matches, after each page.
  final Future<void> Function() _onRead;

  bool _isWanted = false;
  bool _isRunning = false;
  bool _isDisposed = false;
  ({int done, int total})? _progress;

  /// How many scanned pages are read out of how many there are to read, none
  /// while it looks for them; null while it isn't reading.
  ({int done, int total})? get progress => _progress;

  /// Starts reading, or goes on with it.
  Future<void> start() async {
    _isWanted = true;
    if (_isRunning || _isDisposed) return;
    _isRunning = true;
    try {
      var isDone = false;
      // It may be told to stop, and to go on before it has stopped.
      while (_isWanted && !_isDisposed && !isDone) {
        isDone = await _searchRepository.readScannedPages(
          notebookId: notebookId,
          onProgress: _onProgress,
        );
      }
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'search',
        ),
      );
    } finally {
      _isRunning = false;
      _show(null);
    }
  }

  /// Stops after the page being read.
  void stop() {
    _isWanted = false;
    _show(null);
  }

  bool _onProgress(int done, int total) {
    if (_isDisposed) return false;
    if (done > 0) unawaited(_onRead());
    if (_isWanted) _show((done: done, total: total));
    return _isWanted;
  }

  void _show(({int done, int total})? progress) {
    if (_isDisposed || progress == _progress) return;
    _progress = progress;
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
