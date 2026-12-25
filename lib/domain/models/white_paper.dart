import 'dart:math' as math;
import 'dart:typed_data';

/// Makes the paper in a picture of a page white, as a scanner does: takes out
/// shadows, lamplight and the paper's own color, and keeps what's printed,
/// written and drawn on it in its colors, or without them if [gray]. A
/// blackboard becomes white paper with dark writing.
///
/// [pixels] are the page's, seen straight on, in RGB, row by row: [width] by
/// [height]. They're changed in place.
///
/// How bright the paper would be is worked out everywhere from the paper
/// around it, and each pixel becomes the share of that it has.
void whitenPaper(Uint8List pixels, int width, int height, {bool gray = false}) {
  if (width < _leastSide || height < _leastSide) return;
  var writing = _Writing.of(pixels, width, height);
  if (writing.isBlackboard) {
    _swapLightAndDark(pixels);
    writing = _Writing.of(pixels, width, height);
  }
  final paper = _Paper.of(pixels, width, height, writing);
  paper.takeOut(pixels, gray: gray);
  _cleanEdges(pixels, width, height);
}

/// Pictures smaller than this have no paper to tell from ink.
const _leastSide = 48;

/// How bright a color looks, of 256.
int _brightness(int red, int green, int blue) =>
    (red * 77 + green * 150 + blue * 29) >> 8;

/// What's written where in a picture, told block by block.
class _Writing {
  _Writing.of(Uint8List pixels, int width, int height)
    : _block = math.min(
        math.max(8, math.max(width, height) ~/ 40),
        math.min(width, height),
      ) {
    _columns = width ~/ _block;
    _rows = height ~/ _block;
    final step = math.max(1, _block ~/ 12);
    final counts = Int32List(256);
    for (var top = 0; top + _block <= height; top += _block) {
      for (var left = 0; left + _block <= width; left += _block) {
        counts.fillRange(0, 256, 0);
        var seen = 0;
        for (var y = top; y < top + _block; y += step) {
          final end = (y * width + left + _block) * 3;
          for (var at = (y * width + left) * 3; at < end; at += step * 3) {
            counts[_brightness(pixels[at], pixels[at + 1], pixels[at + 2])]++;
            seen++;
          }
        }
        final middle = _placeIn(counts, seen * 0.5);
        final above = _placeIn(counts, seen * 0.97) - middle;
        final below = middle - _placeIn(counts, seen * 0.03);
        _middles.add(middle);
        _kinds.add(
          math.max(above, below) < 24
              ? 0
              : below > above * 2
              ? 1
              : above > below * 2
              ? -1
              : 0,
        );
      }
    }
  }

  /// The side of a block, in pixels.
  final int _block;
  late final int _columns;
  late final int _rows;

  /// How bright most of each block is.
  final _middles = <int>[];

  /// For each block, 1 if there's something darker on it, as ink on paper
  /// is, -1 if there's something lighter on it, and 0 if neither.
  final _kinds = <int>[];

  int _blockAt(int x, int y) =>
      math.min(y ~/ _block, _rows - 1) * _columns +
      math.min(x ~/ _block, _columns - 1);

  /// What [_kinds] says of the block with the pixel at [x], [y].
  int at(int x, int y) => _kinds[_blockAt(x, y)];

  /// How bright most of that block is.
  int middleAt(int x, int y) => _middles[_blockAt(x, y)];

  /// Whether the picture is of a blackboard, or of a dark slide: dark all
  /// over, and what's on it is lighter than what's around it.
  bool get isBlackboard {
    final middle = ([..._middles]..sort())[_middles.length ~/ 2];
    if (middle >= 115) return false;
    // Dark slides printed on paper have the paper around them.
    final bright = _middles.where((it) => it > math.max(130, middle * 2));
    if (bright.length > _middles.length * 0.08) return false;
    final light = _kinds.where((it) => it < 0).length;
    final dark = _kinds.where((it) => it > 0).length;
    return light > dark * 3 && light > _kinds.length * 0.03;
  }
}

