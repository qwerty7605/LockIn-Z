import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/app_files.dart';
import 'package:lockin_z/data/services/file_sizes.dart';
import 'package:path/path.dart' as p;

void main() {
  late Directory root;
  late AppFiles files;

  Future<void> write(String path, int size) async {
    final file = File(p.join(root.path, path));
    await file.parent.create(recursive: true);
    await file.writeAsBytes(List.filled(size, 0));
  }

  setUp(() async {
    root = await Directory.systemTemp.createTemp('app');
    files = AppFiles(
      root: () async => root,
      temporary: () async => Directory(p.join(root.path, 'cache')),
    );
  });

  tearDown(() => root.delete(recursive: true));

  test('finds every file, in folders in folders too', () async {
    await write('files/pdfs/lecture.pdf', 300);
    await write('app_flutter/lockin_z.sqlite', 100);
    await write('empty.txt', 0);
    // Leads out of the app's folder.
    await Link(p.join(root.path, 'lib')).create('/');

    expect(await files.sizes(), {
      p.join('files', 'pdfs', 'lecture.pdf'): 300,
      p.join('app_flutter', 'lockin_z.sqlite'): 100,
      'empty.txt': 0,
    });
  });

  test('deletes files made to share, and nothing else', () async {
    await write('files/pdfs/lecture.pdf', 300);
    await write('cache/exports/Biology.pdf', 20);
    await write('cache/notebook-files/Biology.lockinz', 10);
    await write('cache/other', 5);
    expect(await files.sharedSize(), 30);

    await files.deleteShared();

    expect(await files.sharedSize(), 0);
    expect((await files.sizes()).values, unorderedEquals([300, 5]));
    // Again, with none there.
    await files.deleteShared();
  });

  test('a folder that is not there has no files', () async {
    expect(await fileSizesIn(p.join(root.path, 'gone')), isEmpty);
  });
}
