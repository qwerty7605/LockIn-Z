import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/outside_text.dart';

void main() {
  const family = '👩\u200D👩\u200D👧';

  test('tidies text from a web page', () {
    expect(
      tidyText('  The Krebs\u00A0  cycle \r\n\n\n\n makes\tATP.\u200B '),
      'The Krebs cycle\n\nmakes ATP.',
    );
    expect(tidyText(family), family);
  });

  test('leaves copied text laid out as it was', () {
    expect(
      copiedText(
        '\n\nReviewer:  \r\n  1. Mitosis\r\n\tprophase\n\n\n2. ATP\n ',
      ),
      'Reviewer:\n  1. Mitosis\n    prophase\n\n\n2. ATP',
    );
    expect(copiedText('  1. Mitosis\n  2. ATP'), '  1. Mitosis\n  2. ATP');
    expect(copiedText(' \n  Mitosis '), 'Mitosis');
    expect(copiedText(' \n\t\r\n'), isEmpty);
  });

  test('takes out what cannot be drawn', () {
    // Half an emoji: drawing it throws.
    expect(copiedText('a\uD83Db\uDE00'), 'a\uFFFDb\uFFFD');
    expect(copiedText('a\u0000b\u0007c\u001Bd\u009Fe\uFEFF'), 'abcde');
    expect(
      copiedText('one\u2028two\u2029three\u0085four'),
      'one\ntwo\nthree\nfour',
    );
    expect(copiedText('$family 😀 é ñ 日本 مرحبا'), '$family 😀 é ñ 日本 مرحبا');
  });

  test('marks half an emoji, and leaves whole ones', () {
    expect(wellFormed('a\uD83Db\uDE00'), 'a\uFFFDb\uFFFD');
    const good = 'Krebs $family 😀 é 日本';
    expect(wellFormed(good), good);
    const plain = 'Krebs cycle';
    expect(wellFormed(plain), same(plain));

    // Backups hold a lot of text. With a pattern this took ten times as long.
    final long = 'AbCd' * 10000000;
    final time = Stopwatch()..start();
    expect(wellFormed(long), same(long));
    expect(time.elapsed, lessThan(const Duration(seconds: 1)));
  });

  test('takes the first part of a text without cutting an emoji', () {
    expect(firstPart('Biology', 100), 'Biology');
    expect(firstPart('Biology', 3), 'Bio');
    expect(firstPart('ab😀cd', 3), 'ab');
    expect(firstPart('ab😀cd', 4), 'ab😀');
    expect(firstPart('😀', 1), isEmpty);
    expect(firstPart('😀', 0), isEmpty);
  });

  test('lets an endless word go on the next line', () {
    const long = 'A long sentence, of words as they are.';
    expect(breakable(long * 1000), long * 1000);

    final word = 'a' * 200000;
    final broken = breakable(word);
    expect(broken.replaceAll('\u200B', ''), word);
    expect(broken.split('\u200B').every((part) => part.length <= 5000), true);

    // Between emoji, not inside one.
    final faces = breakable('😀' * 6000);
    expect(wellFormed(faces), faces);
  });

  test('cuts long text at a space', () {
    expect(shortened('one two', 10), (text: 'one two', cut: false));
    expect(shortened('one two three', 9), (text: 'one two…', cut: true));
    expect(shortened('abcdefghij', 4), (text: 'abcd…', cut: true));
    // Not in the middle of an emoji.
    expect(shortened('abc😀def', 4), (text: 'abc…', cut: true));
    expect(shortened('abc😀def', 5), (text: 'abc😀…', cut: true));
  });
}
