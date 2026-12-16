import 'dart:io';
import 'dart:isolate';
import 'dart:math';
import 'dart:typed_data';

/// Repacks recordings as M4A files.
///
/// Recordings are written as AAC frames with ADTS headers, which stay
/// playable if recording is cut off, but players can only estimate where a
/// moment is in them. M4A files index every frame, so players seek them
/// exactly.
class M4aPacker {
  const M4aPacker();

  /// Writes the audio in the ADTS file at [aacPath] as an M4A file at
  /// [m4aPath], and returns how long it is. Returns null, writing nothing,
  /// if [aacPath] is missing or holds no whole frame.
  Future<Duration?> pack(String aacPath, String m4aPath) =>
      Isolate.run(() => packM4a(aacPath, m4aPath));
}

/// [M4aPacker.pack], done synchronously.
Duration? packM4a(String aacPath, String m4aPath) {
  final source = File(aacPath);
  if (!source.existsSync()) return null;
  final frames = AacFrames.fromAdts(source.readAsBytesSync());
  if (frames == null) return null;
  File(m4aPath).writeAsBytesSync(frames.toM4a(), flush: true);
  return frames.duration;
}

/// AAC audio as its frames, each [samplesPerFrame] samples long.
class AacFrames {
  AacFrames._(
    this._source,
    this._starts,
    this._sizes, {
    required this.objectType,
    required this.sampleRateIndex,
    required this.channelConfig,
  });

  static const samplesPerFrame = 1024;

  /// Sample rates, by the index ADTS headers and M4A files store.
  static const sampleRates = [
    96000, 88200, 64000, 48000, 44100, 32000, 24000, //
    22050, 16000, 12000, 11025, 8000, 7350,
  ];

  /// Reads the frames of an ADTS stream: AAC as recorders stream it, each
  /// frame behind a 7- or 9-byte header. Skips bytes that aren't part of a
  /// frame, and a last frame that was cut off. Returns null if there are no
  /// frames.
  static AacFrames? fromAdts(Uint8List bytes) {
    final starts = <int>[];
    final sizes = <int>[];
    _AdtsHeader? first;
    var at = 0;
    while (at + _AdtsHeader.minLength <= bytes.length) {
      final header = _AdtsHeader.read(bytes, at);
      if (header == null || (first != null && !header.sameFormatAs(first))) {
        // Not a frame: look for the next one.
        at++;
        continue;
      }
      final end = at + header.frameLength;
      if (end > bytes.length) break;
      first ??= header;
      starts.add(at + header.length);
      sizes.add(header.frameLength - header.length);
      at = end;
    }
    if (first == null) return null;
    return AacFrames._(
      bytes,
      Uint32List.fromList(starts),
      Uint32List.fromList(sizes),
      objectType: first.objectType,
      sampleRateIndex: first.sampleRateIndex,
      channelConfig: first.channelConfig,
    );
  }

  final Uint8List _source;
  final Uint32List _starts;
  final Uint32List _sizes;

  /// The MPEG-4 audio object type: 2 for AAC LC.
  final int objectType;

  /// The sample rate's place in [sampleRates].
  final int sampleRateIndex;

  /// The MPEG-4 channel configuration: 1 for mono, 2 for stereo.
  final int channelConfig;

  int get length => _sizes.length;
  int get sampleRate => sampleRates[sampleRateIndex];

  Duration get duration => Duration(
    microseconds:
        length * samplesPerFrame * Duration.microsecondsPerSecond ~/ sampleRate,
  );

  /// Frame [index]'s audio, without its header.
  Uint8List frame(int index) => Uint8List.sublistView(
    _source,
    _starts[index],
    _starts[index] + _sizes[index],
  );

