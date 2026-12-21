import 'dart:math' as math;
import 'dart:ui';

/// The dark gray the app's text is in.
const textInk = Color(0xFF1F1A22);

const _white = Color(0xFFFFFFFF);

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

/// [color] darkened only as much as it takes to read on [background], so
/// colored text keeps its color without being hard on the eyes.
Color readableShade(Color color, Color background, {double ratio = 4.5}) {
  for (var dark = 0.0; dark <= 1; dark += 0.05) {
    final shade = Color.lerp(color, textInk, dark)!;
    if (contrastOf(shade, background) >= ratio) return shade;
  }
  return textInk;
}
