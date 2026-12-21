import 'dart:math' as math;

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
  final heights = [for (final box in letters) box.height]..sort();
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