/// The value below which [least] of what [counts] counts are.
int _placeIn(Int32List counts, double least) {
  var (value, sum) = (0, counts[0]);
  while (sum < least && value < counts.length - 1) {
    sum += counts[++value];
  }
  return value;
}

/// Makes what's light dark and what's dark light, in the same colors.
void _swapLightAndDark(Uint8List pixels) {
  for (var at = 0; at < pixels.length; at += 3) {
    final (red, green, blue) = (pixels[at], pixels[at + 1], pixels[at + 2]);
    final most = math.max(red, math.max(green, blue));
    final least = math.min(red, math.min(green, blue));
    final change = 255 - most - least;
    pixels[at] = red + change;
    pixels[at + 1] = green + change;
    pixels[at + 2] = blue + change;
  }
}

/// Takes out what's left of the desk along the edges, where the corners
/// aren't exactly on the page's: dark from the edge on, but not for long.
/// Pictures and lines that go on to the edge stay.
void _cleanEdges(Uint8List pixels, int width, int height) {
  final reach = math.min(
    math.max(4, math.max(width, height) ~/ 80),
    math.min(width, height) ~/ 8,
  );
  void clean(int from, int next) {
    var at = from;
    for (var i = 0; i < reach; i++, at += next) {
      final least = math.min(
        pixels[at],
        math.min(pixels[at + 1], pixels[at + 2]),
      );
      if (least < 236) continue;
      for (var j = 0, to = from; j < i; j++, to += next) {
        pixels.fillRange(to, to + 3, 255);
      }
      return;
    }
  }

  final line = width * 3;
  for (var y = 0; y < height; y++) {
    clean(y * line, 3);
    clean(y * line + line - 3, -3);
  }
  for (var x = 0; x < width; x++) {
    clean(x * 3, line);
    clean((height - 1) * line + x * 3, -line);
  }
}

/// Cells beside one another without a jump in color between them.
class _Area {
  final cells = <int>[];

  /// How much they have of the color they have least of, on the whole. White
  /// has more of it than anything else in the same light.
  double white = 0;

  /// The sides of the page they reach, a bit for each.
  int sides = 0;

  /// How many have something darker written on them, and how many something
  /// lighter.
  int dark = 0;
  int light = 0;
}

/// The paper's color all over a picture, if nothing was on it: one color for
/// each cell of a grid, in between for the pixels in between.
class _Paper {
  _Paper._(this.width, this.height, this.cell)
    : columns = (width / cell).ceil(),
      rows = (height / cell).ceil();

  factory _Paper.of(Uint8List pixels, int width, int height, _Writing writing) {
    final paper = _Paper._(
      width,
      height,
      math.max(4, (math.max(width, height) / _cells).round()),
    );
    paper
      .._look(pixels, writing)
      .._closeOverWriting()
      .._fillOverPictures()
      .._soften();
    return paper;
  }

  /// How many cells the longer side has: each is about as big as a letter.
  static const _cells = 150;

  /// How far from paper writing is told from pictures, in cells: anything
  /// thinner than twice this is on the paper.
  static const _writing = 3;

  final int width;
  final int height;

  /// The side of a cell, in pixels.
  final int cell;
  final int columns;
  final int rows;

  int get _count => columns * rows;

  /// The four cells beside each, one after another; at the edges, the cell
  /// itself instead of those that aren't there.
  late final Int32List _near = () {
    final near = Int32List(_count * 4);
    for (var i = 0, to = 0; i < _count; i++) {
      final column = i % columns;
      near[to++] = column > 0 ? i - 1 : i;
      near[to++] = column < columns - 1 ? i + 1 : i;
      near[to++] = i >= columns ? i - columns : i;
      near[to++] = i < _count - columns ? i + columns : i;
    }
    return near;
  }();

