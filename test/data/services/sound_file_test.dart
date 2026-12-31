import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/sound_file.dart';
import 'package:lockin_z/domain/models/background_sound.dart';

/// A file that begins with [parts], texts and bytes, and goes on with zeros.
Uint8List file(List<Object> parts) => Uint8List.fromList([
  for (final part in parts)
    if (part is String) ...part.codeUnits else part as int,
  ...List.filled(40, 0),
]);

void main() {
  test("knows a sound file by what's in it", () {
    for (final (kind, start) in [
      (SoundKind.mp3, ['ID3', 4, 0]),
      // Without the song's name and such at the start.
      (SoundKind.mp3, [0xFF, 0xFB, 0x90, 0x64]),
      (SoundKind.mp3, [0xFF, 0xF3, 0x44, 0xC4]),
      (SoundKind.m4a, [0, 0, 0, 0x20, 'ftypM4A ']),
      (SoundKind.m4a, [0, 0, 0, 0x18, 'ftypmp42']),
      (SoundKind.m4a, [0, 0, 0, 0x18, 'ftyp3gp4']),
      (SoundKind.aac, [0xFF, 0xF1, 0x50, 0x80]),
      (SoundKind.aac, [0xFF, 0xF9, 0x50, 0x80]),
      (SoundKind.wav, ['RIFF', 0x24, 0x08, 0, 0, 'WAVEfmt ']),
      (SoundKind.ogg, ['OggS', 0, 2]),
      (SoundKind.flac, ['fLaC', 0, 0, 0, 0x22]),
      (SoundKind.amr, ['#!AMR', 0x0A]),
      (SoundKind.webm, [0x1A, 0x45, 0xDF, 0xA3]),
    ]) {
      expect(soundKindOf(file(start)), kind, reason: '$start');
    }
  });

  test('takes nothing else for one', () {
    for (final start in [
      ['%PDF-1.7'],
      ['PK', 3, 4],
      [0xFF, 0xD8, 0xFF, 0xE0],
      [0x89, 'PNG', 0x0D, 0x0A, 0x1A, 0x0A],
      ['RIFF', 0x24, 0x08, 0, 0, 'WEBPVP8 '],
      ['RIFF', 0x24, 0x08, 0, 0, 'AVI LIST'],
      [0, 0, 0, 0x18, 'ftypheic'],
      ['#EXTM3U', 0x0A, 'https://example.com/a.mp3'],
      ['[playlist]', 0x0A, 'File1=https://example.com/a.mp3'],
      ['<!DOCTYPE html>'],
      ['Notes for biology'],
      [0xFF, 0xFF, 0xFF, 0xFF],
      <Object>[],
    ]) {
      expect(soundKindOf(file(start)), isNull, reason: '$start');
    }
    expect(soundKindOf(Uint8List(0)), isNull);
    expect(soundKindOf(Uint8List.fromList('ID3'.codeUnits)), isNull);
  });
}
