import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../../../data/repositories/search_repository.dart';
import '../../../domain/models/note_match.dart';

/// Finds words on one notebook's pages: its typed text, handwriting, PDF
/// text and the words in its pictures, page by page.
class FindViewModel extends ChangeNotifier {
  FindViewModel({required this._searchRepository, required this.notebookId});

  final SearchRepository _searchRepository;
  final String notebookId;

  /// How long finding waits after the last letter typed.
  static const delay = Duration(milliseconds: 300);

  String _query = '';
  List<NoteMatch> _matches = const [];
  int _index = 0;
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

  /// Whether the pages' words are being read.
  bool get isReading => _reading;

  /// Whether some handwriting couldn't be read, as its language isn't on
  /// the phone.
  bool get handwritingUnread => _handwritingUnread;

  /// The index of each page to show, as matches are found or stepped to.
  Stream<int> get pagesToShow => _shown.stream;

  void setQuery(String value) {
    _query = value;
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
      _handwritingUnread = await _searchRepository.readChangedPages(
        notebookId: notebookId,
      );
      final matches = await _searchRepository.findInNotebook(notebookId, query);
      if (_isDisposed || query != _query) return;
      _matches = matches;
      _index = 0;
      if (matches.isNotEmpty) _shown.add(matches.first.pageIndex);
    } finally {
      if (!_isDisposed) {
        _reading = false;
        notifyListeners();
      }
    }
  }

  /// Shows the next match, or the first after the last.
  void next() => _step(1);

  /// Shows the match before, or the last before the first.
  void previous() => _step(-1);

  void _step(int by) {
    if (_matches.isEmpty) return;
    _index = (_index + by) % _matches.length;
    _shown.add(_matches[_index].pageIndex);
    notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _timer?.cancel();
    unawaited(_shown.close());
    super.dispose();
  }
}
