import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/pdf_store.dart';

void main() {
  late Directory temp;
  late PdfStore store;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pdf_store_test');
    store = PdfStore(directory: () async => Directory('${temp.path}/pdfs'));
  });

  tearDown(() => temp.delete(recursive: true));

  test('keeps a copy of a file under its ID', () async {
    final original = File('${temp.path}/Lecture.pdf')
      ..writeAsStringSync('%PDF');

    final copy = await store.copyIn('a', original.path);

    expect(copy, await store.pathOf('a'));
    expect(File(copy).readAsStringSync(), '%PDF');
    expect(original.existsSync(), isTrue);
    expect(await store.fileIds(), {'a'});
  });

  test('deletes copies', () async {
    final original = File('${temp.path}/Lecture.pdf')
      ..writeAsStringSync('%PDF');
    await store.copyIn('a', original.path);
    await store.copyIn('b', original.path);

    await store.delete('a');
    await store.delete('missing');

    expect(await store.fileIds(), {'b'});
    expect(File(await store.pathOf('a')).existsSync(), isFalse);
  });

  test('has no files before the first copy', () async {
    expect(await store.fileIds(), isEmpty);
  });

  test('gives each export a fresh folder', () async {
    final store = PdfStore(
      directory: () async => Directory('${temp.path}/pdfs'),
      exportDirectory: () async => Directory('${temp.path}/exports'),
    );
    final first = await store.newExportPath('Biology.pdf');
    File(first).writeAsStringSync('%PDF');

    final second = await store.newExportPath('Physics.pdf');

    expect(second, '${temp.path}/exports/Physics.pdf');
    expect(File(first).existsSync(), isFalse);
    expect(Directory('${temp.path}/exports').existsSync(), isTrue);
  });
}
