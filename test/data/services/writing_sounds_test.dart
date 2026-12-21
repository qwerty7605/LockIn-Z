import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/writing_sounds.dart';

/// The samples of a mono 16-bit WAV file, from -1 to 1.
List<double> _samples(Uint8List wav) {
  final data = ByteData.sublistView(wav);
  return [
    for (var at = 44; at < wav.length; at += 2)
      data.getInt16(at, Endian.little) / 32768,
  ];
}

/// How many times a second the sound crosses zero: higher for brighter
/// sounds.
double _crossings(List<double> samples) {
  var count = 0;
  for (var i = 1; i < samples.length; i++) {
    if ((samples[i - 1] < 0) != (samples[i] < 0)) count++;
  }
  return count / (samples.length / 44100);
}

void main() {
  test('makes a mono 16-bit WAV file that loops', () {
    final wav = makeWritingSound(WritingSoundKind.pencil);
    final data = ByteData.sublistView(wav);
    String text(int at) => String.fromCharCodes(wav.sublist(at, at + 4));

    expect(text(0), 'RIFF');
    expect(text(8), 'WAVE');
    expect(text(12), 'fmt ');
    expect(data.getUint16(20, Endian.little), 1); // PCM
    expect(data.getUint16(22, Endian.little), 1); // mono
    expect(data.getUint32(24, Endian.little), 44100);
    expect(data.getUint16(34, Endian.little), 16);
    expect(text(36), 'data');
    expect(data.getUint32(40, Endian.little), wav.length - 44);
    // 1.6 seconds.
    expect(_samples(wav), hasLength(70560));
  });

  test('loops without a click', () {
    for (final kind in WritingSoundKind.values) {
      final samples = _samples(makeWritingSound(kind));
      var largestStep = 0.0;
      for (var i = 1; i < samples.length; i++) {
        final step = (samples[i] - samples[i - 1]).abs();
        if (step > largestStep) largestStep = step;
      }
      // From the end back to the start is no bigger a step than any other.
      expect(
        (samples.first - samples.last).abs(),
        lessThanOrEqualTo(largestStep),
        reason: kind.name,
      );
    }
  });

  test("is never too loud, and the same every time", () {
    for (final kind in WritingSoundKind.values) {
      final samples = _samples(makeWritingSound(kind));
      final loudest = samples
          .map((sample) => sample.abs())
          .reduce((a, b) => a > b ? a : b);
      expect(loudest, inInclusiveRange(0.4, 0.81), reason: kind.name);
      expect(makeWritingSound(kind), makeWritingSound(kind));
    }
  });

  test('a pencil sounds brighter than a pen, and a pen than a marker', () {
    final pencil = _crossings(
      _samples(makeWritingSound(WritingSoundKind.pencil)),
    );
    final pen = _crossings(_samples(makeWritingSound(WritingSoundKind.pen)));
    final marker = _crossings(
      _samples(makeWritingSound(WritingSoundKind.marker)),
    );

    expect(pen, lessThan(pencil * 1.2));
    expect(marker, lessThan(pen));
    expect(marker, lessThan(pencil));
  });
}
