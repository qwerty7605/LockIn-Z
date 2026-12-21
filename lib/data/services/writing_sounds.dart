import 'dart:math' as math;
import 'dart:typed_data';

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
  final random = _Random(recipe.seed);
  final hiss = [
    _Biquad.highPass(recipe.lowest, sampleRate),
    _Biquad.lowPass(recipe.highest, sampleRate),
    if (recipe.ring case (final at, final gain, final q))
      _Biquad.peak(at, gain, q, sampleRate),
  ];
  final body = _Biquad.lowPass(recipe.bodyHighest, sampleRate);
  final bodyLow = _Biquad.highPass(80, sampleRate);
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
  return _wav([for (final sample in looped) sample * gain], sampleRate);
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

/// A second-order filter, from Robert Bristow-Johnson's "Audio EQ Cookbook".
class _Biquad {
  _Biquad(double b0, double b1, double b2, double a0, double a1, double a2)
    : _b0 = b0 / a0,
      _b1 = b1 / a0,
      _b2 = b2 / a0,
      _a1 = a1 / a0,
      _a2 = a2 / a0;

  factory _Biquad.lowPass(double at, int sampleRate, {double q = 0.7071}) {
    final w = 2 * math.pi * at / sampleRate;
    final alpha = math.sin(w) / (2 * q);
    final cos = math.cos(w);
    return _Biquad(
      (1 - cos) / 2,
      1 - cos,
      (1 - cos) / 2,
      1 + alpha,
      -2 * cos,
      1 - alpha,
    );
  }

  factory _Biquad.highPass(double at, int sampleRate, {double q = 0.7071}) {
    final w = 2 * math.pi * at / sampleRate;
    final alpha = math.sin(w) / (2 * q);
    final cos = math.cos(w);
    return _Biquad(
      (1 + cos) / 2,
      -(1 + cos),
      (1 + cos) / 2,
      1 + alpha,
      -2 * cos,
      1 - alpha,
    );
  }

  factory _Biquad.peak(double at, double gain, double q, int sampleRate) {
    final w = 2 * math.pi * at / sampleRate;
    final alpha = math.sin(w) / (2 * q);
    final cos = math.cos(w);
    final a = math.pow(10, gain / 40).toDouble();
    return _Biquad(
      1 + alpha * a,
      -2 * cos,
      1 - alpha * a,
      1 + alpha / a,
      -2 * cos,
      1 - alpha / a,
    );
  }

  final double _b0, _b1, _b2, _a1, _a2;
  double _x1 = 0, _x2 = 0, _y1 = 0, _y2 = 0;

  double run(double x) {
    final y = _b0 * x + _b1 * _x1 + _b2 * _x2 - _a1 * _y1 - _a2 * _y2;
    _x2 = _x1;
    _x1 = x;
    _y2 = _y1;
    _y1 = y;
    return y;
  }
}

/// Xorshift: quick, and the same numbers on every device for a seed.
class _Random {
  _Random(int seed) : _state = seed == 0 ? 1 : seed;

  int _state;

  int _next() {
    var x = _state;
    x ^= (x << 13) & 0xFFFFFFFF;
    x ^= x >> 17;
    x ^= (x << 5) & 0xFFFFFFFF;
    return _state = x & 0xFFFFFFFF;
  }

  /// From 0 up to, not including, 1.
  double unit() => _next() / 4294967296;

  /// From -1 up to 1.
  double signed() => unit() * 2 - 1;
}

/// [samples], each from -1 to 1, as a mono 16-bit PCM WAV file.
Uint8List _wav(List<double> samples, int sampleRate) {
  final dataSize = samples.length * 2;
  final bytes = ByteData(44 + dataSize);
  void text(int at, String value) {
    for (var i = 0; i < value.length; i++) {
      bytes.setUint8(at + i, value.codeUnitAt(i));
    }
  }

  text(0, 'RIFF');
  bytes.setUint32(4, 36 + dataSize, Endian.little);
  text(8, 'WAVE');
  text(12, 'fmt ');
  bytes
    ..setUint32(16, 16, Endian.little)
    ..setUint16(20, 1, Endian.little) // PCM
    ..setUint16(22, 1, Endian.little) // mono
    ..setUint32(24, sampleRate, Endian.little)
    ..setUint32(28, sampleRate * 2, Endian.little)
    ..setUint16(32, 2, Endian.little)
    ..setUint16(34, 16, Endian.little);
  text(36, 'data');
  bytes.setUint32(40, dataSize, Endian.little);
  for (var i = 0; i < samples.length; i++) {
    final value = (samples[i].clamp(-1.0, 1.0) * 32767).round();
    bytes.setInt16(44 + i * 2, value, Endian.little);
  }
  return bytes.buffer.asUint8List();
}
