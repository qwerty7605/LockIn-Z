import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/phone_folder.dart';

void main() {
  late Directory temp;
  late String? documents;
  late int freeBytes;
  late PhoneFolder folder;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('phone_folder_test');
    documents = '${temp.path}/Documents';
    freeBytes = PhoneFolder.spareBytes * 2;
    folder = PhoneFolder(
      documents: () async => documents,
      freeBytes: () async => freeBytes,
    );
  });

  tearDown(() => temp.delete(recursive: true));

  String source(String content) =>
      (File('${temp.path}/source')..writeAsStringSync(content)).path;

  File at(String path) => File('${temp.path}/Documents/LockIn Z/$path');

  test('makes the folder, hidden from music players and galleries', () async {
    expect(await folder.open(), isTrue);
    expect(folder.isNew, isTrue);
    expect(at('.nomedia').existsSync(), isTrue);

    expect(await folder.open(), isTrue);
    expect(folder.isNew, isFalse);
  });

  test("can't be used where the app may not keep files", () async {
    documents = null;

    expect(await folder.open(), isFalse);
  });

  test('copies files, with a number where the name is taken', () async {
    await folder.open();
    Future<String> save(String content, {Set<String> taken = const {}}) =>
        folder.save(source(content), 'Biology/Week 1.pdf', taken: taken);

    expect(await save('one'), 'Biology/Week 1.pdf');
    expect(at('Biology/Week 1.pdf').readAsStringSync(), 'one');

    // Another file that happens to be there.
    expect(await save('another'), 'Biology/Week 1 (2).pdf');

    // Another copy, gone from the folder or not.
    expect(
      await save('two', taken: {'biology/week 1.pdf'}),
      'Biology/Week 1 (3).pdf',
    );
    expect(at('Biology/Week 1 (3).pdf').readAsStringSync(), 'two');
  });

  test('knows a file from before the app was installed again', () async {
    await folder.open();
    await folder.save(source('one'), 'Biology/Week 1.pdf', taken: {});
    final before = at('Biology/Week 1.pdf').lastModifiedSync();

    final path = await folder.save(
      source('one'),
      'Biology/Week 1.pdf',
      taken: {},
    );

    expect(path, 'Biology/Week 1.pdf');
    expect(at(path).lastModifiedSync(), before);
    expect(at('Biology').parent.listSync(), hasLength(2));
  });

  test('leaves room on the device', () async {
    await folder.open();
    freeBytes = PhoneFolder.spareBytes + 2;

    await expectLater(
      folder.save(source('one'), 'Biology/Week 1.pdf', taken: {}),
      throwsA(isA<PhoneFullException>()),
    );

    expect(Directory(at('Biology').path).existsSync(), isFalse);
  });

  test('leaves nothing behind when copying fails', () async {
    await folder.open();
    // In the way of the notebook's folder.
    at('Biology').writeAsStringSync('');

    await expectLater(
      folder.save(source('one'), 'Biology/Week 1.pdf', taken: {}),
      throwsA(isA<FileSystemException>()),
    );

    expect(at('Biology').parent.listSync(), hasLength(2));
  });

  test('cleans up copies that were cut off', () async {
    await folder.open();
    at('.copying-1').writeAsStringSync('half');

    await folder.open();

    expect(at('.copying-1').existsSync(), isFalse);
  });

  test('moves files, and deletes the folders that empties', () async {
    await folder.open();
    const path = 'Biology/Recordings/Monday.m4a';
    await folder.save(source('one'), path, taken: {});

    final moved = await folder.move(
      path,
      'Cells/Recordings/Monday.m4a',
      taken: {path.toLowerCase()},
    );

    expect(moved, 'Cells/Recordings/Monday.m4a');
    expect(at(moved).readAsStringSync(), 'one');
    expect(Directory(at('Biology').path).existsSync(), isFalse);
  });

  test("moves nothing the user took away or Android won't let it", () async {
    await folder.open();
    const path = 'Biology/Week 1.pdf';
    await folder.save(source('one'), path, taken: {});

    expect(
      await folder.move('Biology/Gone.pdf', 'Cells/Gone.pdf', taken: {}),
      'Biology/Gone.pdf',
    );

    await Process.run('chmod', ['a-w', at('Biology').path]);
    addTearDown(() => Process.run('chmod', ['u+w', at('Biology').path]));
    expect(await folder.move(path, 'Cells/Week 1.pdf', taken: {}), path);
    await folder.delete(path);
    expect(at(path).existsSync(), isTrue);
    expect(Directory(at('Cells').path).existsSync(), isFalse);
  }, skip: Platform.isWindows);

  test("deletes files and empty folders, but not the user's files", () async {
    await folder.open();
    await folder.save(source('one'), 'Biology/Images/Cell.png', taken: {});
    await folder.save(source('two'), 'Physics/Week 1.pdf', taken: {});
    at('Physics/Mine.txt').writeAsStringSync('mine');

    await folder.delete('Biology/Images/Cell.png');
    await folder.delete('Physics/Week 1.pdf');
    await folder.delete('Physics/Gone.pdf');

    expect(Directory(at('Biology').path).existsSync(), isFalse);
    expect(at('Physics/Week 1.pdf').existsSync(), isFalse);
    expect(at('Physics/Mine.txt').existsSync(), isTrue);
  });
}
