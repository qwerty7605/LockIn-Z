import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/m4a_packer.dart';
import 'package:path/path.dart' as p;

/// One ADTS frame of AAC LC holding [audio]: mono at 44.1 kHz unless told
/// otherwise.
List<int> _frame(
  List<int> audio, {
  int sampleRateIndex = 4,
  int channels = 1,
  bool checksum = false,
}) {
  final length = (checksum ? 9 : 7) + audio.length;
  return [
    0xFF,
    checksum ? 0xF0 : 0xF1,
    1 << 6 | sampleRateIndex << 2 | channels >> 2,
    (channels & 3) << 6 | length >> 11,
    length >> 3 & 0xFF,
    (length & 7) << 5 | 0x1F,
    0xFC,
    if (checksum) ...[0x12, 0x34],
    ...audio,
  ];
}

List<int> _audio(int seed, int length) => [
  for (var i = 0; i < length; i++) (seed * 31 + i) & 0xFF,
];

/// The content of the box at [path] in [file], after its size and type.
Uint8List _box(Uint8List file, List<String> path) {
  var content = file;
  for (final type in path) {
    final data = ByteData.sublistView(content);
    var at = 0;
    while (true) {
      if (at >= content.length) fail('No $type box in ${path.join('/')}');
      final size = data.getUint32(at);
      if (String.fromCharCodes(content, at + 4, at + 8) == type) {
        content = Uint8List.sublistView(content, at + 8, at + size);
        break;
      }
      at += size;
    }
  }
  return content;
}

const _stbl = ['moov', 'trak', 'mdia', 'minf', 'stbl'];

List<int> _u32s(Uint8List content, int from, int count) => [
  for (var i = 0; i < count; i++)
    ByteData.sublistView(content).getUint32(from + i * 4),
];

