import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/page_text.dart';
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
}
