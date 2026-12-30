import 'dart:math' as math;
import 'dart:math' show Point;
import 'dart:typed_data';

import 'photo_corners.dart';

/// How long the longer side of the picture given to [findPage] is best, in
/// pixels: enough to place corners well, and quick to go through.
const pageFindingSide = 640;

/// Finds the paper, board or screen in a photo by its edges: four straight
/// sides, brighter inside than out all the way around, or darker. Returns
/// null if nothing in the photo is like that, or if it fills the photo.
///
/// [gray] is how bright each pixel of the photo is, row by row, made small:
/// [width] by [height], with the longer side about [pageFindingSide].
PhotoCorners? findPage(Uint8List gray, int width, int height) {
  if (width < 32 || height < 32) return null;
  final fine = _Picture.of(gray, width, height).blurred();
  final step = math.max(1, (math.max(width, height) / 160).round());
  final coarse = fine.smaller(step).blurred();
  final found = _Search(coarse, fine, step).best();
  if (found == null) return null;
  final sides = [
    for (var i = 0; i < 4; i++)
      _placed(
        fine,
        _scaled(found.corners[i], step),
        _scaled(found.corners[(i + 1) % 4], step),
        brighterInside: found.brighterInside,
        onEdge: found.onEdge[i],
        reach: step * 1.6,
      ),
  ];
  final corners = <Point<double>>[];
  for (var i = 0; i < 4; i++) {
    final corner = _crossing(sides[(i + 3) % 4], sides[i]);
    if (corner == null) return null;
    corners.add(
      Point(
        ((corner.x + 0.5) / width).clamp(0.0, 1.0),
        ((corner.y + 0.5) / height).clamp(0.0, 1.0),
      ),
    );
  }
  final page = PhotoCorners.of(corners);
  return page.isUsable && page.area < 0.96 ? page : null;
}

Point<double> _scaled(Point<double> point, int step) =>
    Point((point.x + 0.5) * step - 0.5, (point.y + 0.5) * step - 0.5);

typedef _Side = (Point<double> from, Point<double> to);

/// Where the lines through [a] and [b] meet; null if they're level.
Point<double>? _crossing(_Side a, _Side b) {
  final ((a1, a2), (b1, b2)) = (a, b);
  final (ax, ay) = (a2.x - a1.x, a2.y - a1.y);
  final (bx, by) = (b2.x - b1.x, b2.y - b1.y);
  final across = ax * by - ay * bx;
  if (across.abs() < 1e-9) return null;
  final along = ((b1.x - a1.x) * by - (b1.y - a1.y) * bx) / across;
  return Point(a1.x + ax * along, a1.y + ay * along);
}

/// The side from [from] to [to], found roughly on a smaller picture, moved
/// to where [picture] changes brightness most, up to [reach] pixels away.
/// The page is on its right, going from [from] to [to].
_Side _placed(
  _Picture picture,
  Point<double> from,
  Point<double> to, {
  required bool brighterInside,
  required bool onEdge,
  required double reach,
}) {
  final length = from.distanceTo(to);
  if (onEdge || length < 1) return (from, to);
  final (ux, uy) = ((to.x - from.x) / length, (to.y - from.y) / length);
  // Into the page.
  final (nx, ny) = (-uy, ux);
  final sign = brighterInside ? 1.0 : -1.0;
  final found = <({double along, double off})>[];
  const count = 56;
  for (var i = 0; i < count; i++) {
    final along = length * (0.04 + 0.92 * i / (count - 1));
    final (x, y) = (from.x + ux * along, from.y + uy * along);
    var best = 1.0;
    double? at;
    for (var off = -reach; off <= reach; off += 0.5) {
      final (px, py) = (x + nx * off, y + ny * off);
      if (!picture.has(px, py, margin: 2)) continue;
      final change =
          sign *
          (picture.at(px + nx * 1.5, py + ny * 1.5) -
              picture.at(px - nx * 1.5, py - ny * 1.5));
      if (change > best) {
        best = change;
        at = off;
      }
    }
    if (at != null) found.add((along: along, off: at));
  }
  // The line through most of them, leaving out the ones far from it.
  var kept = found;
  var (start, slope) = (0.0, 0.0);
  for (final near in [reach * 2, 2.5, 1.5, 1.0]) {
    if (kept.length < count / 4) return (from, to);
    final n = kept.length;
    final middle = kept.fold(0.0, (sum, each) => sum + each.along) / n;
    final off = kept.fold(0.0, (sum, each) => sum + each.off) / n;
    var (top, bottom) = (0.0, 0.0);
    for (final each in kept) {
      top += (each.along - middle) * (each.off - off);
      bottom += (each.along - middle) * (each.along - middle);
    }
    slope = bottom == 0 ? 0 : top / bottom;
    start = off - slope * middle;
    kept = [
      for (final each in found)
        if ((each.off - start - slope * each.along).abs() <= near) each,
    ];
  }
  final end = start + slope * length;
  return (
    Point(from.x + nx * start, from.y + ny * start),
    Point(to.x + nx * end, to.y + ny * end),
  );
}

