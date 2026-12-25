import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/white_paper.dart';

typedef _Color = (int, int, int);

/// A page to draw on, [width] by [height], lit as [light] says: how much of
/// the light reaches a place, given as shares of the width and height.
class _Page {
  _Page(
    this.width,
    this.height, {
    _Color paper = (245, 245, 245),
    this.light = _evenly,
  }) : pixels = Uint8List(width * height * 3) {
    fill(0, 0, width, height, paper);
  }

  static double _evenly(double x, double y) => 1;

  final int width;
  final int height;
  final double Function(double x, double y) light;
  final Uint8List pixels;

  void fill(int left, int top, int right, int bottom, _Color color) {
    final (red, green, blue) = color;
    for (var y = top; y < bottom; y++) {
      for (var x = left; x < right; x++) {
        final share = light(x / width, y / height);
        final at = (y * width + x) * 3;
        pixels[at] = (red * share).round();
        pixels[at + 1] = (green * share).round();
        pixels[at + 2] = (blue * share).round();
      }
    }
  }

  /// Like [fill], tilted: each row starts [slope] further to the right.
  void fillTilted(
    int left,
    int top,
    int right,
    int bottom,
    _Color color, {
    double slope = 0.05,
  }) {
    for (var y = top; y < bottom; y++) {
      final by = ((y - top) * slope).round();
      fill(left + by, y, right + by, y + 1, color);
    }
  }

  /// Rows of short thin strokes, as writing is, from [top] to [bottom].
  void write(int top, int bottom, _Color ink, {int left = 40, int? right}) {
    for (var y = top; y + 12 <= bottom; y += 24) {
      for (var x = left; x + 12 <= (right ?? width - 40); x += 14) {
        fill(x, y, x + 3, y + 12, ink);
        fill(x, y + 5, x + 9, y + 8, ink);
      }
    }
  }

  /// As a camera does: everything goes over into what's beside it.
  void blur() {
    final before = Uint8List.fromList(pixels);
    for (var y = 1; y < height - 1; y++) {
      for (
        var at = (y * width + 1) * 3;
        at < (y * width + width - 1) * 3;
        at++
      ) {
        var sum = 0;
        for (final row in [at - width * 3, at, at + width * 3]) {
          sum += before[row - 3] + before[row] + before[row + 3];
        }
        pixels[at] = sum ~/ 9;
      }
    }
  }

  _Color at(int x, int y) {
    final at = (y * width + x) * 3;
    return (pixels[at], pixels[at + 1], pixels[at + 2]);
  }

  int darkestIn(int left, int top, int right, int bottom) {
    var darkest = 255;
    for (var y = top; y < bottom; y++) {
      for (var x = left; x < right; x++) {
        final (red, green, blue) = at(x, y);
        darkest = [darkest, red, green, blue].reduce(math.min);
      }
    }
    return darkest;
  }
}

