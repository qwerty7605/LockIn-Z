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

  test('capital letters keep their bars', () {
    List<Stroke> h(double x, double y) => [
      box(x, y, 0, 30),
      box(x + 16, y, 0, 30),
      box(x, y + 15, 16, 0),
    ];
    List<Stroke> e(double x, double y) => [
      box(x, y, 0, 30),
      for (final down in [0, 15, 30]) box(x, y + down, 16, 1),
    ];
    List<Stroke> a(double x, double y) => [
      box(x, y, 10, 30),
      box(x + 10, y, 10, 30),
      box(x + 4, y + 18, 12, -1),
    ];
    List<Stroke> t(double x, double y) => [
      box(x, y, 20, 0),
      box(x + 10, y, 0, 30),
    ];
    final first = [...h(0, 100), ...e(28, 100), ...a(56, 100), ...t(84, 100)];
    final second = [...t(0, 150), ...e(28, 150), ...a(56, 150)];
    final third = [...t(0, 200), ...e(28, 200), ...e(56, 200)];

    // Most of these strokes have no height.
    expect(idsOf(handwritingLines([...first, ...second, ...third])), [
      ids(first),
      ids(second),
      ids(third),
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

  group('the words read on a line are placed', () {
    /// The boxes of the words of [text], left and right, read on [strokes].
    List<(double, double)> placesOf(String text, List<Stroke> strokes) {
      final placed = placedOnLine(text, handwritingLines(strokes).single);
      expect(placed.isPlaced, isTrue);
      return [for (final box in placed.boxes) (box.left, box.right)];
    }

    test('between its widest gaps', () {
      final line = [...word(0, 100), ...word(60, 100), ...word(125, 100)];
      expect(placesOf('lags flags bags', line), [
        (0, 44),
        (60, 104),
        (125, 169),
      ]);
      // Letters stand apart too, but less than words do.
      expect(placesOf('lagsflags bags', line), [(0, 104), (125, 169)]);
      expect(placesOf('all', line), [(0, 169)]);
    });

    test('whatever order it was written in', () {
      final line = [...word(60, 100), ...word(0, 100)];
      expect(placesOf('lags flags', line), [(0, 44), (60, 104)]);
    });

    test('from the right in Arabic', () {
      final line = [...word(0, 100), ...word(60, 100)];
      expect(placesOf('خلية نبات', line), [(60, 104), (0, 44)]);
    });

    test('by their letters when it has too few gaps', () {
      // Two words in one go.
      final line = [box(0, 80, 85, 20)];
      final [first, second] = placesOf('Plant cells', line);
      expect(first.$1, closeTo(0, 0.01));
      expect(first.$2, closeTo(40, 0.01));
      expect(second.$1, closeTo(45, 0.01));
      expect(second.$2, closeTo(85, 0.01));
    });
  });
}
