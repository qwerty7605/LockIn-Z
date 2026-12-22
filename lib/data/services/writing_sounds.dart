import 'dart:math' as math;
import 'dart:typed_data';

import 'sound_making.dart';

/// The sounds writing makes: each tool scratching on paper.
enum WritingSoundKind {
  /// Graphite: grainy and bright, with the paper's tooth in it.
  pencil,

  /// A ballpoint or gel pen: smoother, with a slight whistle.
  pen,

  /// A felt tip, brush pen or highlighter: a soft, breathy hush.
  marker,
}

/// Makes the sound of [kind] on paper: [loopLength] of it that loops with
/// no seam, as a mono 16-bit WAV file. Made here rather than recorded, so
/// it's ours to use, and the same every time.
///
/// Paper sounds like filtered noise whose loudness crackles as the tip
/// catches the paper's fibres, so that's what this makes: white noise,
/// shaped by filters for the tool, made louder in short bursts at random.
Uint8List makeWritingSound(
  WritingSoundKind kind, {
  int sampleRate = 44100,
  Duration loopLength = const Duration(milliseconds: 1600),
}) {
  final recipe = _Recipe.of(kind);
  final length = loopLength.inMicroseconds * sampleRate ~/ 1000000;
  // Made a little longer, so the end can fade into the start.
  final overlap = sampleRate ~/ 10;
  final made = Float64List(length + overlap);
  final random = SoundRandom(recipe.seed);
  final hiss = [
    Biquad.highPass(recipe.lowest, sampleRate),
    Biquad.lowPass(recipe.highest, sampleRate),
    if (recipe.ring case (final at, final gain, final q))
      Biquad.peak(at, gain, q, sampleRate),
  ];
  final body = Biquad.lowPass(recipe.bodyHighest, sampleRate);
  final bodyLow = Biquad.highPass(80, sampleRate);
  final grainFade = math.exp(-1 / (recipe.grainTime * sampleRate));
  final grainChance = recipe.grainsPerSecond / sampleRate;
  var grain = 0.0;
  for (var i = 0; i < made.length; i++) {
    if (random.unit() < grainChance) {
      // How hard the tip catches varies a lot, as fibres do.
      grain += recipe.grainStrength * -math.log(1 - random.unit());
    }
    grain *= grainFade;
    var noise = random.signed();
    for (final filter in hiss) {
      noise = filter.run(noise);
    }
    final low = bodyLow.run(body.run(random.signed()));
    made[i] = noise * (recipe.steady + grain) + recipe.bodyLevel * low;
  }

  // The end fades into the start, so the loop has no seam.
  final looped = Float64List(length);
  for (var i = 0; i < length; i++) {
    if (i < overlap) {
      final t = i / overlap;
      looped[i] = made[i] * math.sqrt(t) + made[length + i] * math.sqrt(1 - t);
    } else {
      looped[i] = made[i];
    }
  }

  var loudest = 0.0;
  for (final sample in looped) {
    loudest = math.max(loudest, sample.abs());
  }
  final gain = loudest == 0 ? 0.0 : recipe.peak / loudest;
  return wavFile([for (final sample in looped) sample * gain], sampleRate);
}

/// How one tool's sound is made.
class _Recipe {
  const _Recipe({
    required this.seed,
    required this.lowest,
    required this.highest,
    required this.steady,
    required this.grainsPerSecond,
    required this.grainTime,
    required this.grainStrength,
    required this.bodyHighest,
    required this.bodyLevel,
    required this.peak,
    this.ring,
  });

  factory _Recipe.of(WritingSoundKind kind) => switch (kind) {
    WritingSoundKind.pencil => const _Recipe(
      seed: 0x5EED1,
      lowest: 900,
      highest: 7500,
      ring: (3500, 4, 1.2),
      steady: 0.25,
      grainsPerSecond: 500,
      grainTime: 0.0012,
      grainStrength: 1.2,
      bodyHighest: 500,
      bodyLevel: 0.15,
      peak: 0.8,
    ),
    WritingSoundKind.pen => const _Recipe(
      seed: 0x5EED2,
      lowest: 1500,
      highest: 6000,
      ring: (2800, 6, 3),
      steady: 0.6,
      grainsPerSecond: 200,
      grainTime: 0.0008,
      grainStrength: 0.6,
      bodyHighest: 400,
      bodyLevel: 0.1,
      peak: 0.7,
    ),
    WritingSoundKind.marker => const _Recipe(
      seed: 0x5EED3,
      lowest: 400,
      highest: 3000,
      steady: 0.85,
      grainsPerSecond: 80,
      grainTime: 0.0025,
      grainStrength: 0.4,
      bodyHighest: 250,
      bodyLevel: 0.25,
      peak: 0.55,
    ),
  };

  final int seed;

  /// The band of the hiss, in hertz.
  final double lowest;
  final double highest;

  /// A ring in the hiss, if any: where, how many decibels, and how narrow.
  final (double, double, double)? ring;

  /// How loud the hiss is between the crackles.
  final double steady;

  /// The crackles: how many a second, how long each takes to fade, in
  /// seconds, and how loud they are on average.
  final double grainsPerSecond;
  final double grainTime;
  final double grainStrength;

  /// The low rumble of the tip and the table, up to [bodyHighest] hertz.
  final double bodyHighest;
  final double bodyLevel;

  /// The loudest the sound gets, of the most a WAV file holds.
  final double peak;
}