  /// The red, green and blue of each cell's paper.
  late final List<Float32List> _colors = [
    for (var i = 0; i < 3; i++) Float32List(_count),
  ];

  /// For each cell, 1 if there's something darker on it, -1 if there's
  /// something lighter on it, and 0 if neither.
  late final List<int> _writtenOn;

  /// Takes what's bright in each cell as its paper, so writing in it doesn't
  /// count: all that's nearly as bright as the cell's brightest quarter. What
  /// has light writing on it is as dark as most of it.
  void _look(Uint8List pixels, _Writing writing) {
    _writtenOn = [
      for (var i = 0; i < _count; i++)
        writing.at(i % columns * cell, i ~/ columns * cell),
    ];
    final step = math.max(1, cell ~/ 8);
    final counts = Int32List(256);
    for (var row = 0; row < rows; row++) {
      final top = row * cell;
      final bottom = math.min(height, top + cell);
      for (var column = 0; column < columns; column++) {
        final left = column * cell;
        final right = math.min(width, left + cell);
        counts.fillRange(0, 256, 0);
        var seen = 0;
        for (var y = top; y < bottom; y += step) {
          final end = (y * width + right) * 3;
          for (var at = (y * width + left) * 3; at < end; at += step * 3) {
            counts[_brightness(pixels[at], pixels[at + 1], pixels[at + 2])]++;
            seen++;
          }
        }
        var least = 255;
        for (var bright = counts[255]; bright * 4 < seen;) {
          bright += counts[--least];
        }
        var (darkest, brightest) = (least * 55 ~/ 64, 255);
        if (_writtenOn[row * columns + column] < 0) {
          final middle = writing.middleAt(left, top);
          final (dark, light) = (middle * 55 ~/ 64, middle * 80 ~/ 64 + 4);
          if (counts.take(light + 1).skip(dark).any((it) => it > 0)) {
            (darkest, brightest) = (dark, light);
          }
        }
        final sums = [0, 0, 0];
        final squares = [0, 0, 0];
        var count = 0;
        for (var y = top; y < bottom; y += step) {
          final end = (y * width + right) * 3;
          for (var at = (y * width + left) * 3; at < end; at += step * 3) {
            final (red, green, blue) = (
              pixels[at],
              pixels[at + 1],
              pixels[at + 2],
            );
            final bright = _brightness(red, green, blue);
            if (bright < darkest || bright > brightest) continue;
            sums[0] += red;
            sums[1] += green;
            sums[2] += blue;
            squares[0] += red * red;
            squares[1] += green * green;
            squares[2] += blue * blue;
            count++;
          }
        }
        final to = row * columns + column;
        for (final (i, color) in _colors.indexed) {
          final mean = sums[i] / count;
          final spread = math.sqrt(
            math.max(0, squares[i] / count - mean * mean),
          );
          // Photos taken in the dark are grainy, and the grain goes too.
          color[to] = math.max(1, mean - spread * _grain);
        }
      }
    }
  }

  /// How much of the paper's grain counts as paper: this many times how far
  /// its pixels are from the mean, on the whole.
  static const _grain = 1.3;

  /// Takes writing and lines out: what's darker than the paper on both sides
  /// of it becomes like it. Shadows, which are wider, stay.
  void _closeOverWriting() {
    for (final color in _colors) {
      _extreme(color, _writing, largest: true);
      _extreme(color, _writing, largest: false);
    }
  }

  /// Gives each cell of [values] the largest or smallest within [reach]
  /// cells of it, up, down and to the sides.
  void _extreme(Float32List values, int reach, {required bool largest}) {
    void along(int lines, int length, int nextLine, int next) {
      final line = Float32List(length);
      for (var i = 0; i < lines; i++) {
        final start = i * nextLine;
        for (var j = 0; j < length; j++) {
          line[j] = values[start + j * next];
        }
        for (var j = 0; j < length; j++) {
          var best = line[j];
          final last = math.min(length - 1, j + reach);
          for (var k = math.max(0, j - reach); k <= last; k++) {
            if (largest ? line[k] > best : line[k] < best) best = line[k];
          }
          values[start + j * next] = best;
        }
      }
    }

    along(rows, columns, columns, 1);
    along(columns, rows, 1, columns);
  }