/// How bright each pixel of a picture is.
class _Picture {
  _Picture(this.values, this.width, this.height);

  factory _Picture.of(Uint8List gray, int width, int height) => _Picture(
    Float32List.fromList([for (final value in gray) value.toDouble()]),
    width,
    height,
  );

  final Float32List values;
  final int width;
  final int height;

  bool has(double x, double y, {double margin = 0}) =>
      x >= margin &&
      y >= margin &&
      x <= width - 1 - margin &&
      y <= height - 1 - margin;

  /// How bright it is at [x], [y], between its pixels.
  double at(double x, double y) {
    final left = x.floor().clamp(0, width - 2);
    final top = y.floor().clamp(0, height - 2);
    final (dx, dy) = (x - left, y - top);
    final at = top * width + left;
    return (values[at] * (1 - dx) + values[at + 1] * dx) * (1 - dy) +
        (values[at + width] * (1 - dx) + values[at + width + 1] * dx) * dy;
  }

  /// With each pixel the average of itself and those around it, which
  /// takes out grain and thin letters.
  _Picture blurred() {
    final across = Float32List(values.length);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final at = y * width + x;
        final left = values[x > 0 ? at - 1 : at];
        final right = values[x < width - 1 ? at + 1 : at];
        across[at] = (left + 2 * values[at] + right) / 4;
      }
    }
    final both = Float32List(values.length);
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        final at = y * width + x;
        final above = across[y > 0 ? at - width : at];
        final below = across[y < height - 1 ? at + width : at];
        both[at] = (above + 2 * across[at] + below) / 4;
      }
    }
    return _Picture(both, width, height);
  }

  /// [step] times smaller, each pixel the average of what it replaces.
  _Picture smaller(int step) {
    if (step == 1) return this;
    final (toWidth, toHeight) = (width ~/ step, height ~/ step);
    final small = Float32List(toWidth * toHeight);
    for (var y = 0; y < toHeight; y++) {
      for (var x = 0; x < toWidth; x++) {
        var sum = 0.0;
        for (var dy = 0; dy < step; dy++) {
          final row = (y * step + dy) * width + x * step;
          for (var dx = 0; dx < step; dx++) {
            sum += values[row + dx];
          }
        }
        small[y * toWidth + x] = sum / (step * step);
      }
    }
    return _Picture(small, toWidth, toHeight);
  }
}

/// A straight line in the picture: the points [away] from its middle in
/// the direction [cos], [sin].
class _Line {
  const _Line(this.cos, this.sin, this.away, {this.onEdge = false});

  final double cos;
  final double sin;
  final double away;

  /// Whether it's the picture's own edge, for a page that goes on past it.
  final bool onEdge;

  Point<double>? meets(_Line other) {
    final across = cos * other.sin - sin * other.cos;
    if (across.abs() < 0.2) return null;
    return Point(
      (away * other.sin - other.away * sin) / across,
      (other.away * cos - away * other.cos) / across,
    );
  }
}

typedef _Found = ({
  List<Point<double>> corners,
  List<bool> onEdge,
  bool brighterInside,
});

