import 'dart:math' as math;
import 'dart:ui' show Rect;

/// Words that were read, such as a line of handwriting or those on a scan,
/// and where each of them is, in whatever the reader measures in.
class PlacedWords {
  PlacedWords(this.text, this.boxes);

  /// [text] written across [box], when only that is known: each word gets as
  /// much of it as its letters take.
  factory PlacedWords.across(String text, Rect box) => PlacedWords(text, [
    for (final word in _word.allMatches(text))
      _partOf(box, text, word.start, word.end),
  ]);

  /// All of [lines], one under the other.
  factory PlacedWords.lines(Iterable<PlacedWords> lines) => PlacedWords(
    lines.map((line) => line.text).join('\n'),
    [for (final line in lines) ...line.boxes],
  );

  final String text;

  /// The box around each word of [text]: what's between its spaces.
  final List<Rect> boxes;

  static final _word = RegExp(r'\S+');

  late final List<Match> _words = _word.allMatches(text).toList();

  /// The top and the left of all its words together.
  double get top => boxes.map((box) => box.top).reduce(math.min);
  double get left => boxes.map((box) => box.left).reduce(math.min);

  /// How many words [text] has.
  static int count(String text) => _word.allMatches(text).length;

  /// Whether every word has its box. If not, nobody can tell which has which.
  bool get isPlaced => _words.length == boxes.length;

  /// The box around what [text] says from [start] up to [end]. Of a word
  /// that's only partly in there it has as much as its letters in there take,
  /// or all of it with [wholeWords], for writing where nobody can tell. Null
  /// if it isn't known.
  Rect? placeOf(int start, int end, {bool wholeWords = false}) {
    if (!isPlaced) return null;
    Rect? place;
    for (
      var i = _firstEndingAfter(start);
      i < _words.length && _words[i].start < end;
      i++
    ) {
      final (word, box) = (_words[i], boxes[i]);
      final part = wholeWords && !_unspaced.hasMatch(word[0]!)
          ? box
          : _partOf(
              box,
              word[0]!,
              math.max(0, start - word.start),
              math.min(word.end, end) - word.start,
            );
      place = place?.expandToInclude(part) ?? part;
    }
    return place;
  }

  /// Where in [box], which says [text], its letters from [start] up to [end]
  /// are.
  static Rect _partOf(Rect box, String text, int start, int end) {
    final all = _widthOf(text, 0, text.length);
    final from = _widthOf(text, 0, start) / all * box.width;
    final to = from + _widthOf(text, start, end) / all * box.width;
    return readsFromRight(text)
        ? Rect.fromLTRB(box.right - to, box.top, box.right - from, box.bottom)
        : Rect.fromLTRB(box.left + from, box.top, box.left + to, box.bottom);
  }

  /// About how wide [text] is in print from [start] up to [end], in letters:
  /// an "i" or a dot takes half as much as an "n", and an "m" half as much
  /// again.
  static double _widthOf(String text, int start, int end) {
    var width = 0.0;
    for (var i = start; i < end; i++) {
      width += switch (text[i]) {
        final letter when _narrow.contains(letter) => 0.5,
        final letter when _wide.contains(letter) => 1.5,
        _ => 1,
      };
    }
    return width;
  }

  static const _narrow = " .,:;'!|()[]/-iljtfrI";
  static const _wide = 'mwMW';

  /// The first word that ends after [at]. There can be thousands on a page,
  /// and as many places to find.
  int _firstEndingAfter(int at) {
    var (low, high) = (0, _words.length);
    while (low < high) {
      final middle = (low + high) ~/ 2;
      _words[middle].end > at ? high = middle : low = middle + 1;
    }
    return low;
  }

  /// Scripts that write one word right after the other. What stands between
  /// two spaces there can be a whole line.
  static final _unspaced = RegExp(
    r'[\p{Script=Han}\p{Script=Hiragana}\p{Script=Katakana}\p{Script=Thai}'
    r'\p{Script=Lao}\p{Script=Khmer}\p{Script=Myanmar}]',
    unicode: true,
  );

  /// [boxes] as whole numbers, four for each, to keep them. They're
  /// multiplied by [scale] first, for places that would be alike without.
  List<int> toNumbers({double scale = 1}) => [
    for (final box in boxes)
      for (final side in [box.left, box.top, box.right, box.bottom])
        (side * scale).round(),
  ];

  /// The boxes [toNumbers] made [numbers] of; none if it didn't.
  static List<Rect> boxesFrom(Object? numbers, {double scale = 1}) {
    if (numbers is! List<Object?> || numbers.length % 4 != 0) return const [];
    final sides = [
      for (final number in numbers)
        if (number is num && number.isFinite) number / scale,
    ];
    if (sides.length != numbers.length) return const [];
    return [
      for (var i = 0; i < sides.length; i += 4)
        Rect.fromLTRB(sides[i], sides[i + 1], sides[i + 2], sides[i + 3]),
    ];
  }
}

/// Whether [text] is written from right to left, like Arabic: its first
/// letter tells.
bool readsFromRight(String text) => _fromRight.hasMatch(text);

final _fromRight = RegExp(
  r'^\P{L}*[\u0590-\u08FF\uFB1D-\uFEFC]',
  unicode: true,
);
