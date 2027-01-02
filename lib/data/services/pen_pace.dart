import 'dart:math' as math;

/// How loud writing sounds for how fast the pen goes.
///
/// A tip is silent where it turns and loud between, and that's what makes
/// the scratching sound like writing. How fast people write differs a lot,
/// though, so a line is at its loudest at the speed its writer's lines
/// usually reach: small, careful letters are heard as well as large, hasty
/// ones.
class PenPace {
  /// Slower than this, in logical pixels a second, the pen rests.
  static const resting = 12.0;

  /// The usual top speed stays within these, so drawing a slow line with
  /// care is still quieter than writing.
  static const slowest = 250.0;
  static const fastest = 700.0;

  /// How much of the way each line moves it.
  static const _learns = 0.1;

  double _usual = 450;
  double _top = 0;

  /// The top speed most lines reach.
  double get usual => _usual;

  /// How loud the line being drawn sounds now that the pen goes at [speed],
  /// in logical pixels a second: from 0 to 1.
  double loudnessAt(double speed) {
    _top = math.max(_top, speed);
    final share = (speed - resting) / (_usual - resting);
    return math.pow(share.clamp(0, 1), 1.5).toDouble();
  }

  /// The line is done. What it was like counts for the next ones, unless the
  /// pen hardly moved, as for a dot.
  void endLine() {
    if (_top > slowest / 4) {
      _usual += (_top - _usual) * _learns;
      _usual = _usual.clamp(slowest, fastest);
    }
    _top = 0;
  }
}

/// A hand that writes a short word, to let the user hear a sound as it will
/// be when they write.
abstract final class SampleWord {
  /// When its lines start and end, in milliseconds.
  static const _lines = [(0, 430), (520, 800), (890, 1450)];

  static const length = Duration(milliseconds: 1450);

  /// Letters go up and down about this many times a second.
  static const _ups = 4.5;

  /// How fast the pen goes [since] the word began, from 0 to 1 for its top
  /// speed, or null while it's off the paper.
  static double? speedAt(Duration since) {
    final now = since.inMilliseconds;
    for (final (from, to) in _lines) {
      if (now < from || now >= to) continue;
      final up = math.cos(2 * math.pi * _ups * (now - from) / 1000 + from);
      // It goes on to the right all the while.
      return math.sqrt(0.94 * up * up + 0.06);
    }
    return null;
  }
}
