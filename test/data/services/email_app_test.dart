import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/email_app.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('lockin_z/email');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  late Directory folder;

  /// What Android was asked to write, in order.
  late List<Map<Object?, Object?>> asked;

  /// What it answers: whether there's an email app.
  late bool isThere;

  setUp(() {
    folder = Directory.systemTemp.createTempSync('email_app_test');
    asked = [];
    isThere = true;
    messenger.setMockMethodCallHandler(channel, (call) async {
      asked.add(call.arguments as Map);
      return isThere;
    });
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    folder.deleteSync(recursive: true);
  });

  Future<bool> write(
    EmailApp app, [
    List<(String, Uint8List)> pictures = const [],
  ]) => app.write(
    to: 'help@example.com',
    subject: 'A problem',
    text: 'It broke',
    pictures: pictures,
  );
  List<String> files() => [
    for (final file in folder.listSync(recursive: true))
      if (file is File) p.relative(file.path, from: folder.path),
  ]..sort();

  test('its pictures are files the email app can read, until the next '
      'message', () async {
    final app = EmailApp(folder: () async => folder, isAndroid: true);
    expect(
      await write(app, [
        ('Problem 1.png', Uint8List.fromList([1, 2])),
        ('Problem 2.jpg', Uint8List.fromList([3])),
      ]),
      isTrue,
    );
    expect(asked.single, {
      'to': 'help@example.com',
      'subject': 'A problem',
      'text': 'It broke',
      'pictures': [
        p.join(folder.path, 'reports', 'Problem 1.png'),
        p.join(folder.path, 'reports', 'Problem 2.jpg'),
      ],
    });
    expect(files(), ['reports/Problem 1.png', 'reports/Problem 2.jpg']);
    expect(
      File(p.join(folder.path, 'reports', 'Problem 1.png')).readAsBytesSync(),
      [1, 2],
    );

    // They're the user's, so they don't pile up.
    expect(await write(app), isTrue);
    expect(asked.last['pictures'], isEmpty);
    expect(files(), isEmpty);
  });

  test('it says so when there is none', () async {
    isThere = false;
    expect(
      await write(EmailApp(folder: () async => folder, isAndroid: true)),
      isFalse,
    );
    // Other systems share it instead, for now.
    asked.clear();
    final elsewhere = EmailApp(folder: () async => folder, isAndroid: false);
    expect(await write(elsewhere, [('1.png', Uint8List(1))]), isFalse);
    expect(asked, isEmpty);
    expect(files(), isEmpty);
  });
}
