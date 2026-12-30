import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/text_look.dart';

void main() {
  const bold = LetterLook(marks: 1);
  LetterLook makeBold(LetterLook look) =>
      look.marked(LetterMark.bold, on: true);
  LineLook lines(LineLook look, LineMarker marker) =>
      look.copyWith(marker: marker);

  group('letters', () {
    test('are changed one word at a time', () {
      final look = TextLook.plain.withLetters(4, 8, makeBold);

      expect(look.runs, [(start: 4, end: 8, look: bold)]);
      expect(look.letter(3), LetterLook.plain);
      expect(look.letter(4), bold);
      expect(look.letter(8), LetterLook.plain);
    });

    test('that look alike and touch are one run', () {
      final look = TextLook.plain
          .withLetters(0, 3, makeBold)
          .withLetters(3, 6, makeBold);

      expect(look.runs, [(start: 0, end: 6, look: bold)]);
    });

    test('are plain again without their look', () {
      final look = TextLook.plain
          .withLetters(0, 6, makeBold)
          .withLetters(2, 4, (_) => LetterLook.plain);

      expect(look.runs, [
        (start: 0, end: 2, look: bold),
        (start: 4, end: 6, look: bold),
      ]);
      expect(look.withLetters(0, 6, (_) => LetterLook.plain).isPlain, isTrue);
    });

    test('are never both raised and lowered', () {
      final look = LetterLook.plain
          .marked(LetterMark.raised, on: true)
          .marked(LetterMark.lowered, on: true);

      expect(look.has(LetterMark.raised), isFalse);
      expect(look.has(LetterMark.lowered), isTrue);
    });
  });

  group('typing', () {
    // "a bold word", with "bold" bold.
    const said = 'a bold word';
    final look = TextLook.plain.withLetters(2, 6, makeBold);

    test('before a bold word moves it', () {
      expect(look.afterReplacing(said, 0, 0, 'I am ').runs, [
        (start: 7, end: 11, look: bold),
      ]);
    });

    test('at its end goes on in bold', () {
      expect(look.afterReplacing(said, 6, 6, 'er').runs, [
        (start: 2, end: 8, look: bold),
      ]);
    });

    test('in another look keeps that look', () {
      expect(
        look.afterReplacing(said, 6, 6, 'er', typed: LetterLook.plain).runs,
        [(start: 2, end: 6, look: bold)],
      );
    });

    test('away what was bold leaves nothing bold', () {
      expect(look.afterReplacing(said, 1, 7, '').isPlain, isTrue);
    });

    test('Enter goes on with a list, unticked, and not with a heading', () {
      final list = TextLook.plain.withLines(
        'Read',
        0,
        0,
        (line) => line.copyWith(
          marker: LineMarker.checkbox,
          isDone: true,
          size: LineSize.heading,
        ),
      );

      final after = list.afterReplacing('Read', 4, 4, '\n');

      expect(after.line(0).isDone, isTrue);
      expect(after.line(1).marker, LineMarker.checkbox);
      expect(after.line(1).isDone, isFalse);
      expect(after.line(1).size, LineSize.normal);
    });

    test('away a line takes its look with it', () {
      var list = TextLook.plain;
      const text = 'one\ntwo\nthree';
      list = list.withLines(text, 4, 4, (l) => lines(l, LineMarker.bullet));
      list = list.withLines(text, 8, 8, (l) => lines(l, LineMarker.number));

      final after = list.afterReplacing(text, 3, 7, '');

      expect(after.line(0).marker, LineMarker.none);
      expect(after.line(1).marker, LineMarker.number);
    });
  });

  group('lists', () {
    TextLook list(List<(LineMarker, int)> wanted) => TextLook(
      lines: [
        for (final (marker, level) in wanted)
          LineLook(marker: marker, level: level),
      ],
    );

    test('count, and start again in each smaller list', () {
      const number = LineMarker.number;
      final look = list([
        (number, 0),
        (number, 1),
        (number, 1),
        (number, 0),
        (number, 1),
        (number, 2),
      ]);

      expect(look.markersOf('a\nb\nc\nd\ne\nf'), [
        '1.',
        'a.',
        'b.',
        '2.',
        'a.',
        'i.',
      ]);
    });

    test('start again after other text', () {
      const letter = LineMarker.letter;
      final look = list([(letter, 0), (LineMarker.none, 0), (letter, 0)]);

      expect(look.markersOf('a\nb\nc'), ['a.', '', 'a.']);
    });

    test('go past z', () {
      final look = TextLook(
        lines: List.filled(28, const LineLook(marker: LineMarker.letter)),
      );

      expect(look.markersOf(List.filled(28, 'x').join('\n')).skip(25), [
        'z.',
        'aa.',
        'ab.',
      ]);
    });

    test('keep their signs in other apps', () {
      final look = TextLook(
        lines: const [
          LineLook(marker: LineMarker.bullet),
          LineLook(marker: LineMarker.checkbox, level: 1, isDone: true),
        ],
      );

      expect(look.written('Cells\nRead'), '• Cells\n   ☑ Read');
    });
  });

  group('what is saved', () {
    test('comes back the same', () {
      final look = TextLook(
        runs: const [
          (
            start: 1,
            end: 4,
            look: LetterLook(
              marks: 5,
              color: 0xFF112233,
              highlight: 0xFFFFFF00,
            ),
          ),
        ],
        lines: const [
          LineLook(size: LineSize.title),
          LineLook(marker: LineMarker.checkbox, level: 2, isDone: true),
        ],
        side: TextSide.center,
        spacing: 1.5,
        fill: 0xFFFFF9C4,
        border: 0xFF000000,
      );

      final read = TextLook.parse('$look')!;

      expect('$read', '$look');
      expect(read.runs, look.runs);
      expect(read.lines, look.lines);
    });

    test('is nothing if it is plain or not a look', () {
      for (final text in [
        null,
        '',
        '{}',
        '[]',
        'bold',
        '{"runs":7,"lines":"x"}',
        '{"runs":[[0,5,0,null,null]]}',
        '"${'x' * 500000}"',
      ]) {
        expect(TextLook.parse(text), isNull);
      }
    });

    test('only has what makes sense, whatever a file says', () {
      final look = TextLook.parse(
        '{"runs":[[5,2,1,null,null],[-3,4,1,null,null],[0,3,999,-1,1e99],'
        '[2,9,1,null,null],[4,9,1,null,null]],'
        '"lines":[[99,-7,3,1e9],[1,99,1,0],null],'
        '"side":-4,"spacing":1e308,"fill":-1,"border":"red"}',
      )!;

      expect(look.runs.map((run) => (run.start, run.end)), [(0, 3), (4, 9)]);
      expect(look.lines, [
        LineLook.plain,
        const LineLook(
          marker: LineMarker.bullet,
          level: LineLook.deepest,
          isDone: true,
        ),
        LineLook.plain,
      ]);
      expect(look.side, TextSide.start);
      expect(look.spacing, TextLook.mostSpacing);
      expect(look.hasBox, isFalse);
    });

    test('is never more than can be drawn soon', () {
      final runs = [
        for (var i = 0; i < 20000; i++) '[${i * 2},${i * 2 + 1},1,null,null]',
      ].join(',');
      final lines = List.filled(20000, '[1,0,0,0]').join(',');

      final look = TextLook.parse('{"runs":[$runs],"lines":[$lines]}');

      expect(look?.runs.length ?? 0, lessThanOrEqualTo(4000));
      expect(look?.lines.length ?? 0, lessThanOrEqualTo(1000));
    });
  });
}
