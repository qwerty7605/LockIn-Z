import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/search_repository.dart';
import '../../../domain/models/note_match.dart';
import '../../core/scan_reading.dart';

/// Finds words on one notebook's pages: its typed text, handwriting, PDF
/// text, and the words in its pictures and on its scanned pages, page by page.
class FindViewModel extends ChangeNotifier {
  FindViewModel({required this._searchRepository, required this.notebookId});

  final SearchRepository _searchRepository;
  final String notebookId;
  late final _scans = ScanReading(
    _searchRepository,
    notebookId: notebookId,
    onRead: _addFound,
  )..addListener(notifyListeners);

  /// How long finding waits after the last letter typed.
  static const delay = Duration(milliseconds: 300);

  String _query = '';
  List<NoteMatch> _matches = const [];
  int _index = 0;

  /// Whether the page of [current] was brought on the screen.
  bool _isShown = false;

  /// Whether the user touched the pages since typing.
  bool _pagesTouched = false;
  bool _reading = false;
  bool _handwritingUnread = false;
  Timer? _timer;
  bool _isDisposed = false;
  final _shown = StreamController<int>.broadcast();

  String get query => _query;

  /// The pages that have what's looked for, in order.
  List<NoteMatch> get matches => _matches;

  /// The match being shown; null if there are none.
  NoteMatch? get current => _matches.isEmpty ? null : _matches[_index];

  /// Which match is shown, from 0.
  int get index => _index;

  /// Whether the pages' words are being read, so there may be more matches.
  bool get isReading => _reading || _scans.progress != null;

  /// How far reading the scanned pages has come, while it's reading.
  ({int done, int total})? get readingScans => _scans.progress;

  /// Reads scanned pages only while the user looks at the find bar: each
  /// takes a second or two, and work for the phone.
  void setShows(bool value) {
    if (_isDisposed) return;
    value ? unawaited(_scans.start()) : _scans.stop();
  }

  /// Whether some handwriting couldn't be read, as its language isn't on
  /// the phone.
  bool get handwritingUnread => _handwritingUnread;

  /// The index of each page to show, as matches are found or stepped to.
  Stream<int> get pagesToShow => _shown.stream;

  /// The user scrolls or writes: a page found from now on doesn't take them
  /// away from there.
  void pagesTouched() => _pagesTouched = true;

  void setQuery(String value) {
    _query = value;
    _pagesTouched = false;
    _timer?.cancel();
    if (value.trim().isEmpty) {
      _matches = const [];
      _index = 0;
      notifyListeners();
      return;
    }
    _timer = Timer(delay, () => unawaited(_find()));
  }

  Future<void> _find() async {
    final query = _query;
    _reading = true;
    notifyListeners();
    try {
      try {
        _handwritingUnread = await _searchRepository.readChangedPages(
          notebookId: notebookId,
        );
      } catch (error, stackTrace) {
        // What was read before can still be found.
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'search',
          ),
        );
      }
      final matches = await _searchRepository.findInNotebook(notebookId, query);
      if (_isDisposed || query != _query) return;
      _matches = matches;
      _index = 0;
      _showCurrent();
    } finally {
      if (!_isDisposed) {
        _reading = false;
        notifyListeners();
      }
    }
  }

  /// Adds the pages found since, and stays at the one being shown. If it's
  /// the first, shows it, unless the user is busy on the pages.
  Future<void> _addFound() async {
    final query = _query;
    // Otherwise it's looked for soon anyway.
    if (query.trim().isEmpty || _reading || (_timer?.isActive ?? false)) return;
    final matches = await _searchRepository.findInNotebook(notebookId, query);
    if (_isDisposed || query != _query || matches.length <= _matches.length) {
      return;
    }
    final showing = _isShown ? current?.pageIndex : null;
    _matches = matches;
    _index = math.max(
      0,
      matches.indexWhere((match) => match.pageIndex == showing),
    );
    if (showing == null && !_pagesTouched) _showCurrent();
    notifyListeners();
  }

  void _showCurrent() {
    _isShown = current != null;
    if (current case final match?) _shown.add(match.pageIndex);
  }

  /// Whether there's a match to step to.
  bool get canStep => _matches.length > 1 || _matches.isNotEmpty && !_isShown;

  /// Shows the next match, or the first after the last.
  void next() => _step(1);

  /// Shows the match before, or the last before the first.
  void previous() => _step(-1);

  void _step(int by) {
    if (_matches.isEmpty) return;
    if (_isShown) _index = (_index + by) % _matches.length;
    _showCurrent();
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _timer?.cancel();
    _scans.dispose();
    unawaited(_shown.close());
    super.dispose();
  }
}
