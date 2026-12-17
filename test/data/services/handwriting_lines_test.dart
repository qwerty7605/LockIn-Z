import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/handwriting_lines.dart';
import 'package:lockin_z/domain/models/stroke.dart';

void main() {
  var written = 0;

  /// A stroke from the top left to the bottom right of a box.
  Stroke box(double x, double y, double width, double height) {
    written++;
    return Stroke(
      id: '$written'.padLeft(3, '0'),
      pageId: 'page',
      tool: StrokeTool.pen,
      color: 0xFF000000,
      width: 2,
      points: [
        StrokePoint(x: x, y: y),
        StrokePoint(x: x + width, y: y + height),
      ],
      startedAt: DateTime.utc(2026).add(Duration(seconds: written)),
    );
  }

  /// "lags" in print letters from [x], on a baseline at [y].
  List<Stroke> word(double x, double y) => [
    box(x, y - 20, 2, 20),
    box(x + 8, y - 10, 9, 10),
    box(x + 22, y - 10, 9, 20),
    box(x + 36, y - 10, 8, 10),
  ];

  List<List<String>> idsOf(List<HandwritingLine> lines) => [
    for (final line in lines) [for (final stroke in line.strokes) stroke.id],
  ];
  List<String> ids(List<Stroke> strokes) => [
    for (final stroke in strokes) stroke.id,
  ];

  test('tall letters and tails stay on their line', () {
    final first = [...word(0, 100), ...word(60, 100), ...word(120, 100)];
    final second = [...word(0, 135), ...word(60, 135)];
    final third = word(30, 170);

    expect(idsOf(handwritingLines([...third, ...first, ...second])), [
      ids(first),
      ids(second),
      ids(third),
    ]);
  });

  test('lines may slope', () {
    List<Stroke> sloping(double y) => [
      for (var i = 0; i < 6; i++) ...word(i * 60, y + i * 8),
    ];
    final first = sloping(100);
    final second = sloping(138);

    expect(idsOf(handwritingLines([...first, ...second])), [
      ids(first),
      ids(second),
    ]);
  });

  test('dots and commas go with the letters nearest to them', () {
    final first = word(0, 100);
    final second = word(0, 135);
    // Over the second line's "a", and after the first line's end.
    final dot = box(12, 118, 1, 1);
    final comma = box(48, 99, 2, 5);

    final lines = handwritingLines([...first, ...second, dot, comma]);

    expect(idsOf(lines), [
      ids([...first, comma]),
      ids([...second, dot]),
    ]);
  });

  test('joined-up words of a line stay together', () {
    final first = [box(0, 80, 90, 30), box(110, 85, 70, 18)];
    final second = [box(0, 125, 60, 20), box(75, 120, 80, 32)];

    final lines = handwritingLines([...first, ...second]);

    expect(idsOf(lines), [ids(first), ids(second)]);
    expect((lines.first.left, lines.first.right), (0, 180));
    expect((lines.first.top, lines.first.height), (80, 30));
  });

  test('a lone dot is a line, and nothing is none', () {
    expect(handwritingLines([box(5, 5, 0, 0)]), hasLength(1));
    expect(handwritingLines(const []), isEmpty);
  });
}
