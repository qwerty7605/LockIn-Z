import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/notebook_archive.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory temp;
  late NotebookArchive archive;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('notebook_archive');
    archive = NotebookArchive(
      exportDirectory: () async => Directory(p.join(temp.path, 'exports')),
    );
  });

  tearDown(() => temp.delete(recursive: true));

  test('compresses entries and stores files as they are', () async {
    final audio = File(p.join(temp.path, 'audio.m4a'))
      ..writeAsBytesSync(List.generate(5000, (i) => i * 7 % 256));
    final path = await archive.newExportPath('Biology.lockinz');

    await archive.write(
      path,
      entries: {'manifest.json': utf8.encode('{"version":1}' * 50)},
      files: {'recordings/a.m4a': audio.path},
    );

    final zip = ZipDecoder().decodeBytes(File(path).readAsBytesSync());
    expect(zip.files.map((file) => file.name), [
      'manifest.json',
      'recordings/a.m4a',
    ]);
    final manifest = zip.findFile('manifest.json')!;
    expect(utf8.decode(manifest.content), '{"version":1}' * 50);
    expect(manifest.compression, CompressionType.deflate);
    final recording = zip.findFile('recordings/a.m4a')!;
    expect(recording.content, audio.readAsBytesSync());
    expect(recording.compression, CompressionType.none);
  });

  test('leaves nothing behind when writing fails', () async {
    final path = await archive.newExportPath('Biology.lockinz');

    await expectLater(
      archive.write(
        path,
        entries: {'manifest.json': utf8.encode('{}')},
        files: {'pdfs/a.pdf': p.join(temp.path, 'missing.pdf')},
      ),
      throwsA(anything),
    );

    expect(File(path).existsSync(), isFalse);
  });

  test('deletes files written to share before', () async {
    final first = await archive.newExportPath('Biology.lockinz');
    File(first).writeAsStringSync('shared already');

    final second = await archive.newExportPath('Chemistry.lockinz');

    expect(File(first).existsSync(), isFalse);
    expect(p.dirname(second), p.dirname(first));
  });
}