  /// The frames as an M4A file. Its index comes before the audio, so
  /// players can start without reading the whole file.
  Uint8List toM4a() {
    final ftyp = _box('ftyp', (f) {
      f
        ..text('M4A ')
        ..u32(0)
        ..text('M4A ')
        ..text('isom')
        ..text('mp42');
    });
    var audioLength = 0;
    for (final size in _sizes) {
      audioLength += size;
    }
    if (8 + audioLength > 0xFFFFFFFF) {
      throw StateError('Recording too long for an M4A file');
    }
    // The index's size doesn't depend on where the audio starts.
    final audioStart = ftyp.length + _moov(0).length + 8;
    final moov = _moov(audioStart);
    final file = Uint8List(audioStart + audioLength)
      ..setAll(0, ftyp)
      ..setAll(ftyp.length, moov);
    ByteData.sublistView(file)
        .setUint32(ftyp.length + moov.length, 8 + audioLength);
    file.setAll(ftyp.length + moov.length + 4, 'mdat'.codeUnits);
    var at = audioStart;
    for (var i = 0; i < length; i++) {
      file.setRange(at, at + _sizes[i], _source, _starts[i]);
      at += _sizes[i];
    }
    return file;
  }

  /// About a second of frames: how many go in each chunk of the file.
  int get _framesPerChunk => max(1, (sampleRate / samplesPerFrame).round());

  Uint8List _moov(int audioStart) {
    final samples = length * samplesPerFrame;
    final millis = (samples * 1000 / sampleRate).round();
    return _box('moov', (f) {
      f
        ..bytes(
          _fullBox('mvhd', (f) {
            f
              ..u32(0) // Created
              ..u32(0) // Modified
              ..u32(1000) // Time scale: milliseconds
              ..u32(millis)
              ..u32(0x00010000) // Rate 1.0
              ..u16(0x0100) // Volume 1.0
              ..zeros(10)
              ..matrix()
              ..zeros(24)
              ..u32(2); // Next track ID
          }),
        )
        ..bytes(
          _box('trak', (f) {
            f
              ..bytes(
                // Flags: enabled, in the movie.
                _fullBox('tkhd', flags: 3, (f) {
                  f
                    ..u32(0) // Created
                    ..u32(0) // Modified
                    ..u32(1) // Track ID
                    ..u32(0)
                    ..u32(millis)
                    ..zeros(8)
                    ..u16(0) // Layer
                    ..u16(0) // Alternate group
                    ..u16(0x0100) // Volume 1.0
                    ..u16(0)
                    ..matrix()
                    ..u32(0) // Width
                    ..u32(0); // Height
                }),
              )
              ..bytes(_mdia(samples, audioStart));
          }),
        );
    });
  }

  Uint8List _mdia(int samples, int audioStart) => _box('mdia', (f) {
    f
      ..bytes(
        _fullBox('mdhd', (f) {
          f
            ..u32(0) // Created
            ..u32(0) // Modified
            ..u32(sampleRate) // Time scale: samples
            ..u32(samples)
            ..u16(0x55C4) // Language: undetermined
            ..u16(0);
        }),
      )
      ..bytes(
        _fullBox('hdlr', (f) {
          f
            ..u32(0)
            ..text('soun')
            ..zeros(12)
            ..bytes('SoundHandler\x00'.codeUnits);
        }),
      )
      ..bytes(
        _box('minf', (f) {
          f
            ..bytes(_fullBox('smhd', (f) => f.u32(0)))
            ..bytes(
              _box('dinf', (f) {
                f.bytes(
                  _fullBox('dref', (f) {
                    f
                      ..u32(1)
                      // Flags: the audio is in this file.
                      ..bytes(_fullBox('url ', flags: 1, (_) {}));
                  }),
                );
              }),
            )
            ..bytes(_stbl(audioStart));
        }),
      );
  });