/// Looks at what's around a page that may have been found. If there's writing
/// out there, it's likely part of a bigger page: a printed picture, a box, or
/// what's between a line of bold letters and the edge of a shadow. Taking
/// that for the page would cut the rest of it off.
class _Surroundings {
  _Surroundings(_Picture picture)
    : columns = picture.width ~/ _cell,
      rows = picture.height ~/ _cell {
    final _Picture(:width, :height) = picture;
    final values = Uint8List.fromList([
      for (final value in picture.values) value.round().clamp(0, 255),
    ]);
    // Fills in what's thin and dark, as writing is; bigger dark things stay.
    var filled = values;
    for (final largest in [true, false]) {
      filled = _extremes(filled, width, height, 1, width, largest: largest);
      filled = _extremes(filled, height, width, width, 1, largest: largest);
    }
    brightness = Uint8List(columns * rows);
    writing = Uint8List(columns * rows);
    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        final start = row * _cell * width + column * _cell;
        var thin = 0;
        for (var y = 0; y < _cell; y++) {
          for (
            var at = start + y * width;
            at < start + y * width + _cell;
            at++
          ) {
            if (values[at] * 100 < filled[at] * 85 && filled[at] > 40) thin++;
          }
        }
        final cell = row * columns + column;
        writing[cell] = thin;
        // Any pixel of it will do, as there are many cells.
        brightness[cell] = values[start + (_cell ~/ 2) * (width + 1)];
      }
    }
  }

  /// The side of the squares the picture is looked at in, in pixels.
  static const _cell = 8;

  /// How far from bright paper the middle of a thin stroke can be, in pixels.
  static const _stroke = 5;

  final int columns;
  final int rows;

  /// How bright a pixel in each cell is.
  late final Uint8List brightness;

  /// How many pixels of each cell are thin and darker than what's on both
  /// sides of them.
  late final Uint8List writing;

  /// What's around [corners]: how much of it is writing, as a share, and how
  /// bright what's inside is beside it.
  ({double writing, double inside}) around(List<Point<double>> corners) {
    final sides = <({double x, double y, double dx, double dy})>[];
    for (var i = 0; i < 4; i++) {
      final (from, to) = (corners[i], corners[(i + 1) % 4]);
      final length = math.max(1e-6, from.distanceTo(to));
      sides.add((
        x: from.x,
        y: from.y,
        dx: (to.x - from.x) / length,
        dy: (to.y - from.y) / length,
      ));
    }
    // Along its sides are its frame and its shadow.
    const margin = _cell * 1.5;
    final (inside, outside) = (Int32List(256), Int32List(256));
    var (allInside, allOutside, thin) = (0, 0, 0);
    for (var row = 0; row < rows; row++) {
      final y = (row + 0.5) * _cell;
      for (var column = 0; column < columns; column++) {
        final x = (column + 0.5) * _cell;
        var into = double.infinity;
        for (final side in sides) {
          into = math.min(
            into,
            (y - side.y) * side.dx - (x - side.x) * side.dy,
          );
        }
        final cell = row * columns + column;
        if (into > margin) {
          inside[brightness[cell]]++;
          allInside++;
        } else if (into < -margin) {
          outside[brightness[cell]]++;
          allOutside++;
          thin += writing[cell];
        }
      }
    }
    if (allOutside == 0) return (writing: 0, inside: 1);
    return (
      writing: thin / (allOutside * _cell * _cell),
      inside:
          _middle(inside, allInside) /
          math.max(1, _middle(outside, allOutside)),
    );
  }

  /// The value half of the [all] values that [counts] counts are below.
  static int _middle(Int32List counts, int all) {
    var seen = 0;
    for (var value = 0; value < 256; value++) {
      seen += counts[value];
      if (seen * 2 >= all) return value;
    }
    return 255;
  }

  /// Gives each of [values] the largest or smallest within [_stroke] of it
  /// along its line. There are [lines] lines, each starting [between] after
  /// the one before, of [length] values that are [apart] from one another.
  static Uint8List _extremes(
    Uint8List values,
    int length,
    int lines,
    int apart,
    int between, {
    required bool largest,
  }) {
    const reach = _stroke * 2 + 1;
    final result = Uint8List(values.length);
    // The most so far in each stretch of [reach], from its start and from its
    // end: any [reach] values are the end of one and the start of the next.
    final (fromStart, fromEnd) = (Uint8List(length), Uint8List(length));
    // The smallest of the values is the largest of what's left to 255.
    final flip = largest ? 0 : 255;
    for (var line = 0; line < lines; line++) {
      final start = line * between;
      for (var first = 0; first < length; first += reach) {
        final end = math.min(first + reach, length);
        var most = 0;
        for (var i = first; i < end; i++) {
          final value = values[start + i * apart] ^ flip;
          if (value > most) most = value;
          fromStart[i] = most;
        }
        most = 0;
        for (var i = end - 1; i >= first; i--) {
          final value = values[start + i * apart] ^ flip;
          if (value > most) most = value;
          fromEnd[i] = most;
        }
      }
      for (var i = 0; i < length; i++) {
        final before = fromEnd[i < _stroke ? 0 : i - _stroke];
        final after =
            fromStart[i + _stroke < length ? i + _stroke : length - 1];
        result[start + i * apart] = (before > after ? before : after) ^ flip;
      }
    }
    return result;
  }
}

