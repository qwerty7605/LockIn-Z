import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/page_text.dart';
import 'package:lockin_z/domain/models/text_look.dart';
import 'package:lockin_z/ui/editor/ink/text_layout.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  /// Every letter of the test font is as wide as it's high: ten to a line.
  PageText text(String content) => PageText(
    id: 'text',
    pageId: 'page',
    content: content,
    fontSize: 10,
    color: 0xFF000000,
    x: 0,
    y: 0,
    width: 100,
    height: 1,
    addedAt: DateTime.utc(2026, 12, 23),
  );

  /// How high [count] lines are.
  double lines(int count) => count * 10 * textLineHeight;

  test('takes all of a text that fits', () {
    final (text: taken, :rest) = firstLines(text('one two\nthree'), lines(2));

    expect(taken.content, 'one two\nthree');
    expect(taken.height, closeTo(lines(2), 0.01));
    expect(rest, isEmpty);
  });

  test('cuts where a line ends', () {
    // "aaaa bbbb " and "cccc dddd" fill a line each.
    final wrapped = text('aaaa bbbb cccc dddd eeee');
    expect(firstLines(wrapped, lines(1)).rest, 'cccc dddd eeee');
    final (text: taken, :rest) = firstLines(wrapped, lines(2) + 5);
    expect(taken.content, 'aaaa bbbb cccc dddd');
    expect(taken.height, closeTo(lines(2), 0.01));
    expect(rest, 'eeee');

    // Lines of its own end there too, and the blank ones after go.
    final listed = firstLines(text('one\ntwo\n\n\n  three\nfour'), lines(2));
    expect(listed.text.content, 'one\ntwo');
    expect(listed.rest, '  three\nfour');
  });

  test('cuts text written from right to left', () {
    final (text: taken, :rest) = firstLines(
      text('אאאא בבבב גגגג דדדד'),
      lines(1),
    );
    expect(taken.content, 'אאאא בבבב');
    expect(rest, 'גגגג דדדד');
  });

  test('takes at least a line, so long text always ends', () {
    var rest = 'aaaa bbbb cccc ${'d' * 25}\n\n\n e ';
    final taken = <String>[];
    while (rest.isNotEmpty) {
      final (text: first, rest: left) = firstLines(text(rest), 1);
      taken.add(first.content);
      rest = left;
    }
    // Nothing is lost, and a word too long for a line is spread over more.
    expect(taken.join().replaceAll(' ', ''), 'aaaabbbbcccc${'d' * 25}e');
    expect(taken, hasLength(5));
  });

  group('styled', () {
    const list = LineLook(marker: LineMarker.bullet);
    LetterLook marked(LetterMark mark) =>
        LetterLook.plain.marked(mark, on: true);
    TextRun run(int start, int end, LetterLook look) =>
        (start: start, end: end, look: look);
    PageText styled(String content, TextLook look) =>
        text(content).copyWith(look: () => look);
    LaidOutText lay(PageText text) {
      final laidOut = LaidOutText(text);
      addTearDown(laidOut.dispose);
      return laidOut;
    }

    test('letters take as much room as plain ones', () {
      final look = TextLook(runs: [run(0, 3, marked(LetterMark.underline))]);

      expect(
        fitted(styled('one two\nthree', look)).height,
        fitted(text('one two\nthree')).height,
      );
    });

    test('titles are larger', () {
      const look = TextLook(lines: [LineLook(size: LineSize.title)]);

      expect(
        fitted(styled('one\ntwo', look)).height,
        closeTo(lines(1) * (1 + LineSize.title.scale), 1),
      );
    });

    test('lines further apart are higher', () {
      expect(
        fitted(styled('one\ntwo', const TextLook(spacing: 2))).height,
        closeTo(lines(4), 0.01),
      );
    });

    test('lines of lists stand right of their signs, and wrap there', () {
      final laidOut = lay(styled('aaaa bbbb', const TextLook(lines: [list])));

      // 84 is left of the 100, so "bbbb" is on a line of its own.
      expect(laidOut.pieces.map((piece) => (piece.text, piece.x)), [
        ('aaaa', 16),
        ('bbbb', 16),
      ]);
      expect(laidOut.height, closeTo(lines(2), 0.01));
      expect(laidOut.signs.single.box.right, lessThan(16));
      expect(laidOut.signs.single.box.left, greaterThan(0));
    });

    test('numbers are letters of a PDF too', () {
      const number = LineLook(marker: LineMarker.number);

      expect(
        lay(styled('one\ntwo', const TextLook(lines: [number, number]))).pieces
            .map((piece) => piece.text),
        ['one', '1.', 'two', '2.'],
      );
    });

    test('raised letters are smaller and higher', () {
      final [x, two] = lay(
        styled('x2', TextLook(runs: [run(1, 2, marked(LetterMark.raised))])),
      ).pieces;

      expect(two.fontSize, lessThan(x.fontSize));
      expect(two.baseline, lessThan(x.baseline));
      expect(two.x, closeTo(10, 0.01));
    });

    test('a style that goes on over lines is on each of them', () {
      final look = TextLook(
        runs: [
          run(0, 9, marked(LetterMark.underline).withHighlight(0xFFFFFF00)),
        ],
      );

      final laidOut = lay(styled('aaaaaa bbbbbb', look));

      expect(laidOut.strokes, hasLength(2));
      expect(laidOut.highlights, hasLength(2));
      // Only the first two letters of "bbbbbb".
      expect(laidOut.highlights.last.box.width, closeTo(20, 0.01));
    });

    test('the middle is in the middle', () {
      final piece = lay(styled('aaaa', const TextLook(side: TextSide.center)))
          .pieces
          .single;

      expect(piece.x, closeTo(30, 0.01));
    });

    test('its longest line counts what is before it', () {
      expect(
        unwrappedWidth(styled('aaaa', const TextLook(lines: [list]))),
        closeTo(56, 0.01),
      );
    });

    test('is cut where a line ends, also within a list', () {
      final (text: taken, :rest) = firstLines(
        styled('one\ntwo\nthree', const TextLook(lines: [list, list, list])),
        lines(2),
      );

      expect(taken.content, 'one\ntwo');
      expect(rest, 'three');
    });

    test('looks past its end, or within a character, do no harm', () {
      final look = TextLook(
        runs: [
          run(1, 2, marked(LetterMark.raised)),
          run(3, 900, marked(LetterMark.bold)),
        ],
        lines: List.filled(50, list),
      );

      final laidOut = lay(styled('\u{1F600}\u{1F600}\n', look));

      expect(laidOut.pieces, isNotEmpty);
      expect(laidOut.signs, hasLength(2));
    });
  });
}
