import 'dart:io';
import 'dart:typed_data';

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

  test('knows a file it has a copy of, to the last byte', () async {
    File write(String name, List<int> bytes) =>
        File('${temp.path}/$name')..writeAsBytesSync(bytes);
    // Longer than what's compared at a time.
    final lecture = Uint8List((1 << 20) + 5)..fillRange(0, 1 << 20, 7);
    final original = write('Lecture.pdf', lecture);
    await store.copyIn('a', original.path);
    await store.copyIn('b', original.path);
    await store.copyIn('c', write('c', lecture.sublist(1)).path);
    final other = Uint8List.fromList(lecture)..last = 1;
    await store.copyIn('d', write('d', other).path);

    final ids = ['d', 'b', 'gone', 'c', 'a'];
    final again = write('Lecture (1).pdf', lecture);
    expect(await store.sameAs(again.path, ids), ['b', 'a']);
    expect(await store.sameAs(write('new', [1]).path, ids), isEmpty);
    expect(await store.sameAs(again.path, []), isEmpty);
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

  test('moves files in, keeping one it has already', () async {
    final source = File('${temp.path}/a.pdf')..writeAsStringSync('new');
    final again = File('${temp.path}/b.pdf')..writeAsStringSync('other');

    await store.moveIn('id-1', source.path);
    await store.moveIn('id-1', again.path);

    expect(File(await store.pathOf('id-1')).readAsStringSync(), 'new');
    expect((source.existsSync(), again.existsSync()), (false, false));
    expect(await store.fileIds(), {'id-1'});
  });

  test('adds files beside the latest export', () async {
    final store = PdfStore(
      directory: () async => Directory('${temp.path}/pdfs'),
      exportDirectory: () async => Directory('${temp.path}/exports'),
    );
    final pdf = await store.newExportPath('Biology page 1.pdf');
    File(pdf).writeAsStringSync('%PDF');

    final png = await store.addExport('Biology page 1.png', Uint8List(3));

    expect(png, '${temp.path}/exports/Biology page 1.png');
    expect(File(png).lengthSync(), 3);
    expect(File(pdf).existsSync(), isTrue);
  });
}