  /// Where each frame is and how long it lasts.
  Uint8List _stbl(int audioStart) {
    final perChunk = _framesPerChunk;
    final chunkCount = (length + perChunk - 1) ~/ perChunk;
    final offsets = Uint32List(chunkCount);
    var at = audioStart;
    var maxFrame = 0;
    var maxChunkBits = 0;
    for (var chunk = 0; chunk < chunkCount; chunk++) {
      offsets[chunk] = at;
      final end = min(length, (chunk + 1) * perChunk);
      var chunkBytes = 0;
      for (var i = chunk * perChunk; i < end; i++) {
        chunkBytes += _sizes[i];
        maxFrame = max(maxFrame, _sizes[i]);
      }
      at += chunkBytes;
      final frames = end - chunk * perChunk;
      maxChunkBits = max(
        maxChunkBits,
        chunkBytes * 8 * sampleRate ~/ (frames * samplesPerFrame),
      );
    }
    final audioBits = (at - audioStart) * 8;
    final averageBitRate = audioBits * sampleRate ~/ (length * samplesPerFrame);
    final fullChunks = length ~/ perChunk;
    final lastChunk = length % perChunk;
    return _box('stbl', (f) {
      f
        ..bytes(
          _fullBox('stsd', (f) {
            f
              ..u32(1)
              ..bytes(_mp4a(maxFrame, maxChunkBits, averageBitRate));
          }),
        )
        ..bytes(
          // Every frame lasts the same.
          _fullBox('stts', (f) {
            f
              ..u32(1)
              ..u32(length)
              ..u32(samplesPerFrame);
          }),
        )
        ..bytes(
          // How many frames each chunk holds.
          _fullBox('stsc', (f) {
            f.u32((fullChunks > 0 ? 1 : 0) + (lastChunk > 0 ? 1 : 0));
            if (fullChunks > 0) {
              f
                ..u32(1)
                ..u32(perChunk)
                ..u32(1);
            }
            if (lastChunk > 0) {
              f
                ..u32(fullChunks + 1)
                ..u32(lastChunk)
                ..u32(1);
            }
          }),
        )
        ..bytes(
          _fullBox('stsz', (f) {
            f
              ..u32(0) // Sizes differ
              ..u32(length)
              ..u32s(_sizes);
          }),
        )
        ..bytes(
          _fullBox('stco', (f) {
            f
              ..u32(chunkCount)
              ..u32s(offsets);
          }),
        );
    });
  }

  /// The audio format.
  Uint8List _mp4a(int maxFrame, int maxBitRate, int averageBitRate) {
    // AudioSpecificConfig: the object type, sample rate and channels.
    final config = objectType << 11 | sampleRateIndex << 7 | channelConfig << 3;
    return _box('mp4a', (f) {
      f
        ..zeros(6)
        ..u16(1) // Data reference
        ..zeros(8)
        ..u16(switch (channelConfig) {
          7 => 8,
          final channels => channels,
        })
        ..u16(16) // Bits per sample
        ..zeros(4)
        ..u32(sampleRate < 0x10000 ? sampleRate << 16 : 0)
        ..bytes(
          _fullBox('esds', (f) {
            f.descriptor(0x03, (f) {
              f
                ..u16(0) // Stream ID: none when stored
                ..u8(0)
                ..descriptor(0x04, (f) {
                  f
                    ..u8(0x40) // MPEG-4 audio
                    ..u8(0x15) // Audio stream
                    ..u24(maxFrame)
                    ..u32(maxBitRate)
                    ..u32(averageBitRate)
                    ..descriptor(0x05, (f) => f.u16(config));
                })
                // Sync layer: predefined for MP4 files.
                ..descriptor(0x06, (f) => f.u8(0x02));
            });
          }),
        );
    });
  }
}

/// The header in front of each ADTS frame.
class _AdtsHeader {
  const _AdtsHeader({
    required this.length,
    required this.frameLength,
    required this.objectType,
    required this.sampleRateIndex,
    required this.channelConfig,
  });

  static const minLength = 7;