  /// Which cells are paper, instead of a picture or a box.
  late final Uint8List _isPaper = Uint8List(_count);

  /// Finds the cells with a picture or a colored box in them, and gives them
  /// the color the paper would have there, so what's in them stays as it is.
  void _fillOverPictures() {
    final own = [for (final color in _colors) Float32List.fromList(color)];
    final areas = _areas(own);
    final whitest = areas.map((it) => it.white).reduce(math.max);
    double weight(_Area area) =>
        area.cells.length * math.pow(area.white / whitest, 3).toDouble();
    // Most of the paper is in one piece: big, and whiter than what's on it.
    final main = areas.reduce((a, b) => weight(a) >= weight(b) ? a : b);
    for (final i in main.cells) {
      _isPaper[i] = 1;
    }
    _fill(Uint8List.fromList(_isPaper));
    for (final area in areas) {
      if (area == main || !_isPaperToo(area, own)) continue;
      for (final i in area.cells) {
        _isPaper[i] = 1;
      }
    }
    _joinPaper(own);
    _growPictures(_isPaper);
    if (!_isPaper.contains(1)) _isPaper.fillRange(0, _count, 1);
    for (final (c, color) in _colors.indexed) {
      color.setAll(0, own[c]);
    }
    _fill(Uint8List.fromList(_isPaper));
  }

  /// Paper differs less than this in color from the paper around it: a share
  /// of how much red or blue it has.
  static const _otherColor = 0.13;

  /// Whether [area] is paper past a fold or the sharp edge of a shadow.
  /// [_colors] are what the paper would be there, and [own] what's there.
  bool _isPaperToo(_Area area, List<Float32List> own) {
    final sums = [0.0, 0.0, 0.0];
    for (final i in area.cells) {
      for (var c = 0; c < 3; c++) {
        sums[c] += own[c][i] / _colors[c][i];
      }
    }
    final [red, green, blue] = [
      for (final sum in sums) sum / area.cells.length,
    ];
    final share = (red * 77 + green * 150 + blue * 29) / 256;
    final tint = math.max((red / share - 1).abs(), (blue / share - 1).abs());
    if (area.light > area.dark) return false;
    // Beside a big pale box, the paper itself is brighter in every color.
    if (share > 1.05 && math.min(red, blue) > 0.9) return true;
    if (tint > _otherColor || share < 0.36) return false;
    // Past a fold or a shadow it reaches two sides of the page, and a gray box
    // or picture seldom does.
    return share > 0.87 ||
        area.cells.length > _count * 0.04 && area.sides & (area.sides - 1) != 0;
  }

