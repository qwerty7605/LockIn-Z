import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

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
      stagingDirectory: () async => Directory(p.join(temp.path, 'staging')),
      importDirectory: () async => Directory(p.join(temp.path, 'import')),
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

  group('entries that stayed the same', () {
    Uint8List contentOf(String name) =>
        utf8.encode('$name says the same. ' * 9000);

    /// Writes an archive with entries "a", "b" and "c", and returns its path.
    Future<String> earlier() async {
      final path = p.join(temp.path, 'earlier.lockinz');
      await archive.write(
        path,
        entries: {
          for (final name in ['a', 'b', 'c']) name: contentOf(name),
        },
      );
      return path;
    }

    test('are copied from the archive before', () async {
      final path = p.join(temp.path, 'later.lockinz');

      await archive.write(
        path,
        entries: {'manifest.json': utf8.encode('{}')},
        unchanged: (path: await earlier(), names: {'a', 'c'}),
      );

      final zip = ZipDecoder().decodeBytes(
        File(path).readAsBytesSync(),
        verify: true,
      );
      expect(zip.files.map((file) => file.name), ['manifest.json', 'a', 'c']);
      expect(zip.findFile('a')!.content, contentOf('a'));
      expect(zip.findFile('c')!.content, contentOf('c'));
      expect(zip.findFile('c')!.compression, CompressionType.deflate);
    });

    test('are copied again and again', () async {
      var from = await earlier();
      for (var i = 0; i < 5; i++) {
        final path = p.join(temp.path, '$i.lockinz');
        await archive.write(
          path,
          entries: {},
          unchanged: (path: from, names: {'a', 'b', 'c'}),
        );
        from = path;
      }

      final read = await archive.read(from, {'a', 'b', 'c'}, maxSize: 1 << 20);

      expect(read, {
        for (final name in ['a', 'b', 'c']) name: contentOf(name),
      });
    });

    test("aren't copied when one is missing or damaged", () async {
      final from = await earlier();
      final path = p.join(temp.path, 'later.lockinz');
      Future<void> copy(Set<String> names) => archive.write(
        path,
        entries: {},
        unchanged: (path: from, names: names),
      );

      await expectLater(copy({'a', 'd'}), throwsFormatException);
      expect(File(path).existsSync(), isFalse);

      final whole = File(from).readAsBytesSync();
      // Here and there in what "a" has.
      for (final at in [50, 100, 150, 200, 250]) {
        File(from).writeAsBytesSync([...whole]..[at] ^= 0xFF);
        await expectLater(copy({'a'}), throwsFormatException, reason: '$at');
        expect(File(path).existsSync(), isFalse);
      }
      await copy({'b', 'c'});
      expect(File(path).existsSync(), isTrue);
    });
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

  test('reads entries and copies files out by name', () async {
    final audio = File(p.join(temp.path, 'audio.m4a'))
      ..writeAsBytesSync([1, 2, 3]);
    final path = await archive.newExportPath('Biology.lockinz');
    await archive.write(
      path,
      entries: {'manifest.json': utf8.encode('{}')},
      files: {'recordings/a.m4a': audio.path},
    );
    final folder = await archive.newImportDirectory();
    final copy = p.join(folder, 'a.m4a');

    final entries = await archive.read(path, {
      'manifest.json',
      'notes.json',
    }, maxSize: 100);
    final written = await archive.extract(path, {
      copy: 'recordings/a.m4a',
      p.join(folder, 'b.m4a'): 'recordings/b.m4a',
    });

    expect(entries.keys, ['manifest.json']);
    expect(utf8.decode(entries['manifest.json']!), '{}');
    expect(written, {copy});
    expect(File(copy).readAsBytesSync(), [1, 2, 3]);
  });

  test(
    'refuses entries that are too big, and files that aren\'t ZIPs',
    () async {
      final path = await archive.newExportPath('Biology.lockinz');
      await archive.write(
        path,
        entries: {'manifest.json': utf8.encode('{}' * 50)},
      );
      final pdf = File(p.join(temp.path, 'a.pdf'))
        ..writeAsStringSync('%PDF-1.4');

      await expectLater(
        archive.read(path, {'manifest.json'}, maxSize: 99),
        throwsFormatException,
      );
      await expectLater(
        archive.read(pdf.path, {'manifest.json'}, maxSize: 99),
        throwsFormatException,
      );
    },
  );

  test('clears what an earlier import left', () async {
    final first = await archive.newImportDirectory();
    File(p.join(first, 'left.pdf')).writeAsStringSync('left');

    final second = await archive.newImportDirectory();
    final empty = Directory(second).listSync().isEmpty;
    await archive.deleteImportDirectory();

    expect((second, empty), (first, true));
    expect(Directory(second).existsSync(), isFalse);
  });

  test('adds staged files compressed, then deletes them', () async {
    final staged = await archive.stage('a.json', utf8.encode('{"a": 1}'));
    final path = await archive.newExportPath('Backup.lockinz');

    await archive.write(
      path,
      entries: {'manifest.json': utf8.encode('{}')},
      compressedFiles: {'notebooks/a.json': staged},
    );
    await archive.deleteStaged();

    final entries = await archive.read(path, {
      'notebooks/a.json',
    }, maxSize: 100);
    expect(utf8.decode(entries['notebooks/a.json']!), '{"a": 1}');
    expect(File(staged).existsSync(), isFalse);
    expect(File(path).existsSync(), isTrue);
  });
}
