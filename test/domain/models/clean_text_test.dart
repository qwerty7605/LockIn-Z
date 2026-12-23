import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/clean_text.dart';

void main() {
  test('texts become one line without needless spaces', () {
    expect(cleanText('  Class\n Schedule\t2 ', 60), 'Class Schedule 2');
    expect(cleanText(null, 60), '');
    expect(cleanText(12, 60), '');
  });

  test('long ones are cut between characters', () {
    expect(cleanText('Understanding', 5), 'Under');
    expect(cleanText('Math Club', 5), 'Math');
    // Each of them is one character to people, made of many.
    const family = '\u{1F469}\u200D\u{1F469}\u200D\u{1F467}\u200D\u{1F466}';
    const flag =
        '\u{1F3F4}\u{E0067}\u{E0062}\u{E0065}\u{E006E}\u{E0067}\u{E007F}';
    expect(cleanText(family * 60, 60), family * 60);
    expect(cleanText(flag * 61, 60), flag * 60);
  });

  test('a letter with countless accents is cut short', () {
    final clean = cleanText('a${'\u0301' * 100000}b', 60);
    expect(clean.length, lessThan(1000));
    expect(clean, startsWith('a\u0301'));
    // With accents as people use them, it stays.
    expect(cleanText('Pen\u0303a', 5), 'Pen\u0303a');
  });
}