/// Looks for four lines around something in a small picture.
class _Search {
  _Search(this.picture, this._fine, this._step)
    : width = picture.width,
      height = picture.height,
      acrossChange = Float32List(picture.values.length),
      downChange = Float32List(picture.values.length) {
    final values = picture.values;
    final sizes = <double>[];
    for (var y = 1; y < height - 1; y++) {
      for (var x = 1; x < width - 1; x++) {
        final at = y * width + x;
        final (above, below) = (at - width, at + width);
        final across =
            (values[above + 1] +
                2 * values[at + 1] +
                values[below + 1] -
                values[above - 1] -
                2 * values[at - 1] -
                values[below - 1]) /
            8;
        final down =
            (values[below - 1] +
                2 * values[below] +
                values[below + 1] -
                values[above - 1] -
                2 * values[above] -
                values[above + 1]) /
            8;
        acrossChange[at] = across;
        downChange[at] = down;
        sizes.add(math.sqrt(across * across + down * down));
      }
    }
    sizes.sort();
    least = (sizes[(sizes.length * 0.97).floor()] * 0.12).clamp(0.8, 4.0);
  }

  final _Picture picture;
  final int width;
  final int height;

  /// The picture before it was made [_step] times smaller.
  final _Picture _fine;
  final int _step;
  late final _surroundings = _Surroundings(_fine);

  /// How fast each pixel gets brighter to the right, and downward.
  final Float32List acrossChange;
  final Float32List downChange;

  /// The least change that counts as an edge.
  late final double least;

  /// How far from a side to look for the page and what it lies on. A line
  /// printed or written on a page has the page on both sides of it.
  static const _past = 4.0;

  static const _turns = 180;
  static const _most = 14;

  /// The best four sides, or null if none are good enough.
  _Found? best() {
    final (:upright, :level) = _lines();
    final (midX, midY) = (width / 2, height / 2);
    upright.sort((a, b) => (a.away / a.cos).compareTo(b.away / b.cos));
    level.sort((a, b) => (a.away / a.sin).compareTo(b.away / b.sin));
    _Found? found;
    var most = 0.0;
    for (final (i, left) in upright.indexed) {
      for (final right in upright.skip(i + 1)) {
        if (right.away / right.cos - left.away / left.cos < width * 0.2) {
          continue;
        }
        for (final (j, top) in level.indexed) {
          for (final bottom in level.skip(j + 1)) {
            if (bottom.away / bottom.sin - top.away / top.sin < height * 0.2) {
              continue;
            }
            final corners = <Point<double>>[];
            for (final (a, b) in [
              (left, top),
              (top, right),
              (right, bottom),
              (bottom, left),
            ]) {
              final corner = a.meets(b);
              if (corner == null ||
                  corner.x.abs() > midX * 1.5 ||
                  corner.y.abs() > midY * 1.5) {
                break;
              }
              corners.add(Point(corner.x + midX, corner.y + midY));
            }
            if (corners.length < 4) continue;
            final onEdge = [
              top.onEdge,
              right.onEdge,
              bottom.onEdge,
              left.onEdge,
            ];
            // Two lines of writing across the whole photo aren't a page.
            if (top.onEdge && bottom.onEdge || left.onEdge && right.onEdge) {
              continue;
            }
            final area = PhotoCorners.of([
              for (final corner in corners)
                Point(corner.x / width, corner.y / height),
            ]);
            if (!area.isUsable || area.area < 0.08) continue;
            for (final brighterInside in [true, false]) {
              final score = _score(corners, onEdge, brighterInside, most);
              if (score == null) continue;
              // A page over a table printed on it.
              final size = 0.55 + 0.45 * math.sqrt(area.area);
              if (score * size <= most) continue;
              final likely = _likely(score, corners, brighterInside);
              if (likely < _least) continue;
              final weighed = likely * size;
              if (weighed <= most) continue;
              most = weighed;
              found = (
                corners: corners,
                onEdge: onEdge,
                brighterInside: brighterInside,
              );
            }
          }
        }
      }
    }
    return found;
  }