  /// Parts the page where its brightness or color jumps, as at the edges of
  /// pictures and boxes. Light changes slowly, also into a soft shadow.
  List<_Area> _areas(List<Float32List> own) {
    final [reds, greens, blues] = own;
    // How much red and blue there is around each cell for its green, as the
    // light has it: worked out from the cells on the way to it.
    final (redLight, blueLight) = (Float32List(_count), Float32List(_count));
    // How much less there is of the color that changes most, as a share.
    double change(int from, int to) {
      var most = 0.0;
      for (final color in own) {
        final (a, b) = (color[from], color[to]);
        most = math.max(most, (a - b).abs() / math.max(a, b));
      }
      return most;
    }

    // Whether it gets darker or lighter from cell to cell here, as at the
    // edge of a shadow. At the edge of a box it does so at once.
    bool isOnSlope(int from, int to) {
      final way = to - from;
      final (before, after) = (from - way, to + way);
      if (before < 0 || after < 0 || before >= _count || after >= _count) {
        return false;
      }
      return own.every((color) {
        final step = (color[to] - color[from]) * 0.35;
        return (color[from] - color[before]) / step >= 1 &&
            (color[after] - color[to]) / step >= 1;
      });
    }

    bool goesOn(int from, int to) {
      final red = reds[to] / greens[to] / redLight[from];
      final blue = blues[to] / greens[to] / blueLight[from];
      if ((red - 1).abs() > _otherColor || (blue - 1).abs() > _otherColor) {
        return false;
      }
      final much = change(from, to);
      return much < 0.1 ||
          much < 0.3 &&
              _writtenOn[from] >= 0 &&
              _writtenOn[to] >= 0 &&
              isOnSlope(from, to);
    }

    // Along the edge of a tilted box, cells have less and less of it in them.
    // Nothing goes on from those, or it would end up in the box.
    bool isAtStep(int i) {
      for (var k = i * 4; k < i * 4 + 4; k++) {
        if (change(i, _near[k]) > 0.13 && !isOnSlope(i, _near[k])) return true;
      }
      return false;
    }

    final seen = Uint8List(_count);
    final areas = <_Area>[];
    for (var first = 0; first < _count; first++) {
      if (seen[first] == 1) continue;
      seen[first] = 1;
      redLight[first] = reds[first] / greens[first];
      blueLight[first] = blues[first] / greens[first];
      final area = _Area();
      final cells = area.cells..add(first);
      for (var next = 0; next < cells.length; next++) {
        final i = cells[next];
        area.white += math.min(reds[i], math.min(greens[i], blues[i]));
        final (column, row) = (i % columns, i ~/ columns);
        if (column == 0) area.sides |= 1;
        if (row == 0) area.sides |= 2;
        if (column == columns - 1) area.sides |= 4;
        if (row == rows - 1) area.sides |= 8;
        if (_writtenOn[i] > 0) area.dark++;
        if (_writtenOn[i] < 0) area.light++;
        if (isAtStep(i)) continue;
        for (var k = i * 4; k < i * 4 + 4; k++) {
          final near = _near[k];
          if (seen[near] == 1 || !goesOn(i, near)) continue;
          seen[near] = 1;
          redLight[near] = redLight[i] * 0.9 + reds[near] / greens[near] * 0.1;
          blueLight[near] =
              blueLight[i] * 0.9 + blues[near] / greens[near] * 0.1;
          cells.add(near);
        }
      }
      area.white /= cells.length;
      areas.add(area);
    }
    return areas;
  }

  /// Takes what's between paper on both sides for paper, as the edge of a
  /// shadow is, if it has the paper's color.
  void _joinPaper(List<Float32List> own) {
    final before = Uint8List.fromList(_isPaper);
    bool isNear(int i, int way, int most) {
      for (var k = 1; k <= math.min(most, 3); k++) {
        if (before[i + way * k] == 1) return true;
      }
      return false;
    }

    for (var i = 0; i < _count; i++) {
      if (before[i] == 1) continue;
      final (column, row) = (i % columns, i ~/ columns);
      if (isNear(i, -1, column) && isNear(i, 1, columns - 1 - column) ||
          isNear(i, -columns, row) && isNear(i, columns, rows - 1 - row)) {
        final green = own[1][i] / _colors[1][i];
        final red = own[0][i] / _colors[0][i] / green;
        final blue = own[2][i] / _colors[2][i] / green;
        if ((red - 1).abs() < _otherColor && (blue - 1).abs() < _otherColor) {
          _isPaper[i] = 1;
        }
      }
    }
  }

  /// Cells beside a picture have some of it in them, so they go too.
  void _growPictures(Uint8List isPaper) {
    final before = Uint8List.fromList(isPaper);
    for (var row = 0; row < rows; row++) {
      for (var column = 0; column < columns; column++) {
        if (before[row * columns + column] == 1) continue;
        for (var y = math.max(0, row - 1); y <= row + 1 && y < rows; y++) {
          for (
            var x = math.max(0, column - 1);
            x <= column + 1 && x < columns;
            x++
          ) {
            isPaper[y * columns + x] = 0;
          }
        }
      }
    }
  }

