import 'dart:math' as math;

import 'package:flutter/painting.dart';

/// The dark gray the app's text is in.
const textInk = Color(0xFF1C1C1C);

/// The white of its text in the dark look: a little gray, as pure white
/// glares on dark.
const textWhite = Color(0xFFEDEDED);

const _white = Color(0xFFFFFFFF);
const _nearBlack = Color(0xFF111111);

/// How much [a] and [b] stand apart, from 1 (the same) to 21 (black on
/// white). Text needs 4.5 to read comfortably.
double contrastOf(Color a, Color b) {
  final first = a.computeLuminance();
  final second = b.computeLuminance();
  return (math.max(first, second) + 0.05) / (math.min(first, second) + 0.05);
}

/// White or dark gray, whichever reads better on [background].
Color textOn(Color background) =>
    contrastOf(_white, background) >= contrastOf(textInk, background)
    ? _white
    : textInk;

/// [color], or the nearest shade of it, lighter or darker, that stands out
/// from every one of [fills] by [ratio]. If none does, white or dark gray,
/// whichever comes closer.
Color legible(Color color, List<Color> fills, {double ratio = 4.5}) {
  double worst(Color color) =>
      fills.map((fill) => contrastOf(color, fill)).reduce(math.min);
  if (worst(color) >= ratio) return color;
  final goal = worst(_white) >= worst(_nearBlack) ? _white : _nearBlack;
  for (var mix = 0.1; mix < 0.95; mix += 0.1) {
    final shade = Color.lerp(color, goal, mix)!;
    if (worst(shade) >= ratio) return shade;
  }
  return goal;
}

/// [color] made lighter or darker until its luminance, from 0 (black) to 1
/// (white), is [luminance]. It's still the same color.
Color shadeOf(Color color, double luminance) {
  final hsl = HSLColor.fromColor(color);
  var (low, high) = (0.0, 1.0);
  for (var i = 0; i < 16; i++) {
    final middle = (low + high) / 2;
    final shade = hsl.withLightness(middle).toColor();
    if (shade.computeLuminance() < luminance) {
      low = middle;
    } else {
      high = middle;
    }
  }
  return hsl.withLightness(low).toColor();
}

/// [color] mixed into [background] until its luminance is [luminance], for
/// soft fills in that color. One that can't get there is mixed in by half.
Color softFill(Color color, Color background, double luminance) {
  final isLighter = luminance > background.computeLuminance();
  bool isShort(double mix) {
    final fill = Color.lerp(background, color, mix)!.computeLuminance();
    return isLighter ? fill < luminance : fill > luminance;
  }

  if (isShort(1)) return Color.lerp(background, color, 0.5)!;
  var (low, high) = (0.0, 1.0);
  for (var i = 0; i < 16; i++) {
    final middle = (low + high) / 2;
    if (isShort(middle)) {
      low = middle;
    } else {
      high = middle;
    }
  }
  return Color.lerp(background, color, high)!;
}

/// [color] darkened only as much as it takes to read on [background], so
/// colored text keeps its color without being hard on the eyes.
Color readableShade(Color color, Color background, {double ratio = 4.5}) {
  for (var dark = 0.0; dark <= 1; dark += 0.05) {
    final shade = Color.lerp(color, textInk, dark)!;
    if (contrastOf(shade, background) >= ratio) return shade;
  }
  return textInk;
}
