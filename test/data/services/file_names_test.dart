import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/file_names.dart';

void main() {
  test('makes titles safe as folder names', () {
    expect(folderNameFor('Biology 101'), 'Biology 101');
    expect(folderNameFor('Week 1/2: cells?'), 'Week 1-2- cells-');
    expect(folderNameFor('../../etc'), '-..-etc');
    expect(folderNameFor('To do...'), 'To do');
    expect(folderNameFor(' . '), 'Untitled notebook');
  });

  test('keeps names within what storage allows, without cutting a letter', () {
    // Three bytes a character.
    final japanese = folderNameFor('\u751f' * 150);
    expect(japanese, '\u751f' * 66);

    // A family emoji is several code units joined into one character.
    const family = '\u{1F468}\u200D\u{1F469}\u200D\u{1F467}';
    final emoji = folderNameFor(family * 30);
    expect(utf8.encode(emoji).length, lessThanOrEqualTo(200));
    expect(emoji, family * (emoji.length ~/ family.length));
  });

  test('gives files their extension once', () {
    expect(fileNameFor('Week 1', 'pdf'), 'Week 1.pdf');
    expect(fileNameFor('Week 1.PDF', 'pdf'), 'Week 1.pdf');
    expect(fileNameFor('Week 1.5', 'pdf'), 'Week 1.5.pdf');
    expect(fileNameFor('.pdf', 'pdf'), 'Untitled notebook.pdf');
  });

  test('names recordings by when they started', () {
    expect(
      recordingFileName(DateTime(2026, 1, 2, 3, 4, 5)),
      '2026-01-02 03-04-05.m4a',
    );
  });

  test("safeFileId names a file in its folder, and nothing else", () {
    for (final id in ['0b1e6d1c-6f0a-4b57-9d1c-2f1d3b0a9e77', 'left-over']) {
      expect(safeFileId(id), id);
    }
    for (final id in [
      '',
      '.',
      '..',
      '../lockin_z',
      'a/b',
      r'a\b',
      '/data/a',
      'a.b',
      'a\n',
      'a\u0000',
      'a b',
      '%2e%2e',
      'a' * 101,
    ]) {
      expect(() => safeFileId(id), throwsArgumentError, reason: id);
    }
  });
}
