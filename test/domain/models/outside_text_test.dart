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

  test('cuts long text at a space', () {
    expect(shortened('one two', 10), (text: 'one two', cut: false));
    expect(shortened('one two three', 9), (text: 'one two…', cut: true));
    expect(shortened('abcdefghij', 4), (text: 'abcd…', cut: true));
    // Not in the middle of an emoji.
    expect(shortened('abc😀def', 4), (text: 'abc…', cut: true));
    expect(shortened('abc😀def', 5), (text: 'abc😀…', cut: true));
  });
}
