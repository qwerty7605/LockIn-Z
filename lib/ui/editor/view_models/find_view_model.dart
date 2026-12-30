import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/page_repository.dart';
import '../../../data/repositories/search_repository.dart';
import '../../../domain/models/note_match.dart';
import '../../core/scan_reading.dart';
import 'page_ink.dart';
import 'word_places.dart';

/// A match to bring on the screen: the index of its page, and what part of
/// that it's on, in shares of its width and height, if that's known.
typedef MatchToShow = ({int page, Rect? part});

/// Where the matches on a page are, and which of those is the one shown.
typedef FoundOnPage = ({List<WordPlace> places, WordPlace? shown});

/// Finds words on one notebook's pages: its typed text, handwriting, PDF
/// text, and the words in its pictures and on its scanned pages. Goes from one
/// place that has them to the next, and tells where on the pages they are.
class FindViewModel extends ChangeNotifier {
  /// Looks for [query] at once, if there is one, and shows the first match
  /// from the page at [from] on.
  FindViewModel({
    required this._searchRepository,
    required this.notebookId,
    required this._pages,
    required Future<PageContent> Function(PageInk page) contentOf,
    Stream<void> changes = const Stream.empty(),
    this._query = '',
    this._from = 0,
  }) : _places = WordPlaces(_searchRepository, contentOf: contentOf) {
    _changes = changes.listen((_) {
      _changeTimer?.cancel();
      _changeTimer = Timer(changeDelay, () => unawaited(_onChanged()));
    });
    PaintingBinding.instance.systemFonts.addListener(_onFontLoaded);
    if (_query.trim().isNotEmpty) unawaited(_find());
  }

  final SearchRepository _searchRepository;
  final String notebookId;

  /// The notebook's pages as they are now.
  final List<PageInk> Function() _pages;

  final WordPlaces _places;
  late final _scans = ScanReading(
    _searchRepository,
    notebookId: notebookId,
    onRead: _onScanRead,
  )..addListener(notifyListeners);
  late final StreamSubscription<void> _changes;

  /// How long finding waits after the last letter typed.
  static const delay = Duration(milliseconds: 300);

  /// How long it waits after the last change on the pages.
  static const changeDelay = Duration(milliseconds: 800);

  /// How long showing a match waits to know where on its page it is. Going
  /// to the top of the page and only then to the words would jump twice.
  static const placeDelay = Duration(milliseconds: 400);

  String _query;
  int _from;
  List<NoteMatch> _matches = const [];
  int _index = 0;

  /// Whether [current] was brought on the screen.
  bool _isShown = false;

  /// Whether the user touched the pages since a match was last shown.
  bool _pagesTouched = false;
  bool _reading = false;
  bool _handwritingUnread = false;
  Timer? _timer;
  Timer? _changeTimer;
  bool _isDisposed = false;
  final _toShow = StreamController<MatchToShow>.broadcast();

  /// What's marked on the pages on the screen.
  final _marks = <ValueNotifier<FoundOnPage>, PageInk>{};

  String get query => _query;

  /// Every place that has what's looked for, page by page.
  List<NoteMatch> get matches => _matches;

  /// The match being shown; null if there are none.
  NoteMatch? get current => _matches.isEmpty ? null : _matches[_index];

  /// Which match is shown, from 0.
  int get index => _index;

  /// Whether it hasn't looked everywhere yet, so there may be more matches:
  /// it's about to look, or the pages' words are being read.
  bool get isLooking =>
      _reading || (_timer?.isActive ?? false) || _scans.progress != null;

  /// How far reading the scanned pages has come, while it's reading.
  ({int done, int total})? get readingScans => _scans.progress;

  /// Whether the find bar is on the screen, with nothing over it.
  bool _shows = false;

  /// Reads scanned pages only while the user looks at the find bar: each
  /// takes a second or two, and work for the phone. All other words come
  /// first, so those are found at once.
  void setShows(bool value) {
    if (_isDisposed) return;
    _shows = value;
    value ? unawaited(_readScans()) : _scans.stop();
  }

