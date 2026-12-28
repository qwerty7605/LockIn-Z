import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/text_look.dart';
import 'package:lockin_z/domain/models/text_replacing.dart';

void main() {
  String replaced(
    String content,
    String find,
    String to, {
    bool matchCase = false,
    bool wholeWords = false,
  }) => replaceWords(
    content,
    null,
    find: find,
    to: to,
    matchCase: matchCase,
    wholeWords: wholeWords,
  ).content;

  test('replaces every place, whatever its capitals', () {
    expect(replaced('Cat, cat, CAT', 'cat', 'dog'), 'dog, dog, dog');
    expect(replaced('Cat, cat', 'cat', 'dog', matchCase: true), 'Cat, dog');
  });

  test('leaves parts of words alone if asked to', () {
    expect(
      replaced('cat category niño niñocat', 'cat', 'dog', wholeWords: true),
      'dog category niño niñocat',
    );
  });

  test('takes signs as they are', () {
    expect(replaced(r'a.b (a+b)', '.', r'$1'), r'a$1b (a+b)');
    expect(replaced('(a+b)', '(a+b)', r'\n'), r'\n');
  });

  test('does nothing for nothing', () {
    expect(replaceWords('a b', null, find: ' ', to: 'x').count, 0);
  });

  test('keeps how the words look', () {
    // "cat" in "a cat sat" is bold.
    final look = TextLook.plain.withLetters(
      2,
      5,
      (look) => look.marked(LetterMark.bold, on: true),
    );

    final after = replaceWords(
      'a cat sat, cat',
      look,
      find: 'cat',
      to: 'horse',
    );

    expect(after.content, 'a horse sat, horse');
    expect(after.count, 2);
    expect(after.look!.runs.map((run) => (run.start, run.end)), [(2, 7)]);
  });
}
