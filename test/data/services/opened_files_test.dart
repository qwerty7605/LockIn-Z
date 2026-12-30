import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/opened_files.dart';
import 'package:lockin_z/domain/models/opened_file.dart';

import '../../helpers/hostile_notebook.dart';

void main() {
  test('reads what Android passes on', () async {
    final temp = await Directory.systemTemp.createTemp('opened_files_test');
    addTearDown(() => temp.delete(recursive: true));
    final pdf = File('${temp.path}/Lesson.pdf')..writeAsStringSync('%PDF-1.7');

    final sent = await OpenedFiles.sentFrom({
      'files': [
        {'path': pdf.path, 'name': 'Lesson.pdf'},
        {'path': '${temp.path}/gone', 'name': 'gone'},
        {'path': 3},
        'nothing',
      ],
      'failed': 2,
      'noRoom': true,
      'leftOut': 4,
    });

    expect(sent.files, hasLength(2));
    expect(sent.files.first.path, pdf.path);
    expect(sent.files.first.name, 'Lesson.pdf');
    expect(sent.of(FileKind.pdf), [sent.files.first]);
    expect(sent.of(FileKind.unknown), [sent.files.last]);
    expect((sent.failed, sent.noRoom, sent.leftOut), (2, true, 4));

    final failed = await OpenedFiles.sentFrom({'failed': 1});
    expect(failed.files, isEmpty);
    expect((failed.failed, failed.noRoom, failed.leftOut), (1, false, 0));
  });

  test('makes names fit to show', () async {
    Future<String> shown(String name) async => (await OpenedFiles.sentFrom({
      'files': [
        {'path': '/none', 'name': name},
      ],
    })).files.single.name;

    expect(await shown('photo\u202Egnp.exe'), 'photognp.exe');
    expect(await shown('\u200B\u200B'), 'Shared file');
    expect(await shown('a' * 9000), hasLength(200));
    for (final text in hostileTexts.values) {
      final name = await shown(text);
      expect(name, isNotEmpty);
      expect(name.length, lessThanOrEqualTo(200));
    }
  });

  test('has none where no other app can send any', () async {
    final files = OpenedFiles();
    expect(await files.take(), isNull);
    await files.giveUp();
    await files.done();
  });
}
