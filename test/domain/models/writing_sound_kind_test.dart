import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/domain/models/writing_sound_kind.dart';

/// What an MP3 file says of itself: its rate, its channels, and how many
/// samples are left once the codec's own silence is taken off both ends.
({int rate, int channels, int samples}) _read(Uint8List mp3) {
  final data = ByteData.sublistView(mp3);
  // Straight to the sound: no title, maker or other words in the file.
  expect(data.getUint16(0) & 0xFFFE, 0xFFFA, reason: 'an MPEG 1 layer 3 file');
  final rate = const [44100, 48000, 32000][mp3[2] >> 2 & 3];
  final channels = mp3[3] >> 6 == 3 ? 1 : 2;
  final info = 4 + (channels == 1 ? 17 : 32);
  expect(String.fromCharCodes(mp3, info, info + 4), anyOf('Info', 'Xing'));
  final frames = data.getUint32(info + 8);
  // The encoder's name, and 21 bytes on, what it put before and after.
  final lame = info + 120;
  final edges = mp3[lame + 21] << 16 | mp3[lame + 22] << 8 | mp3[lame + 23];
  return (
    rate: rate,
    channels: channels,
    samples: frames * 1152 - (edges >> 12) - (edges & 0xFFF),
  );
}

void main() {
  test('every sound has its recording in the app, and nothing else is', () {
    final files = Directory('assets/writing_sounds').listSync();

    expect(
      {for (final file in files) file.path},
      {for (final kind in WritingSoundKind.values) kind.asset},
    );
  });

  test('each is as long as its loop needs, to the sample', () {
    for (final kind in WritingSoundKind.values) {
      final mp3 = File(kind.asset).readAsBytesSync();
      expect(_read(mp3), (
        rate: 44100,
        channels: 1,
        // The loop of 4 seconds, and a tenth of a second at both ends.
        samples: 4 * 44100 + 2 * 4410,
      ), reason: kind.name);
      // So all of them stay under 1 MB.
      expect(mp3.length, lessThan(72 * 1024), reason: kind.name);
    }
  });

  test('each tool has a sound of its own, and its name', () {
    expect({
      for (final tool in SoundingTool.values) tool.ownSound,
    }, hasLength(SoundingTool.values.length));
    expect(
      [for (final tool in SoundingTool.values) tool.label],
      [
        ...['Ballpoint', 'Fineliner', 'Fountain pen', 'Calligraphy'],
        ...['Pencil', 'Brush pen', 'Marker', 'Highlighter', 'Eraser'],
      ],
    );
  });

  test('all ink that writes sounds; tape and shapes do not', () {
    expect(
      {
        for (final ink in StrokeTool.values)
          if (SoundingTool.of(ink) == null) ink,
      },
      {
        StrokeTool.line,
        StrokeTool.pencilLine,
        StrokeTool.highlighterLine,
        StrokeTool.tape,
        StrokeTool.washi,
      },
    );
    expect(SoundingTool.of(null), isNull);
  });
}