  Future<void> _readScans() async {
    await _readChangedPages();
    if (_shows && !_isDisposed) await _scans.start();
  }

  /// Whether some handwriting couldn't be read, as its language isn't on
  /// the phone.
  bool get handwritingUnread => _handwritingUnread;

  /// Looks again, as when the handwriting can be read now.
  Future<void> findAgain() => _find();

  /// Each match to show, as they're found or gone to. One comes a second time
  /// if where on its page it is only turned out later.
  Stream<MatchToShow> get toShow => _toShow.stream;

  /// The user scrolls or writes: a match found from now on doesn't take them
  /// away from there.
  void pagesTouched() => _pagesTouched = true;

  void setQuery(String value) {
    _query = value;
    _pagesTouched = false;
    _timer?.cancel();
    if (value.trim().isEmpty) {
      _matches = const [];
      _index = 0;
      _markAll();
      notifyListeners();
      return;
    }
    _timer = Timer(delay, () => unawaited(_find()));
    notifyListeners();
  }

  Future<void> _find() async {
    final query = _query;
    _reading = true;
    notifyListeners();
    try {
      await _readChangedPages();
      final matches = await _searchRepository.findInNotebook(notebookId, query);
      if (_isDisposed || query != _query) return;
      _matches = matches;
      _index = math.max(
        0,
        matches.indexWhere((match) => match.pageIndex >= _from),
      );
      _from = 0;
      _places.forget();
      _showCurrent();
    } finally {
      if (!_isDisposed) {
        _reading = false;
        notifyListeners();
      }
    }
  }

  Future<void> _readChangedPages() async {
    try {
      final unread = await _searchRepository.readChangedPages(
        notebookId: notebookId,
      );
      _readingFailed = false;
      if (_isDisposed || unread == _handwritingUnread) return;
      _handwritingUnread = unread;
      notifyListeners();
    } catch (error, stackTrace) {
      // What was read before can still be found. It's tried again for every
      // word looked for, but told once.
      if (!_readingFailed) _report(error, stackTrace);
      _readingFailed = true;
    }
  }

  bool _readingFailed = false;

  /// A scanned page was read, which may have what's looked for.
  Future<void> _onScanRead() => _findAgain((matches) {
    return matches.length > _matches.length;
  });

  /// Something was written, moved or erased. Reads that too, so what's marked
  /// is still where the words are.
  Future<void> _onChanged() async {
    if (_isDisposed || _query.trim().isEmpty) return;
    await _readChangedPages();
    if (!_isDisposed) await _findAgain((_) => true);
  }

  /// Finds the same words again, as there may be others now, and stays at the
  /// match being shown. If there was none, shows the first, unless the user
  /// is busy on the pages. Leaves everything as it is if [isNew] says so.
  Future<void> _findAgain(bool Function(List<NoteMatch> matches) isNew) async {
    final query = _query;
    // Otherwise it's looked for soon anyway.
    if (query.trim().isEmpty || _reading || (_timer?.isActive ?? false)) return;
    final matches = await _searchRepository.findInNotebook(notebookId, query);
    if (_isDisposed || query != _query || !isNew(matches)) return;
    final shown = _isShown ? current : null;
    _matches = matches;
    _index = shown == null ? 0 : _nearestTo(shown);
    _places.forget();
    if (shown == null && !_pagesTouched) {
      _showCurrent();
    } else {
      _isShown = shown != null && matches.isNotEmpty;
      _markAll();
    }
    notifyListeners();
  }

  /// Which match is where [match] was, or else the first after it.
  int _nearestTo(NoteMatch match) {
    final index = _matches.indexWhere(
      (other) =>
          other.pageIndex > match.pageIndex ||
          other.pageIndex == match.pageIndex && other.nth >= match.nth,
    );
    return index >= 0 ? index : math.max(0, _matches.length - 1);
  }

