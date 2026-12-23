import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:archive/archive.dart' show getCrc32;

import '../../domain/models/page_image.dart';

// What PNG and JPEG files say about themselves, read and taken out without
// decoding the picture.

/// A picture file's format and its size in pixels, as the file says.
/// [progressive] JPEG files are decoded whole, others piece by piece.
typedef PictureHeader = ({
  ImageFormat format,
  int width,
  int height,
  bool progressive,
});

/// The most pixels of a picture that's decoded whole, however small it's
/// shown: at four bytes each, 400 MB. A small file can claim to be far
/// bigger, to fill the phone's memory until the app closes.
const mostWholePixels = 100 * 1000 * 1000;

/// The most pixels of any picture: more than phones' cameras take.
const mostPixels = 250 * 1000 * 1000;

/// Whether the picture with [header] can be opened without filling the
/// phone's memory.
bool isOpenable(PictureHeader header) {
  final pixels = header.width * header.height;
  final inPieces = header.format == ImageFormat.jpeg && !header.progressive;
  return pixels > 0 && pixels <= (inPieces ? mostPixels : mostWholePixels);
}

/// The header of the PNG or JPEG file in [bytes]; null if it isn't one, or
/// doesn't say its size.
PictureHeader? headerOf(Uint8List bytes) => _header((at, count) {
  final end = math.min(at + count, bytes.length);
  return at >= end ? Uint8List(0) : Uint8List.sublistView(bytes, at, end);
});

/// The header of the PNG or JPEG file at [path], as [headerOf] reads it.
/// Reads no more of the file than it needs.
PictureHeader? headerOfFile(String path) {
  final file = File(path).openSync();
  try {
    return _header((at, count) => (file..setPositionSync(at)).readSync(count));
  } finally {
    file.closeSync();
  }
}

const _pngSignature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
const _jpegSignature = [0xFF, 0xD8, 0xFF];

/// The format of [bytes]: PNG or JPEG, and null for any other.
ImageFormat? formatOf(Uint8List bytes) {
  bool startsWith(List<int> signature) {
    if (bytes.length < signature.length) return false;
    for (var i = 0; i < signature.length; i++) {
      if (bytes[i] != signature[i]) return false;
    }
    return true;
  }

  if (startsWith(_pngSignature)) return ImageFormat.png;
  if (startsWith(_jpegSignature)) return ImageFormat.jpeg;
  return null;
}

/// The most parts looked through for a JPEG file's size.
const _mostParts = 5000;

PictureHeader? _header(Uint8List Function(int at, int count) read) {
  final start = read(0, 24);
  final format = formatOf(start);
  if (format == null || start.length < 24) return null;
  if (format == ImageFormat.png) {
    final data = ByteData.sublistView(start);
    if (_nameAt(start, 12) != 'IHDR') return null;
    return (
      format: format,
      width: data.getUint32(16),
      height: data.getUint32(20),
      progressive: false,
    );
  }
  var at = 2;
  for (var i = 0; i < _mostParts; i++) {
    final part = read(at, 9);
    if (part.length < 9 || part[0] != 0xFF) return null;
    final kind = part[1];
    if (kind == 0xFF) {
      at++;
    } else if (_isBare(kind)) {
      at += 2;
    } else if (kind == _end || kind == _scan) {
      return null;
    } else if (_isFrame(kind)) {
      return (
        format: format,
        width: part[7] << 8 | part[8],
        height: part[5] << 8 | part[6],
        progressive: const {0xC2, 0xC6, 0xCA, 0xCE}.contains(kind),
      );
    } else {
      at += 2 + (part[2] << 8 | part[3]);
    }
  }
  return null;
}

// JPEG files are parts that start with 0xFF and their kind, most with their
// length after it.
const _end = 0xD9;
const _scan = 0xDA;
const _jfif = 0xE0;
const _exif = 0xE1;
const _colors = 0xE2;
const _adobe = 0xEE;
const _comment = 0xFE;

/// Whether parts of [kind] are only their two bytes.
bool _isBare(int kind) => kind == 0x01 || kind >= 0xD0 && kind <= 0xD8;

/// Whether parts of [kind] say the picture's size.
bool _isFrame(int kind) =>
    kind >= 0xC0 &&
    kind <= 0xCF &&
    kind != 0xC4 &&
    kind != 0xC8 &&
    kind != 0xCC;

String _nameAt(Uint8List bytes, int at) =>
    String.fromCharCodes(bytes, at, at + 4);

/// The PNG or JPEG file in [bytes] without what it tells besides the
/// picture: where and when it was taken and with which phone, the short
/// video some phones hide in it, and what's left over at its end from
/// before it was cropped. The picture itself isn't touched, and which way
/// up it goes is kept. Files that aren't as expected come back as they are,
/// and so do those with nothing to take out.
Uint8List withoutDetails(Uint8List bytes) {
  final List<Uint8List>? parts;
  try {
    parts = switch (formatOf(bytes)) {
      ImageFormat.jpeg => _jpegWithoutDetails(bytes),
      ImageFormat.png => _pngWithoutDetails(bytes),
      null => null,
    };
  } on RangeError {
    return bytes;
  }
  if (parts == null) return bytes;
  final length = parts.fold(0, (sum, part) => sum + part.length);
  if (length == bytes.length) return bytes;
  final clean = Uint8List(length);
  var at = 0;
  for (final part in parts) {
    clean.setAll(at, part);
    at += part.length;
  }
  return clean;
}

