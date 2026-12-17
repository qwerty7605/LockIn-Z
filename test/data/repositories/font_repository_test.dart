import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/font_repository.dart';
import 'package:lockin_z/data/services/font_store.dart';
import 'package:lockin_z/domain/models/text_font.dart';
import 'package:path/path.dart' as p;

import '../../helpers/fonts.dart';

void main() {
  late Directory temp;
  late FakeGoogleFonts google;
  late List<String> registered;

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('fonts');
    google = FakeGoogleFonts();
    registered = [];
  });
  tearDown(() => temp.delete(recursive: true));

  FontRepository open() => FontRepository(
    FontStore(directory: () async => Directory(p.join(temp.path, 'kept'))),
    googleFonts: google,
    register: (family, _) async => registered.add(family),
  );

  test('downloads and imports fonts, and keeps them', () async {
    final fonts = open();
    final file = File(p.join(temp.path, 'mine.ttf'));
    await file.writeAsBytes(appFont());

    final caveat = await fonts.download('Caveat');
    final mine = await fonts.import(file.path);

    expect(mine, const TextFont.imported('Noto Sans'));
    expect(registered, ['google:Caveat', 'file:Noto Sans']);
    final reopened = open();
    expect(await reopened.fonts(), [caveat, mine]);
    expect(await reopened.ensureReady(mine.key), isTrue);
    await reopened.delete(mine);
    expect(await reopened.fonts(), [caveat]);
  });

  test('refuses files that aren\'t fonts', () async {
    final file = File(p.join(temp.path, 'letter.ttf'));
    await file.writeAsString('Dear sir or madam');
    await expectLater(
      open().import(file.path),
      throwsA(isA<FontImportException>()),
    );
    expect(await open().fonts(), isEmpty);
  });

  test('downloads a missing Google font again, once there is internet, '
      'but not the user\'s own', () async {
    final fonts = open();
    google.error = const SocketException('offline');
    expect(await fonts.ensureReady('google:Kalam'), isFalse);

    google.error = null;
    expect(await fonts.ensureReady('google:Kalam'), isTrue);
    expect(await fonts.ensureReady('google:Kalam'), isTrue);
    expect(await fonts.ensureReady('file:Mine'), isFalse);
    expect(await fonts.ensureReady('../evil'), isFalse);
    expect(google.downloads, ['Kalam']);
  });

  test('gives the app\'s own font when there is no other', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    expect(await open().bytesOf(null), appFont());
    expect(await open().bytesOf('file:Gone'), appFont());
  });
}
