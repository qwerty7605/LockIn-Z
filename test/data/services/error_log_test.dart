import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/error_log.dart';

void main() {
  late Directory folder;
  late ErrorLog log;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('error_log_test');
    addTearDown(() => folder.deleteSync(recursive: true));
    log = ErrorLog(folder: () async => folder);
  });

  File file() => File('${folder.path}/errors.json');

  test(
    'what was written is read, also after a write that never ended',
    () async {
      expect(await log.read(), isNull);
      await log.write([
        {'kind': 'StateError'},
      ]);
      expect(await log.read(), [
        {'kind': 'StateError'},
      ]);
      // The phone went off halfway.
      File('${file().path}.new').writeAsStringSync('[{"ki');
      expect(await log.read(), hasLength(1));
      await log.write([1, 2]);
      expect(await log.read(), [1, 2]);
      expect(folder.listSync(), hasLength(1));
    },
  );

  test('a file with anything else in it is as good as none', () async {
    for (final bytes in [
      <int>[],
      utf8.encode('[{"kind"'),
      utf8.encode('hello'),
      [0xFF, 0xFE, 0x00],
      List.filled((1 << 20) + 1, 0x20),
    ]) {
      file().writeAsBytesSync(bytes);
      expect(await log.read(), isNull);
    }
    await log.write(const <Object?>[]);
    expect(await log.read(), isEmpty);
  });
}