  /// The least a page's score can be.
  static const _least = 0.66;

  /// [score] made smaller, down to 0, the likelier it is that what's between
  /// [corners] is only a part of a page, by what's around it.
  double _likely(
    double score,
    List<Point<double>> corners,
    bool brighterInside,
  ) {
    final (:writing, :inside) = _surroundings.around([
      for (final corner in corners) _scaled(corner, _step),
    ]);
    if (!brighterInside) {
      // Around a board or a screen there's no writing, and it's dark nearly
      // everywhere, unlike a block of bold letters.
      return writing < 0.015 && inside < 0.7 ? score : 0;
    }
    // A page can lie on others, but then its edges are clear all around.
    final unclear = ((0.96 - score) / 0.06).clamp(0.0, 1.0);
    final written = ((writing - 0.01) / 0.03).clamp(0.0, 1.0);
    return score * (1 - 0.3 * unclear * written);
  }

  /// How much of the way around [corners] is an edge with the page on the
  /// right side of it, from 0 to 1. Null if a side has too little, or the
  /// whole is no better than [most].
  double? _score(
    List<Point<double>> corners,
    List<bool> onEdge,
    bool brighterInside,
    double most,
  ) {
    const count = 32;
    final sign = brighterInside ? 1.0 : -1.0;
    var sum = 0.0;
    for (var side = 0; side < 4; side++) {
      if ((sum + 4 - side) / 4 <= most) return null;
      if (onEdge[side]) {
        // Nobody knows what's past it, so a side in the photo is better.
        sum += 0.5;
        continue;
      }
      final (from, to) = (corners[side], corners[(side + 1) % 4]);
      final length = from.distanceTo(to);
      final (nx, ny) = (-(to.y - from.y) / length, (to.x - from.x) / length);
      var edges = 0;
      var steps = 0;
      var seen = 0;
      for (var i = 0; i < count; i++) {
        final along = 0.05 + 0.9 * i / (count - 1);
        final x = from.x + (to.x - from.x) * along;
        final y = from.y + (to.y - from.y) * along;
        if (x < 1 || y < 1 || x > width - 2 || y > height - 2) continue;
        seen++;
        final (inX, inY) = (x + nx * _past, y + ny * _past);
        final (outX, outY) = (x - nx * _past, y - ny * _past);
        if (!picture.has(inX, inY) ||
            !picture.has(outX, outY) ||
            sign * (picture.at(inX, inY) - picture.at(outX, outY)) >=
                least * 2) {
          steps++;
        }
        for (final off in const [0, -1, 1]) {
          final (px, py) = ((x + nx * off).round(), (y + ny * off).round());
          if (px < 1 || py < 1 || px > width - 2 || py > height - 2) continue;
          final at = py * width + px;
          final (gx, gy) = (acrossChange[at], downChange[at]);
          final inward = sign * (gx * nx + gy * ny);
          if (inward < least) continue;
          // Letters change every which way; an edge straight across it.
          if (inward * inward < 0.7 * (gx * gx + gy * gy)) continue;
          edges++;
          break;
        }
      }
      if (seen < count / 4) return null;
      // What's out of the photo is likely as good as what's in it.
      final share =
          edges /
          seen *
          (1 - 0.2 * (count - seen) / count) *
          (0.5 + 0.5 * steps / seen);
      if (share < 0.5) return null;
      sum += share;
    }
    return sum / 4 < _least ? null : sum / 4;
  }

