import 'dart:io';
import 'dart:typed_data';

import '../../domain/models/opened_file.dart';
import 'picture_bytes.dart';

/// How much of a file is looked at to find out what it is. Some PDFs have
/// other things before their first line; readers look this far for it.
const _start = 1024;

/// What the file at [path], called [name], is.
Future<FileKind> kindOfFile(String path, {required String name}) async {
  final Uint8List start;
  try {
    final file = await File(path).open();
    try {
      start = await file.read(_start);
    } finally {
      await file.close();
    }
  } on FileSystemException {
    return FileKind.unknown;
  }
  return kindOf(start, name: name);
}

/// What the file called [name] that begins with [start] is.
FileKind kindOf(Uint8List start, {required String name}) {
  if (_isPicture(start)) return FileKind.picture;
  if (_has(start, _oldOffice)) return FileKind.office;
  if (_has(start, _zip)) {
    final extension = name.split('.').last.toLowerCase();
    return _office.contains(extension) || _find(start, _officeParts)
        ? FileKind.office
        : FileKind.notebook;
  }
  return _find(start, _pdf) ? FileKind.pdf : FileKind.unknown;
}

final _pdf = '%PDF-'.codeUnits;
const _zip = [0x50, 0x4B, 0x03, 0x04];
const _oldOffice = [0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1];

/// The first file in what Word, PowerPoint and Excel save, which are ZIP
/// archives too.
final _officeParts = '[Content_Types].xml'.codeUnits;
const _office = {'docx', 'docm', 'pptx', 'pptm', 'ppsx', 'xlsx', 'xlsm'};

bool _isPicture(Uint8List start) =>
    formatOf(start) != null ||
    _has(start, 'GIF8'.codeUnits) ||
    _has(start, 'RIFF'.codeUnits) && _has(start, 'WEBP'.codeUnits, at: 8) ||
    _has(start, 'BM'.codeUnits) && _isBitmap(start) ||
    _has(start, 'ftyp'.codeUnits, at: 4) &&
        _photoBrands.any((brand) => _has(start, brand.codeUnits, at: 8));

/// What HEIC and AVIF photos say they are. Videos start alike, with others.
const _photoBrands = {
  'heic', 'heix', 'hevc', 'hevx', 'heim', 'heis', //
  'mif1', 'msf1', 'avif', 'avis',
};

/// Whether a file that starts with BM goes on as a BMP picture: many texts
/// start with those two letters.
bool _isBitmap(Uint8List start) =>
    start.length >= 18 &&
    const {
      12,
      40,
      52,
      56,
      64,
      108,
      124,
    }.contains(ByteData.sublistView(start).getUint32(14, Endian.little));

bool _has(Uint8List bytes, List<int> part, {int at = 0}) {
  if (bytes.length < at + part.length) return false;
  for (var i = 0; i < part.length; i++) {
    if (bytes[at + i] != part[i]) return false;
  }
  return true;
}

bool _find(Uint8List bytes, List<int> part) {
  for (var at = 0; at <= bytes.length - part.length; at++) {
    if (_has(bytes, part, at: at)) return true;
  }
  return false;
}
