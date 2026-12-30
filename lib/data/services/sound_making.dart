import 'dart:math' as math;
import 'dart:typed_data';

// What the app's own sounds are made with: filters, steady random numbers,
// and WAV files.

/// A second-order filter, from Robert Bristow-Johnson's "Audio EQ Cookbook".
class Biquad {
  Biquad(double b0, double b1, double b2, double a0, double a1, double a2)
    : _b0 = b0 / a0,
      _b1 = b1 / a0,
      _b2 = b2 / a0,
      _a1 = a1 / a0,
      _a2 = a2 / a0;

  factory Biquad.lowPass(double at, int sampleRate, {double q = 0.7071}) {
    final w = 2 * math.pi * at / sampleRate;
    final alpha = math.sin(w) / (2 * q);
    final cos = math.cos(w);
    return Biquad(
      (1 - cos) / 2,
      1 - cos,
      (1 - cos) / 2,
      1 + alpha,
      -2 * cos,
      1 - alpha,
    );
  }

  factory Biquad.highPass(double at, int sampleRate, {double q = 0.7071}) {
    final w = 2 * math.pi * at / sampleRate;
    final alpha = math.sin(w) / (2 * q);
    final cos = math.cos(w);
    return Biquad(
      (1 + cos) / 2,
      -(1 + cos),
      (1 + cos) / 2,
      1 + alpha,
      -2 * cos,
      1 - alpha,
    );
  }

  factory Biquad.peak(double at, double gain, double q, int sampleRate) {
    final w = 2 * math.pi * at / sampleRate;
    final alpha = math.sin(w) / (2 * q);
    final cos = math.cos(w);
    final a = math.pow(10, gain / 40).toDouble();
    return Biquad(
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

/// Xorshift: quick, and the same numbers on every device for a seed, so
/// sounds made with it are the same every time.
class SoundRandom {
  SoundRandom(int seed) : _state = seed == 0 ? 1 : seed;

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
Uint8List wavFile(List<double> samples, int sampleRate) {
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
