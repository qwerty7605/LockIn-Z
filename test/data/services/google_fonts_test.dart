import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lockin_z/data/services/google_fonts.dart';

void main() {
  test('finds the file in the styles, and downloads it', () async {
    final asked = <Uri>[];
    final fonts = GoogleFonts(
      newClient: () => MockClient((request) async {
        asked.add(request.url);
        return request.url.host == 'fonts.googleapis.com'
            ? http.Response(
                "@font-face { src: url(https://fonts.gstatic.com/s/a.ttf) "
                "format('truetype'); }",
                200,
              )
            : http.Response.bytes([1, 2, 3], 200);
      }),
    );

    expect(await fonts.download('Patrick Hand', onlyFor: 'Pat'), [1, 2, 3]);
    expect(asked.first.queryParameters, {
      'family': 'Patrick Hand',
      'text': 'Pat',
    });
    expect(asked.last.toString(), 'https://fonts.gstatic.com/s/a.ttf');
  });

  test('says when there is no such font', () async {
    final fonts = GoogleFonts(
      newClient: () => MockClient((_) async => http.Response('', 400)),
    );
    await expectLater(
      fonts.download('Nope'),
      throwsA(isA<NoSuchFontException>()),
    );
  });
}
