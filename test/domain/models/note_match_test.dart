import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/note_match.dart';

void main() {
  NoteMatch matchOf(String words, String text) {
    final found = NoteMatch.matching(words).firstMatch(text)!;
    return NoteMatch(
      notebookId: 'a',
      notebookTitle: 'Biology',
      pageIndex: 0,
      text: text,
      start: found.start,
      end: found.end,
    );
  }

  test('shows some of the words around a match, on one line', () {
    final match = matchOf('CELLS', 'Plant\n  cells   have\nwalls.');
    expect(
      (match.before, match.match, match.after),
      ('Plant ', 'cells', ' have walls.'),
    );

    final long = matchOf('cells', '${'a' * 100} cells ${'b' * 100}');
    expect(long.before, '…${'a' * 39} ');
    expect(long.after, ' ${'b' * 39}…');
  });

  test('never shows half an emoji', () {
    final match = matchOf('x', '${'🙂' * 30} x${'🙂' * 30}');
    for (final part in [match.before, match.after]) {
      expect(utf8.decode(utf8.encode(part)), part);
    }
  });

  test('looks for signs as themselves', () {
    for (final words in [
      'a.b',
      '(',
      '[a-z]+',
      r'\d',
      '100%',
      'a|b',
      '*',
      '^',
    ]) {
      final pattern = NoteMatch.matching(words);
      expect(pattern.hasMatch('see $words here'), isTrue, reason: words);
      expect(pattern.hasMatch('nothing 5'), isFalse, reason: words);
    }
  });

  test('is quick with words made to be slow to look for', () {
    // As in a pattern that tries every way to split them.
    const words = '(a+)+b';
    final text = 'a' * 200000;
    final stopwatch = Stopwatch()..start();
    expect(NoteMatch.matching(words).hasMatch(text), isFalse);
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 1)));
  });
}
