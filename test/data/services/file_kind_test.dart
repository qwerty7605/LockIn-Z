import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/file_kind.dart';
import 'package:lockin_z/domain/models/opened_file.dart';

import '../../helpers/images.dart';

void main() {
  FileKind kind(List<int> start, [String name = 'file']) =>
      kindOf(Uint8List.fromList(start), name: name);

  /// A HEIC photo or a video, which start alike.
  List<int> movie(String brand) => [0, 0, 0, 24, ...ascii.encode('ftyp$brand')];

  /// A ZIP archive whose first file is called [first].
  List<int> zip(String first) => [
    ...[0x50, 0x4B, 3, 4, ...List.filled(22, 0)],
    ...[first.length, 0, 0, 0, ...ascii.encode(first)],
  ];

  test('goes by what is in a file', () {
    expect(kind(ascii.encode('%PDF-1.7\n')), FileKind.pdf);
    // Some have other things first.
    expect(kind(ascii.encode('\r\n<junk>%PDF-1.4')), FileKind.pdf);
    for (final format in ['png', 'jpeg', 'gif']) {
      expect(kind(fakeImage(10, 10, format: format)), FileKind.picture);
    }
    expect(kind(ascii.encode('RIFF1234WEBPVP8 ')), FileKind.picture);
    expect(kind(movie('heic')), FileKind.picture);
    expect(kind(movie('avif')), FileKind.picture);
    expect(
      kind([...ascii.encode('BM'), ...List.filled(12, 0), 40, 0, 0, 0, 9]),
      FileKind.picture,
    );
    expect(kind(zip('manifest.json')), FileKind.notebook);

    expect(kind(zip('word/document.xml'), 'Essay.DOCX'), FileKind.office);
    expect(kind(zip('[Content_Types].xml')), FileKind.office);
    expect(
      kind([0xD0, 0xCF, 0x11, 0xE0, 0xA1, 0xB1, 0x1A, 0xE1]),
      FileKind.office,
    );

    expect(kind(movie('isom')), FileKind.unknown);
    expect(
      kind(ascii.encode('BMW is a car maker in Munich')),
      FileKind.unknown,
    );
    expect(kind(ascii.encode('Hello')), FileKind.unknown);
    expect(kind(ascii.encode('ID3')), FileKind.unknown);
    expect(kind(const []), FileKind.unknown);
  });

  test('is not fooled by names, or by one file inside another', () {
    expect(kind(fakeImage(9, 9), 'Lesson.pdf'), FileKind.picture);
    expect(kind(ascii.encode('MZ'), 'photo.jpg'), FileKind.unknown);
    expect(kind(ascii.encode('%PDF-1.7'), 'photo.jpg'), FileKind.pdf);
    // A picture or an archive that also passes for a PDF.
    expect(
      kind([...fakeImage(9, 9, format: 'jpeg'), ...ascii.encode('%PDF-1.7')]),
      FileKind.picture,
    );
    expect(kind([...zip('a'), ...ascii.encode('%PDF-1.7')]), FileKind.notebook);
    // Too far in for a PDF.
    expect(
      kind(
        [
          ...List.filled(1020, 32),
          ...ascii.encode('%PDF-1.7'),
        ].sublist(0, 1024),
      ),
      FileKind.unknown,
    );
  });

  test('reads no more than the start of a file', () async {
    final temp = await Directory.systemTemp.createTemp('file_kind_test');
    addTearDown(() => temp.delete(recursive: true));
    final file = File('${temp.path}/a')
      ..writeAsStringSync('${' ' * 2000}%PDF-1.7');

    expect(await kindOfFile(file.path, name: 'a'), FileKind.unknown);
    file.writeAsStringSync('%PDF-1.7');
    expect(await kindOfFile(file.path, name: 'a'), FileKind.pdf);
    file.writeAsStringSync('');
    expect(await kindOfFile(file.path, name: 'a.pdf'), FileKind.unknown);
    expect(
      await kindOfFile('${temp.path}/gone.pdf', name: 'gone.pdf'),
      FileKind.unknown,
    );
    expect(await kindOfFile(temp.path, name: 'folder'), FileKind.unknown);
  });
}
