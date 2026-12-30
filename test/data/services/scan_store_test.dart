import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/scan_store.dart';
import 'package:path/path.dart' as p;

import '../../helpers/hostile_notebook.dart';

void main() {
  late Directory root;
  late ScanStore store;

  setUp(() async {
    root = await Directory.systemTemp.createTemp('scan');
    store = ScanStore(
      directory: () async => Directory(p.join(root.path, 'scan')),
    );
  });
  tearDown(() => root.delete(recursive: true));

  test('keeps a list, and pictures by their ID', () async {
    expect(await store.readList(), isNull);

    await store.writeList('one');
    await store.writeList('two');
    expect(await store.readList(), 'two');

    await store.writePicture(hostileId(1), Uint8List.fromList([1, 2, 3]));
    expect(await store.readPicture(hostileId(1)), [1, 2, 3]);
    expect(File(await store.picturePath(hostileId(1))).existsSync(), isTrue);

    await store.deletePicture(hostileId(1));
    expect(File(await store.picturePath(hostileId(1))).existsSync(), isFalse);
    // Gone already is fine.
    await store.deletePicture(hostileId(1));
    await store.deletePhoto(hostileId(2));
  });

  test('keeps the list before if the app is closed while it writes', () async {
    await store.writeList('whole');
    File(p.join(root.path, 'scan', 'pages.json.new')).writeAsStringSync('ha');

    expect(await store.readList(), 'whole');
  });

  test('gives a damaged list as it is', () async {
    await store.writeList('list');
    File(p.join(root.path, 'scan', 'pages.json'))
        .writeAsBytesSync([0x7B, 0xFF, 0xFE, 0x00, 0xC3]);

    expect(await store.readList(), startsWith('{'));
  });

  test('counts how often a photo was being opened', () async {
    await store.writeList('list');
    expect(await store.opening(hostileId(1)), 0);
    expect(await store.opening(hostileId(1)), 1);
    expect(await store.opening(hostileId(1)), 2);
    expect(await store.opening(hostileId(2)), 0);

    await store.opened(hostileId(1));
    expect(await store.opening(hostileId(1)), 0);

    // Photos that go take that along.
    await store.deletePhoto(hostileId(1));
    await store.deletePhoto(hostileId(2));
    expect(
      Directory(p.join(root.path, 'scan')).listSync().map((file) => file.path),
      [endsWith('pages.json')],
    );
  });

  test('deletes everything, and starts again', () async {
    await store.clear();
    await store.writeList('list');
    await store.writePicture(hostileId(1), Uint8List(3));

    await store.clear();

    expect(Directory(p.join(root.path, 'scan')).existsSync(), isFalse);
    expect(await store.readList(), isNull);
    await store.writeList('new');
    expect(await store.readList(), 'new');
  });

  test('reaches no files but its own', () async {
    final outside = File(p.join(root.path, 'notes.jpg'))
      ..writeAsStringSync('mine');

    for (final id in ['../notes', 'notes', '', '/etc/hosts', '..']) {
      await expectLater(store.photoPath(id), throwsArgumentError);
      await expectLater(store.picturePath(id), throwsArgumentError);
      await expectLater(store.readPicture(id), throwsArgumentError);
      await expectLater(
        store.writePicture(id, Uint8List(1)),
        throwsArgumentError,
      );
      await expectLater(store.deletePicture(id), throwsArgumentError);
      await expectLater(store.deletePhoto(id), throwsArgumentError);
      await expectLater(store.opening(id), throwsArgumentError);
      await expectLater(store.opened(id), throwsArgumentError);
    }
    expect(outside.readAsStringSync(), 'mine');
  });
}
