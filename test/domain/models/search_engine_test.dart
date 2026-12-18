import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/search_engine.dart';

void main() {
  group('webAddressFor', () {
    test('searches for words', () {
      expect(
        webAddressFor('krebs cycle', SearchEngine.google),
        Uri.parse('https://www.google.com/search?q=krebs+cycle'),
      );
      expect(
        webAddressFor('photosynthesis', SearchEngine.duckDuckGo),
        Uri.parse('https://duckduckgo.com/?q=photosynthesis'),
      );
      expect(
        webAddressFor('mitosis', SearchEngine.bing),
        Uri.parse('https://www.bing.com/search?q=mitosis'),
      );
      expect(
        webAddressFor('Krebs cycle', SearchEngine.wikipedia),
        Uri.parse('https://en.wikipedia.org/w/index.php?search=Krebs+cycle'),
      );
    });

    test('keeps what was typed safe in the address', () {
      final url = webAddressFor('C++ & "pointers"?', SearchEngine.google)!;
      expect(url.queryParameters['q'], 'C++ & "pointers"?');
    });

    test('opens web addresses, adding https:// when missing', () {
      expect(
        webAddressFor('khanacademy.org', SearchEngine.google),
        Uri.parse('https://khanacademy.org'),
      );
      expect(
        webAddressFor(
          ' en.wikipedia.org/wiki/Krebs_cycle ',
          SearchEngine.google,
        ),
        Uri.parse('https://en.wikipedia.org/wiki/Krebs_cycle'),
      );
      expect(
        webAddressFor('http://example.com/a?b=c', SearchEngine.google),
        Uri.parse('http://example.com/a?b=c'),
      );
      expect(
        webAddressFor('HTTPS://Example.com', SearchEngine.google)?.host,
        'example.com',
      );
    });

    test('searches for what only looks a little like an address', () {
      for (final typed in ['3.14', 'e.g.', 'U.S.', 'C++', 'a@b.com', 'x.y1']) {
        expect(
          webAddressFor(typed, SearchEngine.google)?.host,
          'www.google.com',
          reason: typed,
        );
      }
    });

    test('is null when nothing is typed', () {
      expect(webAddressFor('   ', SearchEngine.google), isNull);
    });
  });

  group('queryIn', () {
    test("finds what was searched for on the engine's results", () {
      for (final engine in SearchEngine.values) {
        expect(engine.queryIn(engine.results('cell wall')), 'cell wall');
      }
      expect(
        SearchEngine.google.queryIn(
          Uri.parse('https://google.com/search?q=atp&sca_esv=1'),
        ),
        'atp',
      );
      expect(
        SearchEngine.bing.queryIn(
          Uri.parse('https://m.bing.com/search?q=atp'),
        ),
        'atp',
      );
    });

    test('is null for other pages', () {
      expect(
        SearchEngine.google.queryIn(Uri.parse('https://www.google.com/')),
        isNull,
      );
      expect(
        SearchEngine.google.queryIn(
          SearchEngine.bing.results('cell'),
        ),
        isNull,
      );
      expect(
        SearchEngine.google.queryIn(
          Uri.parse('https://www.google.com/search?q=%20'),
        ),
        isNull,
      );
    });
  });

  test('named falls back to Google', () {
    expect(SearchEngine.named('bing'), SearchEngine.bing);
    expect(SearchEngine.named('altavista'), SearchEngine.google);
    expect(SearchEngine.named(null), SearchEngine.google);
  });
}