void main() {
  group('reading ADTS', () {
    test('finds each frame and the format', () {
      final frames = AacFrames.fromAdts(
        Uint8List.fromList([
          ..._frame(_audio(1, 10)),
          ..._frame(_audio(2, 300)),
          ..._frame(_audio(3, 5)),
        ]),
      )!;

      expect(frames.length, 3);
      expect(frames.frame(1), _audio(2, 300));
      expect(frames.objectType, 2);
      expect(frames.sampleRate, 44100);
      expect(frames.channelConfig, 1);
      expect(frames.duration, const Duration(microseconds: 69659));
    });

    test('reads frames with checksums', () {
      final frames = AacFrames.fromAdts(
        Uint8List.fromList([
          ..._frame(_audio(1, 8), checksum: true, sampleRateIndex: 3),
          ..._frame(_audio(2, 8), checksum: true, sampleRateIndex: 3),
        ]),
      )!;

      expect(frames.length, 2);
      expect(frames.frame(0), _audio(1, 8));
      expect(frames.sampleRate, 48000);
    });

    test('skips junk and a frame cut off at the end', () {
      final cutOff = _frame(_audio(4, 50));
      final frames = AacFrames.fromAdts(
        Uint8List.fromList([
          ..._frame(_audio(1, 10)),
          0x00, 0xFF, 0x13, // Not a frame
          ..._frame(_audio(2, 10)),
          ...cutOff.sublist(0, 30),
        ]),
      )!;

      expect(frames.length, 2);
      expect(frames.frame(1), _audio(2, 10));
    });

    test('skips frames in another format', () {
      final frames = AacFrames.fromAdts(
        Uint8List.fromList([
          ..._frame(_audio(1, 10)),
          ..._frame(_audio(2, 10), channels: 2),
          ..._frame(_audio(3, 10)),
        ]),
      )!;

      expect(frames.length, 2);
      expect(frames.frame(1), _audio(3, 10));
    });

    test('finds nothing without a whole frame', () {
      expect(AacFrames.fromAdts(Uint8List(0)), isNull);
      expect(AacFrames.fromAdts(Uint8List.fromList(_audio(9, 100))), isNull);
      expect(
        AacFrames.fromAdts(
          Uint8List.fromList(_frame(_audio(1, 40)).sublist(0, 20)),
        ),
        isNull,
      );
    });
  });

  group('writing M4A', () {
    // 100 frames: more than two seconds, so the frames fill two chunks
    // and part of a third.
    final sizes = [for (var i = 0; i < 100; i++) 20 + i % 7];
    final frames = AacFrames.fromAdts(
      Uint8List.fromList([
        for (var i = 0; i < sizes.length; i++) ..._frame(_audio(i, sizes[i])),
      ]),
    )!;
    final file = frames.toM4a();

    test('keeps every frame, in order, after the index', () {
      final types = <String>[];
      for (var at = 0; at < file.length;) {
        types.add(String.fromCharCodes(file, at + 4, at + 8));
        at += ByteData.sublistView(file).getUint32(at);
      }
      expect(types, ['ftyp', 'moov', 'mdat']);
      expect(_box(file, ['mdat']), [
        for (var i = 0; i < sizes.length; i++) ..._audio(i, sizes[i]),
      ]);
    });

    test('indexes each frame', () {
      final stsz = _box(file, [..._stbl, 'stsz']);
      expect(_u32s(stsz, 4, 2), [0, 100]);
      expect(_u32s(stsz, 12, 100), sizes);
      // All 1024 samples long.
      expect(_u32s(_box(file, [..._stbl, 'stts']), 4, 3), [1, 100, 1024]);
      // 43 frames to a chunk at 44.1 kHz, so 14 in the last.
      expect(_u32s(_box(file, [..._stbl, 'stsc']), 4, 7), [
        2,
        1, 43, 1, //
        3, 14, 1,
      ]);
    });

    test('points each chunk at its frames', () {
      final stco = _box(file, [..._stbl, 'stco']);
      final audioStart = file.length - sizes.fold(0, (sum, size) => sum + size);
      expect(_u32s(stco, 4, 4), [
        3,
        audioStart,
        audioStart + sizes.take(43).fold(0, (sum, size) => sum + size),
        audioStart + sizes.take(86).fold(0, (sum, size) => sum + size),
      ]);
    });

    test('stores the format and length', () {
      final mdhd = _box(file, ['moov', 'trak', 'mdia', 'mdhd']);
      // Time scale and length, in samples.
      expect(_u32s(mdhd, 12, 2), [44100, 100 * 1024]);
      final mvhd = _box(file, ['moov', 'mvhd']);
      expect(_u32s(mvhd, 12, 2), [1000, 2322]);
      final esds = _box(file, [
        ..._stbl,
        'stsd',
      ]).sublist(8 + 8 + 28); // Entry count, mp4a header, its fields
      expect(String.fromCharCodes(esds, 4, 8), 'esds');
      // AudioSpecificConfig: AAC LC, 44.1 kHz, mono.
      expect(_contains(esds, [0x05, 0x02, 0x12, 0x08]), isTrue);
    });
  });

  group('packing a file', () {
    late Directory directory;

    setUp(() async {
      directory = await Directory.systemTemp.createTemp('m4a_packer_test');
    });

    tearDown(() => directory.delete(recursive: true));

    test('writes the M4A file and returns its length', () async {
      final aac = p.join(directory.path, 'a.aac');
      final m4a = p.join(directory.path, 'a.m4a');
      await File(
        aac,
      ).writeAsBytes([for (var i = 0; i < 43; i++) ..._frame(_audio(i, 12))]);

      final duration = await const M4aPacker().pack(aac, m4a);

      expect(duration, const Duration(microseconds: 998458));
      expect(
        String.fromCharCodes(await File(m4a).openRead(4, 8).first),
        'ftyp',
      );
    });

    test('writes nothing without audio', () async {
      final aac = p.join(directory.path, 'a.aac');
      final m4a = p.join(directory.path, 'a.m4a');

      expect(await const M4aPacker().pack(aac, m4a), isNull);
      await File(aac).writeAsBytes(const []);
      expect(await const M4aPacker().pack(aac, m4a), isNull);
      expect(File(m4a).existsSync(), isFalse);
    });
  });
}

bool _contains(List<int> bytes, List<int> part) {
  for (var at = 0; at + part.length <= bytes.length; at++) {
    var matches = true;
    for (var i = 0; i < part.length && matches; i++) {
      matches = bytes[at + i] == part[i];
    }
    if (matches) return true;
  }
  return false;
}