  /// Reads the header at [at], or returns null if there is none: wrong sync
  /// bits, or a format M4A files can't hold as it is.
  static _AdtsHeader? read(Uint8List bytes, int at) {
    if (bytes[at] != 0xFF || bytes[at + 1] & 0xF6 != 0xF0) return null;
    final length = bytes[at + 1] & 0x01 == 1 ? 7 : 9;
    final profile = bytes[at + 2] >> 6;
    final sampleRateIndex = bytes[at + 2] >> 2 & 0x0F;
    final channelConfig = (bytes[at + 2] & 0x01) << 2 | bytes[at + 3] >> 6;
    final frameLength =
        (bytes[at + 3] & 0x03) << 11 | bytes[at + 4] << 3 | bytes[at + 5] >> 5;
    // Frames that hold several blocks of audio, or that describe their
    // channels in the audio itself, would need splitting or more headers.
    final blocks = bytes[at + 6] & 0x03;
    if (sampleRateIndex >= AacFrames.sampleRates.length ||
        channelConfig == 0 ||
        blocks != 0 ||
        frameLength <= length) {
      return null;
    }
    return _AdtsHeader(
      length: length,
      frameLength: frameLength,
      objectType: profile + 1,
      sampleRateIndex: sampleRateIndex,
      channelConfig: channelConfig,
    );
  }

  /// The header's own length: 9 bytes with a checksum, 7 without.
  final int length;

  /// The whole frame's length, header included.
  final int frameLength;
  final int objectType;
  final int sampleRateIndex;
  final int channelConfig;

  bool sameFormatAs(_AdtsHeader other) =>
      objectType == other.objectType &&
      sampleRateIndex == other.sampleRateIndex &&
      channelConfig == other.channelConfig;
}

/// A box of an M4A file: its size, type and the fields [write] adds.
Uint8List _box(String type, void Function(_Fields f) write) {
  final body = _Fields();
  write(body);
  final content = body.take();
  return (_Fields()
        ..u32(8 + content.length)
        ..text(type)
        ..bytes(content))
      .take();
}

/// A box that starts with a version and flags.
Uint8List _fullBox(
  String type,
  void Function(_Fields f) write, {
  int flags = 0,
}) => _box(type, (f) {
  f.u32(flags);
  write(f);
});

/// Big-endian fields, one after another.
class _Fields {
  final _bytes = BytesBuilder();

  void u8(int value) => _bytes.addByte(value);

  void u16(int value) => _bytes
    ..addByte(value >> 8 & 0xFF)
    ..addByte(value & 0xFF);

  void u24(int value) {
    u8(value >> 16 & 0xFF);
    u16(value & 0xFFFF);
  }

  void u32(int value) {
    u16(value >> 16 & 0xFFFF);
    u16(value & 0xFFFF);
  }

  void u32s(Uint32List values) {
    final table = ByteData(values.length * 4);
    for (var i = 0; i < values.length; i++) {
      table.setUint32(i * 4, values[i]);
    }
    _bytes.add(table.buffer.asUint8List());
  }

  void text(String fourCharacters) => _bytes.add(fourCharacters.codeUnits);
  void zeros(int count) => _bytes.add(Uint8List(count));
  void bytes(List<int> bytes) => _bytes.add(bytes);

  /// The identity transform, which audio tracks still store.
  void matrix() {
    for (final value in const [
      0x10000,
      0,
      0,
      0,
      0x10000,
      0,
      0,
      0,
      0x40000000,
    ]) {
      u32(value);
    }
  }

  /// An MPEG-4 descriptor: [tag], its length, then the fields [write] adds.
  void descriptor(int tag, void Function(_Fields f) write) {
    final body = _Fields();
    write(body);
    final content = body.take();
    // All descriptors here are short enough for a one-byte length.
    assert(content.length < 0x80);
    u8(tag);
    u8(content.length);
    bytes(content);
  }

  Uint8List take() => _bytes.takeBytes();
}
