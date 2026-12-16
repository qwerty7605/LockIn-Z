import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/recording_store.dart';

void main() {
  late Directory temp;
  late RecordingStore store;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('recording_store_test');
    store = RecordingStore(
      directory: () async => Directory('${temp.path}/recordings'),
    );
  });

  tearDown(() => temp.delete(recursive: true));

  test('names files by ID, in a folder made on first use', () async {
    expect(await store.capturePath('a'), '${temp.path}/recordings/a.aac');
    expect(await store.pathOf('a'), '${temp.path}/recordings/a.m4a');
    expect(Directory('${temp.path}/recordings').existsSync(), isFalse);

    final path = await store.newCapturePath('a');

    expect(path, '${temp.path}/recordings/a.aac');
    expect(Directory('${temp.path}/recordings').existsSync(), isTrue);
  });

  test('lists recordings, finished or not', () async {
    expect(await store.fileIds(), isEmpty);
    File(await store.newCapturePath('a')).writeAsStringSync('');
    File(await store.pathOf('b')).writeAsStringSync('');
    File('${temp.path}/recordings/notes.txt').writeAsStringSync('');

    expect(await store.fileIds(), {'a', 'b'});
  });

  test('deletes a recording, or only what was recorded first', () async {
    for (final id in ['a', 'b']) {
      File(await store.newCapturePath(id)).writeAsStringSync('');
      File(await store.pathOf(id)).writeAsStringSync('');
    }

    await store.deleteCapture('a');
    await store.delete('b');
    await store.delete('missing');

    expect(File(await store.capturePath('a')).existsSync(), isFalse);
    expect(File(await store.pathOf('a')).existsSync(), isTrue);
    expect(await store.fileIds(), {'a'});
  });

  test('moves finished recordings in, and tells them apart', () async {
    final source = File('${temp.path}/a.m4a')..writeAsStringSync('audio');
    await File(await store.newCapturePath('cut-off')).writeAsString('frames');

    await store.moveIn('done', source.path);

    expect(File(await store.pathOf('done')).readAsStringSync(), 'audio');
    expect(source.existsSync(), isFalse);
    expect(await store.fileIds(), {'done', 'cut-off'});
    expect(await store.finishedIds(), {'done'});
  });
}
