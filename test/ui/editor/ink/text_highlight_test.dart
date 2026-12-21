import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/ui/editor/ink/text_highlight.dart';

/// Letters 8 wide and 12 tall, side by side, starting at [left] on the line
/// whose top is [top].
List<Rect> _word(double left, double top, int letters) => [
  for (var i = 0; i < letters; i++) Rect.fromLTWH(left + i * 8, top, 8, 12),
];

void main() {
  final text = [..._word(100, 100, 10), ..._word(100, 120, 10)];

  test('covers the letters a stroke passes over, on its line', () {
    final lines = highlightedLines(text, const [
      Offset(118, 107),
      Offset(150, 105),
    ], 10);

    expect(lines, [const Rect.fromLTRB(116, 100, 156, 112)]);
  });

  test('a stroke over two lines gives a box for each', () {
    final lines = highlightedLines(text, const [
      Offset(100, 106),
      Offset(180, 106),
      Offset(100, 126),
      Offset(140, 126),
    ], 6);

    expect(lines, hasLength(2));
    expect(lines.first.top, 100);
    expect(lines.last.top, 120);
  });

  test('nothing when the stroke is away from the text', () {
    expect(
      highlightedLines(text, const [Offset(0, 0), Offset(50, 0)], 10),
      isEmpty,
    );
    expect(highlightedLines(const [], const [Offset(0, 0)], 10), isEmpty);
  });
}