List<Uint8List>? _jpegWithoutDetails(Uint8List bytes) {
  final parts = [Uint8List.sublistView(bytes, 0, 2)];
  var orientation = 1;
  // Which way up goes after the first part if that's the file's kind.
  var orientationAt = 1;
  var at = 2;
  while (at < bytes.length) {
    if (bytes[at] != 0xFF) return null;
    final kind = bytes[at + 1];
    if (kind == 0xFF) {
      at++;
      continue;
    }
    if (kind == _end) {
      parts.add(Uint8List.sublistView(bytes, at, at + 2));
      break;
    }
    if (_isBare(kind)) {
      parts.add(Uint8List.sublistView(bytes, at, at + 2));
      at += 2;
      continue;
    }
    var end = at + 2 + (bytes[at + 2] << 8 | bytes[at + 3]);
    if (end < at + 4 || end > bytes.length) return null;
    if (kind == _scan) end = _endOfScan(bytes, end);
    final part = Uint8List.sublistView(bytes, at, end);
    if (_isDetail(kind, part)) {
      if (kind == _exif && orientation == 1) {
        orientation = _orientationIn(part);
      }
    } else {
      parts.add(part);
      if (kind == _jfif && parts.length == 2) orientationAt = 2;
    }
    at = end;
  }
  if (orientation != 1) {
    parts.insert(orientationAt, _exifFor(orientation));
  }
  return parts;
}

/// Where the coded picture that starts at [start] ends: at the next part.
int _endOfScan(Uint8List bytes, int start) {
  for (var at = start; at + 1 < bytes.length; at++) {
    if (bytes[at] != 0xFF) continue;
    final next = bytes[at + 1];
    // 0xFF itself is written as 0xFF 0x00, and some bare parts come between.
    if (next != 0x00 && next != 0xFF && !(next >= 0xD0 && next <= 0xD7)) {
      return at;
    }
  }
  return bytes.length;
}

/// Whether [part], of [kind], isn't needed to show the picture. Its colors
/// need the profile some have, and Adobe's mark.
bool _isDetail(int kind, Uint8List part) => switch (kind) {
  _comment => true,
  _jfif || _adobe => false,
  _colors => !_hasText(part, 4, 'ICC_PROFILE'),
  >= _exif && <= 0xEF => true,
  _ => false,
};

bool _hasText(Uint8List bytes, int at, String text) =>
    bytes.length >= at + text.length &&
    String.fromCharCodes(bytes, at, at + text.length) == text;

/// Which way up a photo goes, from 1 to 8, as [part], an Exif part, says;
/// 1 if it doesn't.
int _orientationIn(Uint8List part) => _hasText(part, 4, 'Exif\u0000\u0000')
    ? _orientationOf(Uint8List.sublistView(part, 10))
    : 1;

/// The same of [exif], what's in such a part.
int _orientationOf(Uint8List exif) {
  try {
    final data = ByteData.sublistView(exif);
    final order = data.getUint16(0) == 0x4949 ? Endian.little : Endian.big;
    final list = data.getUint32(4, order);
    final count = data.getUint16(list, order);
    for (var i = 0; i < count; i++) {
      final entry = list + 2 + 12 * i;
      if (data.getUint16(entry, order) != 0x0112) continue;
      final value = data.getUint16(entry + 8, order);
      return value >= 1 && value <= 8 ? value : 1;
    }
  } on RangeError {
    // Damaged, so the picture shows as it is.
  }
  return 1;
}

/// Exif that says which way up a photo goes, and nothing else.
Uint8List _exifData(int orientation) => Uint8List.fromList([
  ...'MM\u0000*'.codeUnits,
  0, 0, 0, 8, // Where the list is.
  0, 1, // One thing in it:
  0x01, 0x12, 0, 3, 0, 0, 0, 1, 0, orientation, 0, 0,
  0, 0, 0, 0, // No other list.
]);

Uint8List _exifFor(int orientation) {
  final data = [...'Exif\u0000\u0000'.codeUnits, ..._exifData(orientation)];
  return Uint8List.fromList([0xFF, _exif, 0, data.length + 2, ...data]);
}

/// The parts of a PNG file, besides those that hold the picture, that
/// change how it looks.
const _pngLooks = {
  'tRNS', 'cHRM', 'gAMA', 'iCCP', 'sBIT', 'sRGB', 'bKGD', 'hIST', 'pHYs', //
  'sPLT', 'cICP', 'mDCV', 'cLLI', 'acTL', 'fcTL', 'fdAT',
};

List<Uint8List>? _pngWithoutDetails(Uint8List bytes) {
  final data = ByteData.sublistView(bytes);
  final parts = [Uint8List.sublistView(bytes, 0, 8)];
  var at = 8;
  while (true) {
    final end = at + 12 + data.getUint32(at);
    if (end > bytes.length) return null;
    final part = Uint8List.sublistView(bytes, at, end);
    final name = _nameAt(part, 4);
    // Those that hold the picture start with a capital.
    final isPicture = part[4] & 0x20 == 0;
    if (isPicture || _pngLooks.contains(name)) {
      parts.add(part);
    } else if (name == 'eXIf') {
      final orientation = _orientationOf(
        Uint8List.sublistView(part, 8, part.length - 4),
      );
      if (orientation != 1) {
        parts.add(_pngPart('eXIf', _exifData(orientation)));
      }
    }
    if (name == 'IEND') return parts;
    at = end;
  }
}

Uint8List _pngPart(String name, Uint8List content) {
  final part = Uint8List(12 + content.length)
    ..setAll(4, name.codeUnits)
    ..setAll(8, content);
  ByteData.sublistView(part)
    ..setUint32(0, content.length)
    ..setUint32(
      8 + content.length,
      getCrc32(Uint8List.sublistView(part, 4, 8 + content.length)),
    );
  return part;
}