void main() {
  test('makes paper white in shadows and lamplight, and keeps ink dark', () {
    final page = _Page(
      500,
      700,
      paper: (245, 235, 205),
      // A hand's shadow with a soft edge, and less light to one side.
      light: (x, y) =>
          (0.6 + 0.4 * x) * (1 - 0.45 / (1 + math.exp((x + y - 0.9) * 30))),
    )..write(100, 600, (30, 30, 35));

    whitenPaper(page.pixels, page.width, page.height);

    expect(page.darkestIn(0, 0, 500, 90), greaterThan(235));
    expect(page.darkestIn(0, 610, 500, 700), greaterThan(235));
    expect(page.darkestIn(0, 0, 35, 700), greaterThan(235));
    // Between the lines too, and ink in the shadow and out of it.
    expect(page.darkestIn(40, 113, 460, 123), greaterThan(235));
    for (final (x, y) in [(41, 105), (447, 585), (41, 585), (447, 105)]) {
      final (red, green, blue) = page.at(x, y);
      expect(math.max(red, math.max(green, blue)), lessThan(60));
    }
  });

  test('keeps the colors of pens, highlighters and pictures', () {
    final page = _Page(500, 700, light: (x, y) => 0.5 + 0.5 * y)
      ..write(60, 160, (25, 45, 150))
      ..write(180, 280, (190, 30, 35))
      ..fill(40, 300, 460, 324, (250, 240, 90))
      ..fill(100, 380, 400, 620, (90, 30, 110));

    whitenPaper(page.pixels, page.width, page.height);

    final (blueRed, _, blueBlue) = page.at(41, 65);
    expect(blueBlue, greaterThan(blueRed + 80));
    final (redRed, _, redBlue) = page.at(41, 185);
    expect(redRed, greaterThan(redBlue + 80));
    final (yellowRed, yellowGreen, yellowBlue) = page.at(200, 312);
    expect(yellowRed, greaterThan(230));
    expect(yellowGreen, greaterThan(220));
    expect(yellowBlue, lessThan(140));
    // The picture is no paper: it's as dark in its middle as at its side.
    final (middleRed, middleGreen, middleBlue) = page.at(250, 500);
    expect(middleGreen, lessThan(60));
    expect(middleRed, greaterThan(middleGreen + 15));
    expect(middleBlue, greaterThan(middleRed));
    final (sideRed, _, _) = page.at(110, 500);
    expect((sideRed - middleRed).abs(), lessThan(40));
  });

  test('keeps a picture that fills most of the page, or goes past it', () {
    const brown = (120, 90, 60);
    for (final (left, bottom) in [(60, 620), (0, 700)]) {
      final page = _Page(500, 700, light: (x, y) => 0.6 + 0.4 * x)
        ..write(40, 100, (30, 30, 30))
        ..fill(left, 130, 440, bottom, brown);

      whitenPaper(page.pixels, page.width, page.height);

      expect(page.at(480, 60).$1, greaterThan(245));
      // Its middle is as brown as its side.
      for (final x in [left + 30, 250, 410]) {
        for (final y in [160, 375, bottom - 30]) {
          final (red, green, blue) = page.at(x, y);
          // Far from any paper it's as dark as the photo has it.
          expect(red, inInclusiveRange(80, 150), reason: 'at $x, $y');
          expect(red, greaterThan(green + 15), reason: 'at $x, $y');
          expect(green, greaterThan(blue + 15), reason: 'at $x, $y');
        }
      }
    }
  });

  test('keeps light writing on all of a page', () {
    // Pencil in a grainy photo.
    final page = _Page(500, 700, light: (x, y) => 0.6 + 0.4 * y)
      ..write(40, 660, (160, 160, 162))
      ..blur()
      ..blur();
    final random = math.Random(8);
    for (var at = 0; at < page.pixels.length; at++) {
      page.pixels[at] = math.min(
        255,
        page.pixels[at] + random.nextInt(25) - 12,
      );
    }

    whitenPaper(page.pixels, page.width, page.height);

    // Half as dark as it was drawn, or more, and white between the lines.
    int brightness(int top, int bottom) {
      var sum = 0;
      for (var y = top; y < bottom; y++) {
        for (var x = 40; x < 460; x++) {
          sum += page.at(x, y).$2;
        }
      }
      return sum ~/ ((bottom - top) * 420);
    }

    for (final y in [40, 328, 616]) {
      expect(brightness(y + 4, y + 9), lessThan(215), reason: 'at $y');
      expect(brightness(y + 16, y + 20), greaterThan(245), reason: 'at $y');
    }
  });

  test('keeps light writing in boxes and dark pictures', () {
    for (final (box, slope) in [
      ((190, 80, 70), 0.0),
      ((85, 85, 87), 0.05),
      ((20, 30, 70), -0.05),
      ((22, 22, 22), 0.05),
    ]) {
      final page = _Page(500, 700, light: (x, y) => 0.7 + 0.3 * x)
        ..write(40, 200, (30, 30, 30))
        ..fillTilted(60, 240, 420, 640, box, slope: slope)
        ..write(270, 620, (245, 245, 245), left: 100, right: 380);

      whitenPaper(page.pixels, page.width, page.height);

      expect(page.at(20, 220).$1, greaterThan(245), reason: '$box');
      for (final y in [270, 438, 606]) {
        final (writing, _, _) = page.at(101, y);
        final (red, green, blue) = page.at(101, y + 17);
        expect(writing, greaterThan(230), reason: '$box at $y');
        // The box has its color: a bit lighter, as if in even light.
        for (final (is_, was) in [
          (red, box.$1),
          (green, box.$2),
          (blue, box.$3),
        ]) {
          expect(is_ - was, inInclusiveRange(-6, 32), reason: '$box at $y');
        }
      }
    }
  });

  test('keeps writing beside a pale box that covers most of a page', () {
    // The box is in the shade, and what's left of the paper in lamplight.
    final page = _Page(500, 700, paper: (245, 228, 200))
      ..fill(120, 0, 500, 700, (150, 172, 194))
      ..write(40, 660, (80, 75, 70));

    whitenPaper(page.pixels, page.width, page.height);

    expect(page.darkestIn(0, 0, 35, 700), greaterThan(240));
    for (final x in [41, 335]) {
      final (red, green, blue) = page.at(x, 333);
      expect(math.max(red, math.max(green, blue)), lessThan(90));
    }
  });

  test("doesn't take a page with dark slides on it for a blackboard", () {
    final page = _Page(500, 700);
    for (final top in [30, 250, 470]) {
      page
        ..fill(30, top, 470, top + 200, (20, 32, 70))
        ..write(top + 20, top + 180, (245, 245, 245), left: 60, right: 440);
    }

    whitenPaper(page.pixels, page.width, page.height);

    expect(page.at(15, 350).$1, greaterThan(245));
    expect(page.at(250, 240).$1, greaterThan(245));
    expect(page.at(45, 350).$1, lessThan(60));
  });

  test('makes paper white past a fold and past the sharp edge of a shadow', () {
    for (final light in <double Function(double, double)>[
      (x, y) => y < 0.5 ? 1 : 0.72,
      (x, y) => x + y < 1.2 ? 0.9 : 0.5,
    ]) {
      final page = _Page(500, 700, light: light)..write(60, 640, (30, 30, 30));

      whitenPaper(page.pixels, page.width, page.height);

      for (final (x, y) in [(20, 30), (480, 30), (20, 680), (480, 680)]) {
        expect(page.at(x, y).$2, greaterThan(240), reason: 'at $x, $y');
      }
      expect(page.at(41, 65).$2, lessThan(60));
      expect(page.at(447, 617).$2, lessThan(60));
    }
  });

  test('leaves no colors in black and white', () {
    final page = _Page(400, 560, paper: (240, 230, 180))
      ..write(60, 200, (190, 30, 35))
      ..fill(100, 300, 300, 480, (40, 90, 200));

    whitenPaper(page.pixels, page.width, page.height, gray: true);

    for (var at = 0; at < page.pixels.length; at += 3) {
      if (page.pixels[at] == page.pixels[at + 1] &&
          page.pixels[at] == page.pixels[at + 2]) {
        continue;
      }
      fail('Pixel ${at ~/ 3} has a color');
    }
    expect(page.darkestIn(0, 0, 400, 50), greaterThan(250));
    final (red, _, _) = page.at(41, 65);
    expect(red, lessThan(130));
  });

  test('makes a blackboard white, with its chalk dark', () {
    final board =
        _Page(700, 400, paper: (34, 66, 50), light: (x, y) => 0.7 + 0.3 * x)
          ..write(60, 200, (225, 228, 220))
          ..write(220, 340, (240, 220, 120));

    whitenPaper(board.pixels, board.width, board.height);

    expect(board.darkestIn(0, 0, 700, 50), greaterThan(245));
    final (red, green, blue) = board.at(41, 65);
    expect(math.max(red, math.max(green, blue)), lessThan(110));
    // Yellow chalk stays yellowish.
    final (yellowRed, _, yellowBlue) = board.at(41, 225);
    expect(yellowRed, greaterThan(yellowBlue + 60));
  });

  test("doesn't take a page in the dark for a blackboard", () {
    final page = _Page(500, 700, light: (x, y) => 0.25)
      ..write(60, 640, (30, 30, 35));

    whitenPaper(page.pixels, page.width, page.height);

    expect(page.darkestIn(0, 0, 500, 50), greaterThan(245));
    final (red, _, _) = page.at(41, 65);
    expect(red, lessThan(80));
  });

  test('takes out bits of the desk along the edges, but not lines and '
      'pictures that go on to them', () {
    final page = _Page(800, 1000)
      ..write(200, 400, (30, 30, 35))
      // A sliver of the desk on the left, wider toward the bottom.
      ..fill(0, 500, 4, 1000, (70, 50, 40))
      ..fill(0, 750, 8, 1000, (70, 50, 40))
      ..fill(0, 600, 800, 603, (40, 60, 140))
      ..fill(500, 700, 800, 900, (60, 90, 40));

    whitenPaper(page.pixels, page.width, page.height);

    expect(page.darkestIn(0, 504, 8, 596), greaterThan(250));
    expect(page.darkestIn(0, 760, 8, 1000), greaterThan(250));
    final (lineRed, _, lineBlue) = page.at(0, 601);
    expect(lineRed, lessThan(120));
    expect(lineBlue, greaterThan(lineRed));
    final (_, pictureGreen, pictureBlue) = page.at(799, 800);
    expect(pictureBlue, lessThan(120));
    expect(pictureGreen, greaterThan(pictureBlue));
  });

  test('takes any picture, whatever is in it', () {
    final random = math.Random(4);
    for (final (width, height) in [
      (1, 1),
      (3, 400),
      (47, 47),
      (48, 48),
      (49, 1200),
      (1200, 50),
      (48, 6000),
      (301, 299),
    ]) {
      final count = width * height * 3;
      for (final pixels in [
        Uint8List(count),
        Uint8List(count)..fillRange(0, count, 255),
        Uint8List(count)..fillRange(0, count, 1),
        Uint8List.fromList([
          for (var i = 0; i < count; i++) random.nextInt(256),
        ]),
        Uint8List.fromList([
          for (var i = 0; i < count; i++) i ~/ 3 % width < width ~/ 2 ? 0 : 255,
        ]),
        Uint8List.fromList([
          for (var i = 0; i < count; i++) i % 3 == 0 ? 255 : 0,
        ]),
      ]) {
        for (final gray in [false, true]) {
          whitenPaper(Uint8List.fromList(pixels), width, height, gray: gray);
        }
      }
    }
  });
}