  /// Gives every cell that isn't [known] the colors around it, from the edge
  /// of each gap inward.
  void _fill(Uint8List known) {
    final [reds, greens, blues] = _colors;
    final filled = [
      for (var i = 0; i < _count; i++)
        if (known[i] == 0) i,
    ];
    for (var left = filled; left.isNotEmpty;) {
      final (now, later) = (<int>[], <int>[]);
      for (final i in left) {
        var (red, green, blue, count) = (0.0, 0.0, 0.0, 0);
        for (var k = i * 4; k < i * 4 + 4; k++) {
          final near = _near[k];
          if (known[near] == 0) continue;
          red += reds[near];
          green += greens[near];
          blue += blues[near];
          count++;
        }
        if (count == 0) {
          later.add(i);
          continue;
        }
        now.add(i);
        reds[i] = red / count;
        greens[i] = green / count;
        blues[i] = blue / count;
      }
      for (final i in now) {
        known[i] = 1;
      }
      left = later;
    }
    // The sides meet without a seam.
    for (var times = 0; times < 12; times++) {
      for (final color in _colors) {
        for (final i in filled) {
          color[i] = (color[i] + _sumNear(color, i)) / 5;
        }
      }
    }
  }

  void _soften() {
    for (final color in _colors) {
      final before = Float32List.fromList(color);
      for (var i = 0; i < _count; i++) {
        color[i] = (before[i] * 4 + _sumNear(before, i)) / 8;
      }
    }
  }

  /// What the four cells beside cell [i] have of [color] together.
  double _sumNear(Float32List color, int i) =>
      color[_near[i * 4]] +
      color[_near[i * 4 + 1]] +
      color[_near[i * 4 + 2]] +
      color[_near[i * 4 + 3]];

  /// How finely shares of the paper's brightness are told apart: this is a
  /// share of one.
  static const _one = 1024;
  static const _shares = 1536;

  /// What each share of the paper's brightness becomes, from 0 to 255: what's
  /// as bright as most of the paper is white, on paper and in pictures. On
  /// paper the darkest ink becomes black, and pictures stay as they are.
  ({Uint8List paper, Uint8List pictures}) _curves(
    Uint8List pixels, {
    required bool gray,
  }) {
    final counts = Int32List(_shares);
    // How much the pixels have of the color they have least of.
    final leasts = Int32List(_shares);
    final row = Uint16List(width * 3);
    const step = 3;
    for (var y = 0; y < height; y += step) {
      _sharesIn(pixels, y, row);
      final cells = y ~/ cell * columns;
      for (var x = 0; x < width; x += step) {
        if (_isPaper[cells + x ~/ cell] == 0) continue;
        final at = x * 3;
        final (red, green, blue) = (row[at], row[at + 1], row[at + 2]);
        counts[_brightness(red, green, blue)]++;
        leasts[math.min(red, math.min(green, blue))]++;
      }
    }
    // The paper's own share, with the most pixels.
    final smooth = Float64List(_shares);
    for (var i = 0; i < _shares; i++) {
      var sum = 0;
      for (var j = math.max(0, i - 8); j <= i + 8 && j < _shares; j++) {
        sum += counts[j];
      }
      smooth[i] = sum / 17;
    }
    var most = _one ~/ 2;
    for (var i = _one ~/ 2; i < _shares; i++) {
      if (smooth[i] > smooth[most]) most = i;
    }
    // Some of the paper is brighter than that, and as much is darker. What's
    // darker still is writing, also if it's light: that isn't to go.
    var brighter = most;
    while (brighter < _shares - 1 && smooth[brighter] > smooth[most] * 0.04) {
      brighter++;
    }
    final white = math
        .min(most - (brighter - most) * 1.1, _one * 0.94)
        .clamp(_one * 0.7, _one * 0.94);
    // Black from the darkest color of the writing. So pencil gets darker, and
    // colored ink keeps its color.
    var ink = 0;
    for (var i = 0; i < white; i++) {
      ink += leasts[i];
    }
    var (black, darker) = (0, 0);
    while (black < _one * 0.6 && darker < ink * 0.05) {
      darker += leasts[black++];
    }
    Uint8List curve(int black, double power) => Uint8List.fromList([
      for (var i = 0; i < _shares; i++)
        (255 * math.pow(((i - black) / (white - black)).clamp(0.0, 1.0), power))
            .round(),
    ]);
    return (paper: curve(black, gray ? 1.8 : 1.5), pictures: curve(0, 1));
  }

