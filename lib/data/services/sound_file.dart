import 'dart:io';
import 'dart:typed_data';

import '../../domain/models/background_sound.dart';
import '../../domain/models/opened_file.dart';
import 'file_kind.dart';

/// How much of a sound file is looked at to find out what kind it is.
const _start = 1024;

/// What kind of sound the file at [path] is, going by what's in it and not by
/// its name; null if it's none the app takes.
Future<SoundKind?> soundKindOfFile(String path) async {
  final file = await File(path).open();
  try {
    return soundKindOf(await file.read(_start));
  } finally {
    await file.close();
  }
}

/// What kind of sound the file that begins with [start] is; null if it's none
/// the app takes. Playlists aren't: they'd have the app fetch what they name.
SoundKind? soundKindOf(Uint8List start) {
  // Photos can start as M4A files do, and pictures as WAV files do.
  if (start.length < 12 || kindOf(start, name: '') != FileKind.unknown) {
    return null;
  }
  bool has(String part, {int at = 0}) =>
      String.fromCharCodes(start, at, at + part.length) == part;
  if (has('ID3')) return SoundKind.mp3;
  if (has('ftyp', at: 4)) return SoundKind.m4a;
  if (has('RIFF') && has('WAVE', at: 8)) return SoundKind.wav;
  if (has('OggS')) return SoundKind.ogg;
  if (has('fLaC')) return SoundKind.flac;
  if (has('#!AMR')) return SoundKind.amr;
  if (has('\u001A\u0045\u00DF\u00A3')) return SoundKind.webm;
  // Both start right with the sound: eleven bits of 1, then what kind it is.
  final [first, second, third, ...] = start;
  if (first != 0xFF) return null;
  if (second & 0xF6 == 0xF0) return SoundKind.aac;
  final isMpeg =
      second & 0xE0 == 0xE0 &&
      second & 0x18 != 0x08 &&
      second & 0x06 != 0 &&
      third & 0xF0 != 0xF0 &&
      third & 0x0C != 0x0C;
  return isMpeg ? SoundKind.mp3 : null;
}
