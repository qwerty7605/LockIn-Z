// Trying this much takes a while, and longer beside other tests.
@Timeout(Duration(minutes: 5))
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/notebook_archive.dart';
import 'package:path/path.dart' as p;

/// A notebook file is a ZIP archive, which can say anything about itself: a
/// small one can unpack to more than the phone has room for.
void main() {
  late Directory temp;
  late NotebookArchive archive;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('hostile_archives');
    archive = NotebookArchive(
      exportDirectory: () async => Directory(p.join(temp.path, 'exports')),
      stagingDirectory: () async => Directory(p.join(temp.path, 'staging')),
      importDirectory: () async => Directory(p.join(temp.path, 'import')),
    );
  });

  tearDown(() => temp.delete(recursive: true));

  /// Reads and unpacks "a" in the archive [bytes]. Returns how much of it
  /// came out: 0 if there was no "a", null if the archive was refused.
  Future<({int? read, int? unpacked})> open(Uint8List bytes) async {
    final path = p.join(temp.path, 'x.zip');
    File(path).writeAsBytesSync(bytes);
    int? read;
    try {
      final files = await archive.read(path, {'a'}, maxSize: 1 << 29);
      read = files['a']?.length ?? 0;
    } on FormatException {
      // Refused.
    }
    int? unpacked;
    try {
      final copy = p.join(await archive.newImportDirectory(), 'a');
      final copied = await archive.extract(path, {copy: 'a'});
      unpacked = copied.isEmpty ? 0 : File(copied.single).lengthSync();
    } on FormatException {
      // Refused.
    }
    return (read: read, unpacked: unpacked);
  }

  test('unpacks no more than an archive says it has', () async {
    // 100 MB of zeros, in about 100 KB.
    final packed = ZLibCodec(raw: true, level: 9).encode(Uint8List(100 << 20));
    expect(packed.length, lessThan(200000));
    final before = ProcessInfo.currentRss;

    for (final says in [0, 1000, 1 << 20, 0x7FFFFFFF, 0xFFFFFFFF]) {
      final result = await open(_zip(packed: packed, says: says));
      expect(result.read ?? 0, lessThanOrEqualTo(says), reason: '$says');
      expect(result.unpacked ?? 0, lessThanOrEqualTo(says), reason: '$says');
    }
    // Nor does it believe what it says about what's packed.
    for (final packedSays in [0, packed.length ~/ 2, 1 << 30, 0xFFFFFFFF]) {
      final result = await open(
        _zip(packed: packed, says: 1 << 20, packedSays: packedSays),
      );
      expect(result.read ?? 0, lessThanOrEqualTo(1 << 20));
      expect(result.unpacked ?? 0, lessThanOrEqualTo(1 << 20));
    }
    // Never all in the memory.
    expect(ProcessInfo.currentRss - before, lessThan(1 << 30));
  });

  test('refuses ways of packing it does not know', () async {
    for (final method in [1, 12, 14, 93, 99]) {
      final result = await open(
        _zip(packed: Uint8List(500), says: 500, method: method),
      );
      expect((result.read ?? 0, result.unpacked ?? 0), (0, 0));
    }
  });

  test('refuses or opens any damaged archive', () async {
    final good = ZipEncoder().encodeBytes(
      Archive()
        ..addFile(ArchiveFile.bytes('a', utf8.encode('{"title": "Bio"}' * 50)))
        ..addFile(ArchiveFile.bytes('b', Uint8List(500))),
    );
    expect(await open(good), (read: 800, unpacked: 800));
    final random = Random(7);
    var refused = 0;

    for (var i = 0; i < 150; i++) {
      var bad = Uint8List.fromList(good);
      for (var j = 0; j <= random.nextInt(4); j++) {
        bad[random.nextInt(bad.length)] = random.nextInt(256);
      }
      if (i % 5 == 0) bad = bad.sublist(0, random.nextInt(bad.length));
      // Any other error fails the test by itself.
      if ((await open(bad)).read case null || 0) refused++;
    }

    expect(refused, greaterThan(30));
  });
}

/// An archive with a file "a" that's [packed] by [method], which it says has
/// [says] bytes once unpacked, and [packedSays] bytes before.
Uint8List _zip({
  required List<int> packed,
  required int says,
  int? packedSays,
  int method = 8,
}) {
  Uint8List numbers(List<(int value, int size)> values) => Uint8List.fromList([
    for (final (value, size) in values)
      for (var i = 0; i < size; i++) value >> (8 * i) & 0xFF,
  ]);
  final about = [
    (20, 2),
    (0, 2),
    (method, 2),
    (0, 8),
    (packedSays ?? packed.length, 4),
    (says, 4),
    (1, 2),
    (0, 2),
  ];
  final start = [
    ...numbers([(0x04034b50, 4), ...about]),
    ...utf8.encode('a'),
    ...packed,
  ];
  final list = [
    ...numbers([(0x02014b50, 4), (20, 2), ...about, (0, 10), (0, 4)]),
    ...utf8.encode('a'),
  ];
  final end = numbers([
    (0x06054b50, 4),
    (0, 4),
    (1, 2),
    (1, 2),
    (list.length, 4),
    (start.length, 4),
    (0, 2),
  ]);
  return Uint8List.fromList([...start, ...list, ...end]);
}
