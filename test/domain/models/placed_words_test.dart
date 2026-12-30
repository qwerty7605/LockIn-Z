import 'dart:ui' show Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/placed_words.dart';

void main() {
  /// "Plant cells" with a gap between its words, 10 for a letter such as "n"
  /// and 5 for an "l" or a "t".
  final words = PlacedWords('Plant cells', const [
    Rect.fromLTRB(100, 20, 140, 40),
    Rect.fromLTRB(160, 22, 200, 42),
  ]);

  Rect? placeOf(PlacedWords words, String part, {bool wholeWords = false}) {
    final start = words.text.indexOf(part);
    return words.placeOf(start, start + part.length, wholeWords: wholeWords);
  }

  test('part of a word has as much of it as its letters take', () {
    expect(placeOf(words, 'cells'), const Rect.fromLTRB(160, 22, 200, 42));
    expect(placeOf(words, 'ell'), const Rect.fromLTRB(170, 22, 190, 42));
    expect(placeOf(words, 'Pl'), const Rect.fromLTRB(100, 20, 115, 40));
    // All that's between two words is part of both together.
    expect(placeOf(words, 'ant ce'), const Rect.fromLTRB(115, 20, 180, 42));
    expect(placeOf(words, ' '), isNull);
  });

  test("a dot after a word, or an i in it, doesn't move the mark away", () {
    // As wide as Times New Roman prints them.
    const letters = {
      'a': 444, 'b': 500, 'e': 444, 'i': 278, 'm': 778, 'n': 500, 'o': 500, //
      'r': 333, 's': 389, 't': 278, 'l': 278, 'u': 500, '.': 250, ',': 250,
    };
    double widthOf(String text) =>
        [for (final letter in text.split('')) letters[letter]! / 1000]
            .fold(0, (sum, width) => sum + width);

    for (final (word, part) in [
      ('osmosis.', 'osmosis'),
      ('osmosis,', 'osmosis'),
      ('illumination.', 'illumination'),
      ('membranes', 'membrane'),
      ('immune', 'mune'),
    ]) {
      final start = word.indexOf(part);
      final from = widthOf(word.substring(0, start));
      final to = from + widthOf(part);
      final place = placeOf(
        PlacedWords(word, [Rect.fromLTRB(0, 0, widthOf(word), 1)]),
        part,
      )!;
      // Less than a fifth of a letter off.
      expect(place.left, closeTo(from, 0.1), reason: word);
      expect(place.right, closeTo(to, 0.1), reason: word);
    }
  });

  test('handwriting is placed by whole words, if it has spaces', () {
    expect(
      placeOf(words, 'ell', wholeWords: true),
      const Rect.fromLTRB(160, 22, 200, 42),
    );
    // A line of Japanese is one "word".
    final unspaced = PlacedWords('細胞の構造', const [Rect.fromLTRB(0, 0, 50, 10)]);
    expect(
      placeOf(unspaced, '構造', wholeWords: true),
      const Rect.fromLTRB(30, 0, 50, 10),
    );
  });

  test('words written across a box share it by their letters', () {
    void expectBoxes(PlacedWords line, List<Rect> boxes) => expect(line.boxes, [
      for (final box in boxes) rectMoreOrLessEquals(box, epsilon: 0.001),
    ]);
    final line = PlacedWords.across(
      'Plant cells',
      const Rect.fromLTRB(0, 5, 85, 15),
    );
    expect(line.isPlaced, isTrue);
    expectBoxes(line, const [
      Rect.fromLTRB(0, 5, 40, 15),
      Rect.fromLTRB(45, 5, 85, 15),
    ]);

    // From the right, as Arabic is written.
    final mirrored = PlacedWords.across(
      'خلية نبات',
      const Rect.fromLTRB(0, 5, 85, 15),
    );
    expectBoxes(mirrored, const [
      Rect.fromLTRB(45, 5, 85, 15),
      Rect.fromLTRB(0, 5, 40, 15),
    ]);
    expect(PlacedWords.across(' ', Rect.zero).boxes, isEmpty);
    expect(PlacedWords.across('', Rect.zero).boxes, isEmpty);
  });

  test('nobody knows where words without their own boxes are', () {
    final unplaced = PlacedWords('Plant cells', [words.boxes.first]);
    expect(unplaced.isPlaced, isFalse);
    expect(placeOf(unplaced, 'Plant'), isNull);
  });

  test('lines stay in order, each word with its box', () {
    final all = PlacedWords.lines([
      words,
      PlacedWords('have walls', const [
        Rect.fromLTRB(90, 60, 130, 80),
        Rect.fromLTRB(140, 60, 190, 80),
      ]),
    ]);
    expect(all.text, 'Plant cells\nhave walls');
    expect(placeOf(all, 'walls'), const Rect.fromLTRB(140, 60, 190, 80));
    expect((all.top, all.left), (20, 90));
  });

  test('a page full of words is searched quickly, wherever they are', () {
    final many = PlacedWords(
      List.filled(20000, 'cell').join(' '),
      List.generate(20000, (i) => Rect.fromLTWH(i * 1.0, 0, 1, 1)),
    );
    final stopwatch = Stopwatch()..start();
    for (var word = 0; word < 20000; word++) {
      final start = word * 5;
      expect(many.placeOf(start, start + 4)!.left, word);
    }
    // Going through them all each time would take far longer.
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 2)));
  });

  test('places are kept as whole numbers, and come back', () {
    final numbers = words.toNumbers();
    expect(numbers, [100, 20, 140, 40, 160, 22, 200, 42]);
    expect(PlacedWords.boxesFrom(numbers), words.boxes);

    final share = PlacedWords('a', const [Rect.fromLTRB(0.1, 0.25, 0.5, 1)]);
    final parts = share.toNumbers(scale: 10000);
    expect(parts, [1000, 2500, 5000, 10000]);
    expect(PlacedWords.boxesFrom(parts, scale: 10000), share.boxes);
  });

  test('anything else that was kept is no place', () {
    for (final odd in <Object?>[
      null,
      'a',
      5,
      <Object?>[1, 2, 3],
      <Object?>[1, 2, 3, null],
      <Object?>[1, 2, 3, double.nan],
      <Object?>[1, 2, 3, double.infinity],
      <Object?>[1, 2, 3, '4'],
      <String, Object?>{},
    ]) {
      expect(PlacedWords.boxesFrom(odd), isEmpty, reason: '$odd');
    }
  });
}