  void _showCurrent() {
    final match = current;
    _isShown = match != null;
    _pagesTouched = false;
    _markAll();
    if (match != null) unawaited(_show(match));
  }

  Future<void> _show(NoteMatch match) async {
    final part = _partOf(match);
    final known = await part.timeout(placeDelay, onTimeout: () => null);
    if (_isDisposed || !identical(match, current)) return;
    _toShow.add((page: match.pageIndex, part: known));
    if (known != null) return;
    final late = await part;
    if (_isDisposed || !identical(match, current)) return;
    if (late == null || _pagesTouched) return;
    _toShow.add((page: match.pageIndex, part: late));
  }

  /// The part of its page [match] is on, in shares of its width and height.
  Future<Rect?> _partOf(NoteMatch match) async {
    final page = _pages().elementAtOrNull(match.pageIndex);
    if (page == null) return null;
    final bounds = _placeOf(match, await _placesOn(page))?.bounds;
    if (bounds == null) return null;
    return Rect.fromLTRB(
      bounds.left / page.width,
      bounds.top / page.height,
      bounds.right / page.width,
      bounds.bottom / page.height,
    );
  }

  /// Which of [places], all those on its page, is where [match] is. There may
  /// be fewer if the page has just changed.
  static WordPlace? _placeOf(NoteMatch match, List<WordPlace?> places) =>
      places.isEmpty ? null : places[math.min(match.nth, places.length - 1)];

  Future<List<WordPlace?>> _placesOn(PageInk page) async {
    try {
      return await _places.find(page, _query);
    } catch (error, stackTrace) {
      // They're only not marked. Whoever asks for the same page gets the same
      // error.
      if (!identical(error, _placeError)) _report(error, stackTrace);
      _placeError = error;
      return const [];
    }
  }

  Object? _placeError;

  static const FoundOnPage _nothing = (places: [], shown: null);

  /// Where the matches on [page] are, as they change while it's on the
  /// screen, until [stopMarking] gets this back.
  ValueListenable<FoundOnPage> startMarking(PageInk page) {
    final marks = ValueNotifier(_nothing);
    _marks[marks] = page;
    unawaited(_mark(page, marks));
    return marks;
  }

  void stopMarking(ValueListenable<FoundOnPage> marks) {
    if (_marks.remove(marks) != null) {
      (marks as ValueNotifier<FoundOnPage>).dispose();
    }
  }

  void _markAll() {
    for (final MapEntry(key: marks, value: page) in _marks.entries) {
      unawaited(_mark(page, marks));
    }
  }

  Future<void> _mark(PageInk page, ValueNotifier<FoundOnPage> marks) async {
    final matches = _matches;
    final index = _pages().indexOf(page);
    final places = matches.any((match) => match.pageIndex == index)
        ? await _placesOn(page)
        : const <WordPlace?>[];
    // Other words may be looked for by now, or the page be out of sight.
    if (!_marks.containsKey(marks) || !identical(matches, _matches)) return;
    final shown = current;
    marks.value = (
      places: [for (final place in places) ?place],
      shown: shown?.pageIndex == index ? _placeOf(shown!, places) : null,
    );
  }

  /// Typed text may be wider or narrower in the font that just loaded.
  void _onFontLoaded() {
    _places.forget();
    _markAll();
  }

  /// Whether there's a match to go to.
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

  static void _report(Object error, StackTrace stackTrace) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'search',
        ),
      );

  @override
  void dispose() {
    _isDisposed = true;
    _timer?.cancel();
    _changeTimer?.cancel();
    unawaited(_changes.cancel());
    PaintingBinding.instance.systemFonts.removeListener(_onFontLoaded);
    _scans.dispose();
    for (final marks in _marks.keys) {
      marks.dispose();
    }
    _marks.clear();
    unawaited(_toShow.close());
    super.dispose();
  }
}
