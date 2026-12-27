import 'dart:math' as math;
import 'dart:ui' show Rect;

import '../../domain/models/placed_words.dart';
import '../../domain/models/stroke.dart';

/// A line of handwriting: its strokes in the order they were written, and
/// the area they cover.
class HandwritingLine {
  HandwritingLine._(this.strokes, List<_Box> boxes)
    : left = boxes.map((box) => box.left).reduce(math.min),
      top = boxes.map((box) => box.top).reduce(math.min),
      right = boxes.map((box) => box.right).reduce(math.max),
      bottom = boxes.map((box) => box.bottom).reduce(math.max);

  final List<Stroke> strokes;
  final double left;
  final double top;
  final double right;
  final double bottom;

  double get width => right - left;
  double get height => bottom - top;
}

/// Splits [strokes] of handwriting into lines, top first. Handwriting is
/// read best a line at a time.
///
/// Going from left to right, each letter or word joins the line whose last
/// few are nearest its height on the page, so lines may slope. Dots,
/// accents and commas then join the line of the letter nearest to them.
List<HandwritingLine> handwritingLines(Iterable<Stroke> strokes) {
  final boxes = [
    for (final stroke in strokes)
      if (stroke.points.isNotEmpty) _Box(stroke),
  ];
  if (boxes.isEmpty) return const [];
  final sizes = [for (final box in boxes) math.max(box.height, box.width)]
    ..sort();
  // Marks are small next to the bigger half of the strokes.
  final usual = sizes[sizes.length * 3 ~/ 4];
  bool isMark(_Box box) => math.max(box.height, box.width) < usual * 0.3;
  var letters = boxes.where((box) => !isMark(box)).toList();
  if (letters.isEmpty) letters = boxes;
  // The bars of an "E" don't tell how tall it is.
  final tall = letters.where((box) => !box.isBar);
  final heights = [for (final box in tall.isEmpty ? letters : tall) box.height]
    ..sort();
  final letterHeight = math.max(heights[heights.length ~/ 2], usual * 0.3);

  letters.sort((a, b) => a.left.compareTo(b.left));
  final lines = <List<_Box>>[];
  for (final box in letters) {
    List<_Box>? nearest;
    var distance = letterHeight * _reach;
    for (final line in lines) {
      final away = (_middleOfEnd(line) - box.middle).abs();
      if (away < distance) {
        distance = away;
        nearest = line;
      }
    }
    nearest == null ? lines.add([box]) : nearest.add(box);
  }
  for (final box in boxes) {
    if (letters.contains(box)) continue;
    var best = lines.first;
    var distance = double.infinity;
    for (final line in lines) {
      for (final letter in line) {
        if (letter.isMark) continue;
        final away = letter.distanceTo(box);
        if (away < distance) {
          distance = away;
          best = line;
        }
      }
    }
    best.add(box..isMark = true);
  }

  double middle(List<_Box> line) =>
      line.map((box) => box.middle).reduce((a, b) => a + b) / line.length;
  lines.sort((a, b) => middle(a).compareTo(middle(b)));
  return [
    for (final line in lines)
      HandwritingLine._(
        [for (final box in line) box.stroke]..sort(_byTime),
        line,
      ),
  ];
}

/// Where each word of [text] is, which is what [line] says: the writing
/// between its widest gaps, as many of them as [text] has spaces. If there
/// aren't enough, as when it was written without lifting the pen, each word
/// gets as much of the line as it has letters.
PlacedWords placedOnLine(String text, HandwritingLine line) {
  final boxes = [for (final stroke in line.strokes) _Box(stroke)]
    ..sort((a, b) => a.left.compareTo(b.left));
  // What's written without a gap, from the left.
  final parts = <Rect>[];
  for (final box in boxes) {
    final part = Rect.fromLTRB(box.left, box.top, box.right, box.bottom);
    if (parts.isNotEmpty && part.left <= parts.last.right) {
      parts.last = parts.last.expandToInclude(part);
    } else {
      parts.add(part);
    }
  }
  final count = PlacedWords.count(text);
  if (count == 0 || parts.length < count) {
    return PlacedWords.across(
      text,
      Rect.fromLTRB(line.left, line.top, line.right, line.bottom),
    );
  }
  double gapAfter(int i) => parts[i + 1].left - parts[i].right;
  final gaps = [for (var i = 0; i < parts.length - 1; i++) i]
    ..sort((a, b) => gapAfter(b).compareTo(gapAfter(a)));
  final ends = {...gaps.take(count - 1), parts.length - 1};
  final words = <Rect>[];
  Rect? word;
  for (final (i, part) in parts.indexed) {
    word = word?.expandToInclude(part) ?? part;
    if (!ends.contains(i)) continue;
    words.add(word);
    word = null;
  }
  return PlacedWords(text, readsFromRight(text) ? [...words.reversed] : words);
}

/// How far a letter's middle may be above or below its line's, in letter
/// heights: room for tall letters and tails, but not for the next line.
const _reach = 0.95;

/// The middle of the last few letters of [line].
double _middleOfEnd(List<_Box> line) {
  final end = line.skip(math.max(0, line.length - 4));
  return end.map((box) => box.middle).reduce((a, b) => a + b) / end.length;
}

int _byTime(Stroke a, Stroke b) {
  final byTime = a.startedAt.compareTo(b.startedAt);
  return byTime != 0 ? byTime : a.id.compareTo(b.id);
}

class _Box {
  _Box(this.stroke)
    : left = _least(stroke, (point) => point.x),
      top = _least(stroke, (point) => point.y),
      right = -_least(stroke, (point) => -point.x),
      bottom = -_least(stroke, (point) => -point.y);

  final Stroke stroke;
  final double left;
  final double top;
  final double right;
  final double bottom;

  /// Whether it joined its line as a mark.
  bool isMark = false;

  double get width => right - left;
  double get height => bottom - top;
  double get middle => (top + bottom) / 2;

  /// Whether it's a straight line across, like those of an "E" or one under
  /// a heading. A low word such as "mum" goes up and down on its way.
  late final bool isBar = height < width * 0.25 && _length < width * 1.2;

  double get _length {
    var length = 0.0;
    for (var i = 1; i < stroke.points.length; i++) {
      final (from, to) = (stroke.points[i - 1], stroke.points[i]);
      final (across, down) = (to.x - from.x, to.y - from.y);
      length += math.sqrt(across * across + down * down);
    }
    return length;
  }

  double distanceTo(_Box other) {
    final across = math.max(
      0.0,
      math.max(left - other.right, other.left - right),
    );
    final down = math.max(
      0.0,
      math.max(top - other.bottom, other.top - bottom),
    );
    return math.sqrt(across * across + down * down);
  }

  static double _least(Stroke stroke, double Function(StrokePoint) value) =>
      stroke.points.map(value).reduce(math.min);
}