  /// [line], found to about a degree, moved and turned to fit the edge it
  /// goes along.
  _Line _fitted(_Line line) {
    var fitted = line;
    final (midX, midY) = (width / 2, height / 2);
    for (final near in const [2.5, 1.5]) {
      final _Line(:cos, :sin, :away) = fitted;
      var (n, along, off) = (0.0, 0.0, 0.0);
      var (alongAlong, alongOff) = (0.0, 0.0);
      for (var y = 1; y < height - 1; y++) {
        for (var x = 1; x < width - 1; x++) {
          final (px, py) = (x - midX, y - midY);
          final from = px * cos + py * sin - away;
          if (from.abs() > near) continue;
          final at = y * width + x;
          final (gx, gy) = (acrossChange[at], downChange[at]);
          final size = math.sqrt(gx * gx + gy * gy);
          if (size < least || (gx * cos + gy * sin).abs() < size * 0.95) {
            continue;
          }
          final weight = math.min(1.0, size / (least * 3));
          final t = py * cos - px * sin;
          n += weight;
          along += weight * t;
          off += weight * from;
          alongAlong += weight * t * t;
          alongOff += weight * t * from;
        }
      }
      final spread = n * alongAlong - along * along;
      if (n < 4 || spread < 1e-6) return fitted;
      final slope = (n * alongOff - along * off) / spread;
      final start = (off - slope * along) / n;
      final length = math.sqrt(1 + slope * slope);
      fitted = _Line(
        (cos + slope * sin) / length,
        (sin - slope * cos) / length,
        (away + start) / length,
      );
    }
    return fitted;
  }

  /// The strongest straight edges, near upright and near level, and the
  /// picture's own.
  ({List<_Line> upright, List<_Line> level}) _lines() {
    final reach = (math.sqrt(width * width + height * height) / 2).ceil() + 2;
    final rows = reach * 2 + 1;
    final votes = Float32List(_turns * rows);
    final cos = [
      for (var i = 0; i < _turns; i++) math.cos(i * math.pi / _turns),
    ];
    final sin = [
      for (var i = 0; i < _turns; i++) math.sin(i * math.pi / _turns),
    ];
    final (midX, midY) = (width / 2, height / 2);
    for (var y = 1; y < height - 1; y++) {
      for (var x = 1; x < width - 1; x++) {
        final at = y * width + x;
        final (gx, gy) = (acrossChange[at], downChange[at]);
        final size = math.sqrt(gx * gx + gy * gy);
        if (size < least) continue;
        final weight = math.min(1.0, size / (least * 3));
        // The line's direction is known, so each pixel votes only for it.
        final turn = (math.atan2(gy, gx) / math.pi * _turns).round();
        for (var by = -2; by <= 2; by++) {
          final i = (turn + by) % _turns;
          final away = (x - midX) * cos[i] + (y - midY) * sin[i];
          votes[i * rows + away.round() + reach] +=
              weight * (1 - by.abs() * 0.25);
        }
      }
    }
    final lines = (upright: <_Line>[], level: <_Line>[]);
    final enough = math.min(width, height) * 0.16;
    while (lines.upright.length < _most || lines.level.length < _most) {
      var at = 0;
      for (var i = 1; i < votes.length; i++) {
        if (votes[i] > votes[at]) at = i;
      }
      if (votes[at] < enough) break;
      final (turn, row) = (at ~/ rows, at % rows);
      final line = _fitted(
        _Line(cos[turn], sin[turn], (row - reach).toDouble()),
      );
      if (line.cos.abs() > 0.6 && lines.upright.length < _most) {
        lines.upright.add(line);
      }
      if (line.sin.abs() > 0.6 && lines.level.length < _most) {
        lines.level.add(line);
      }
      // Its neighbors are the same line, seen a little differently.
      for (var by = -4; by <= 4; by++) {
        final i = (turn + by) % _turns;
        // Turned past half way around, it's the same line from its back.
        final flipped = turn + by < 0 || turn + by >= _turns;
        final middle = flipped ? 2 * reach - row : row;
        for (var off = -2; off <= 2; off++) {
          final j = middle + off;
          if (j >= 0 && j < rows) votes[i * rows + j] = 0;
        }
      }
    }
    lines.upright
      ..add(_Line(1, 0, 1 - midX, onEdge: true))
      ..add(_Line(1, 0, midX - 1, onEdge: true));
    lines.level
      ..add(_Line(0, 1, 1 - midY, onEdge: true))
      ..add(_Line(0, 1, midY - 1, onEdge: true));
    return lines;
  }
}