  /// Makes each of [pixels] the share of the paper's brightness it has.
  void takeOut(Uint8List pixels, {required bool gray}) {
    final curves = _curves(pixels, gray: gray);
    final row = Uint16List(width * 3);
    for (var y = 0; y < height; y++) {
      _sharesIn(pixels, y, row);
      final start = y * width * 3;
      final cells = y ~/ cell * columns;
      for (var column = 0; column < columns; column++) {
        final curve = _isPaper[cells + column] == 1
            ? curves.paper
            : curves.pictures;
        final end = math.min(width, (column + 1) * cell) * 3;
        for (var at = column * cell * 3; at < end; at += 3) {
          var (red, green, blue) = (row[at], row[at + 1], row[at + 2]);
          if (gray) red = green = blue = _brightness(red, green, blue);
          pixels[start + at] = curve[red];
          pixels[start + at + 1] = curve[green];
          pixels[start + at + 2] = curve[blue];
        }
      }
    }
  }

  /// How many shares each step of a cell's red, green and blue is, times
  /// 65536, one after another.
  late final Int32List _scales = Int32List.fromList([
    for (var i = 0; i < _count; i++)
      for (final color in _colors) (_one * 65536 / color[i]).round(),
  ]);

  /// Fills [row] with the shares of the paper's red, green and blue that the
  /// pixels in row [y] have.
  void _sharesIn(Uint8List pixels, int y, Uint16List row) {
    // The scales on this row, at each cell's middle.
    final place = ((y + 0.5) / cell - 0.5).clamp(0.0, rows - 1.0);
    final top = place.toInt();
    final down = ((place - top) * 256).round();
    final above = top * columns * 3;
    final below = math.min(top + 1, rows - 1) * columns * 3;
    final here = Int32List(columns * 3);
    for (var i = 0; i < here.length; i++) {
      here[i] =
          (_scales[above + i] * (256 - down) + _scales[below + i] * down) >> 8;
    }
    // From each cell's middle to the next, they change by the same amount
    // with each pixel. They're counted in 256ths, not to round them off.
    final from = y * width * 3;
    var at = 0;
    for (var column = -1; column < columns && at < row.length; column++) {
      final end = math.min(
        row.length,
        column == columns - 1
            ? row.length
            : (column * cell + cell + cell ~/ 2) * 3,
      );
      final left = math.max(column, 0) * 3;
      final right = math.min(column + 1, columns - 1) * 3;
      var red = here[left] << 8;
      var green = here[left + 1] << 8;
      var blue = here[left + 2] << 8;
      final redStep = ((here[right] << 8) - red) ~/ cell;
      final greenStep = ((here[right + 1] << 8) - green) ~/ cell;
      final blueStep = ((here[right + 2] << 8) - blue) ~/ cell;
      while (at < end) {
        row[at] = math.min((pixels[from + at] * (red >> 8)) >> 16, _shares - 1);
        row[at + 1] = math.min(
          (pixels[from + at + 1] * (green >> 8)) >> 16,
          _shares - 1,
        );
        row[at + 2] = math.min(
          (pixels[from + at + 2] * (blue >> 8)) >> 16,
          _shares - 1,
        );
        at += 3;
        red += redStep;
        green += greenStep;
        blue += blueStep;
      }
    }
  }
}
