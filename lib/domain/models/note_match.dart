import 'dart:math' as math;

import 'outside_text.dart';

/// A place on a page whose words have what was searched for.
class NoteMatch {
  NoteMatch({
    required this.notebookId,
    required this.notebookTitle,
    required this.pageIndex,
    this.nth = 0,
    required this._text,
    required this._start,
    required this._end,
  });

  final String notebookId;
  final String notebookTitle;

  /// Where the page is in its notebook, from 0.
  final int pageIndex;

  /// Which of the matches on its page it is, from 0.
  final int nth;

  /// What it was found in, and where in there. Only what's shown is cut out
  /// of it, as a letter can be on a page hundreds of times.
  final String _text;
  final int _start;
  final int _end;

  /// How many letters show on each side of the match.
  static const _around = 40;

  /// The words before the match, split off so it can be highlighted.
  late final String before = () {
    final from = math.max(0, _start - _around);
    return '${from > 0 ? '…' : ''}${_flat(_text.substring(from, _start))}';
  }();

  /// What was searched for, as it's written there.
  late final String match = _flat(_text.substring(_start, _end));

  /// The words after the match.
  late final String after = () {
    final to = math.min(_text.length, _end + _around);
    return '${_flat(_text.substring(_end, to))}'
        '${to < _text.length ? '…' : ''}';
  }();

  /// [part] on one line. An emoji at either end may be cut in two there.
  static String _flat(String part) =>
      wellFormed(part.replaceAll(RegExp(r'\s+'), ' '));

  /// Finds [words] in a text, whatever the case.
  ///
  /// Not by lower-casing the text, which makes some letters two and moves
  /// the rest along.
  static RegExp matching(String words) =>
      RegExp(RegExp.escape(words), caseSensitive: false, unicode: true);
}
