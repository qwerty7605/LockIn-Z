import 'dart:math' as math;
import 'dart:ui';

/// Where a highlighter stroke along [stroke], [width] wide, highlights the
/// text whose letters are [letters], all in page points: one box for each
/// line of text it passes over, from the first letter it touches on that
/// line to the last. Empty if it touches no letters.
List<Rect> highlightedLines(
  List<Rect> letters,
  List<Offset> stroke,
  double width,
) {
  if (stroke.isEmpty) return const [];
  var bounds = Rect.fromPoints(stroke.first, stroke.first);
  for (final point in stroke) {
    bounds = bounds.expandToInclude(Rect.fromPoints(point, point));
  }
  final hit = <Rect>[];
  for (final letter in letters) {
    if (letter.isEmpty) continue;
    // A letter counts when the stroke passes over its middle, give or take
    // half the stroke's width and a third of the letter's height across.
    final slack = width / 2 + letter.height / 3;
    // Along the line, only letters whose middle the stroke reaches, near
    // enough: highlighting stops where the stroke does.
    final along = letter.width / 4;
    if (letter.center.dx < bounds.left - along ||
        letter.center.dx > bounds.right + along ||
        letter.center.dy < bounds.top - slack ||
        letter.center.dy > bounds.bottom + slack) {
      continue;
    }
    if (_distanceTo(stroke, letter.center) <= slack) hit.add(letter);
  }
  if (hit.isEmpty) return const [];

  // Letters whose heights overlap mostly are on the same line.
  hit.sort((a, b) => a.center.dy.compareTo(b.center.dy));
  final lines = <Rect>[];
  for (final letter in hit) {
    final last = lines.isEmpty ? null : lines.last;
    if (last != null && _sameLine(last, letter)) {
      lines.last = last.expandToInclude(letter);
    } else {
      lines.add(letter);
    }
  }
  return lines;
}

bool _sameLine(Rect line, Rect letter) {
  final overlap =
      math.min(line.bottom, letter.bottom) - math.max(line.top, letter.top);
  return overlap > math.min(line.height, letter.height) / 2;
}

double _distanceTo(List<Offset> line, Offset point) {
  if (line.length == 1) return (point - line.first).distance;
  var nearest = double.infinity;
  for (var i = 1; i < line.length; i++) {
    final a = line[i - 1];
    final b = line[i];
    final ab = b - a;
    final length = ab.distanceSquared;
    final t = length == 0
        ? 0.0
        : (((point - a).dx * ab.dx + (point - a).dy * ab.dy) / length).clamp(
            0.0,
            1.0,
          );
    nearest = math.min(nearest, (point - (a + ab * t)).distance);
  }
  return nearest;
}
