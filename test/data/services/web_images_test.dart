import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lockin_z/data/services/web_images.dart';

import '../../helpers/sign_in_page.dart';

void main() {
  late Directory folder;

  setUp(() => folder = Directory.systemTemp.createTempSync('web_images'));
  tearDown(() => folder.deleteSync(recursive: true));

  WebImages images(MockClientHandler answer) => WebImages(
    newClient: () => MockClient(answer),
    directory: () async => Directory('${folder.path}/web'),
  );

  test('downloads a picture as the browser would', () async {
    late http.BaseRequest asked;
    final web = images((request) async {
      asked = request;
      return http.Response.bytes(
        [1, 2, 3],
        200,
        headers: {'content-type': 'image/png'},
      );
    });

    final file = await web.download(
      'https://upload.example.org/pictures/Krebs%20cycle.png',
      page: Uri.parse('https://en.example.org/wiki/Krebs_cycle'),
      userAgent: 'Browser/1',
    );

    expect(file.name, 'Krebs cycle.png');
    expect(File(file.path).readAsBytesSync(), [1, 2, 3]);
    expect(asked.headers['User-Agent'], 'Browser/1');
    expect(asked.headers['Referer'], 'https://en.example.org/');
  });

  test('names pictures without a name by their type', () async {
    final web = images(
      (_) async => http.Response.bytes(
        [1],
        200,
        headers: {'content-type': 'image/jpeg; charset=binary'},
      ),
    );

    final file = await web.download('https://example.org/thumb?id=7');

    expect(file.name, 'Web picture.jpg');
  });

  test('keeps two pictures with the same name apart', () async {
    var next = 0;
    final web = images((_) async => http.Response.bytes([next++], 200));

    final first = await web.download('https://example.org/a/x.png');
    final second = await web.download('https://example.org/b/x.png');

    expect(first.path, isNot(second.path));
    expect(File(first.path).readAsBytesSync(), [0]);
    expect(File(second.path).readAsBytesSync(), [1]);
  });

  test('reads pictures written into the page', () async {
    final web = images((_) async => fail('Nothing to download'));
    final png = base64Encode([137, 80, 78, 71]);

    final file = await web.download('data:image/png;base64,$png');

    expect(file.name, 'Web picture.png');
    expect(File(file.path).readAsBytesSync(), [137, 80, 78, 71]);
  });

  test("refuses what isn't a picture", () async {
    final web = images(
      (_) async => http.Response(
        '<html></html>',
        200,
        headers: {'content-type': 'text/html'},
      ),
    );

    await expectLater(
      web.download('https://example.org/page'),
      throwsA(isA<WebImageException>()),
    );
    await expectLater(
      web.download('data:text/plain;base64,aGk='),
      throwsA(isA<WebImageException>()),
    );
    for (final source in [
      'file:///data/secret.png',
      'content://io.github.qwerty7605.lockin_z/secret.png',
      // Anyone on the same Wi-Fi could change it.
      'http://example.org/x.png',
      'data:image/png;base64,not base64!',
      'data:image/png;base64',
      'data:,',
      '',
      'https://[',
    ]) {
      await expectLater(
        web.download(source),
        throwsA(isA<WebImageException>()),
        reason: source,
      );
    }
  });

  test('says when the website refuses', () async {
    final web = images((_) async => http.Response('', 403));

    await expectLater(
      web.download('https://example.org/x.png'),
      throwsA(isA<WebImageException>()),
    );
  });

  test('says when it gets no answer', () async {
    final web = images((_) async => throw http.ClientException('offline'));

    await expectLater(
      web.download('https://example.org/x.png'),
      throwsA(isA<WebImageException>()),
    );
  });

  test('says when the Wi-Fi wants a sign-in first', () async {
    final web = WebImages(
      directory: () async => Directory('${folder.path}/web'),
    );

    await expectLater(
      web.download('${await signInPage()}/x.png'),
      throwsA(isA<WebImageException>()),
    );
  });

  test('refuses pictures that are too big', () async {
    final web = WebImages(
      newClient: () => MockClient.streaming(
        (_, _) async => http.StreamedResponse(
          Stream.value([0]),
          200,
          contentLength: WebImages.maxBytes + 1,
        ),
      ),
      directory: () async => Directory('${folder.path}/web'),
    );

    await expectLater(
      web.download('https://example.org/huge.png'),
      throwsA(isA<WebImageException>()),
    );
  });

  test('nameFor makes names safe', () {
    expect(
      WebImages.nameFor(Uri.parse('https://x.org/a%2Fb.png'), null),
      'a-b.png',
    );
    expect(
      WebImages.nameFor(Uri.parse('https://x.org/.png'), 'image/png'),
      'Web picture.png',
    );
    expect(
      WebImages.nameFor(Uri.parse('https://x.org/run.exe'), 'image/gif'),
      'Web picture.gif',
    );
    expect(WebImages.nameFor(Uri.parse('https://x.org/'), null), 'Web picture');
    // "photoexe.png" as it would show.
    expect(
      WebImages.nameFor(
        Uri.parse('https://x.org/photo%E2%80%AEgnp.exe'),
        'image/png',
      ),
      'Web picture.png',
    );
    expect(
      WebImages.nameFor(Uri.parse('https://x.org/a%00%E2%80%AEb.png'), null),
      'ab.png',
    );
    // Its name in letters of another kind.
    expect(
      WebImages.nameFor(Uri.parse('https://x.org/caf%E9.png'), 'image/png'),
      'Web picture.png',
    );
  });
}
