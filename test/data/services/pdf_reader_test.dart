import 'dart:io';
import 'dart:ui';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/pdf_reader.dart';
import 'package:path/path.dart' as p;
import 'package:pdfrx/pdfrx.dart';

import '../../helpers/pdf.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory temp;

  setUpAll(() async {
    // pdfrx would otherwise ask the platform for a cache folder.
    Pdfrx.cacheDirectoryPath = (await Directory.systemTemp.createTemp(
      'pdfrx_cache',
    )).path;
  });

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('pdf_reader_test');
  });

  tearDown(() => temp.delete(recursive: true));

  test('draws a page as a PNG image', () async {
    final path = p.join(temp.path, 'a.pdf');
    File(path).writeAsBytesSync(minimalPdf(const [(200, 100)]));
    final pdf = await const PdfReader().open(path);
    addTearDown(pdf.close);

    final png = await pdf.pages.single.drawPng(2.5);

    expect(png.sublist(0, 8), [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A]);
    // The image header's width and height.
    final header = ByteData.sublistView(png, 16, 24);
    expect((header.getUint32(0), header.getUint32(4)), (500, 250));
  });

  group('a page drawn into memory', () {
    /// How a page looks at [x] and [y]: blue, green, red and how solid.
    List<int> colorAt(PagePixels picture, int x, int y) {
      final at = (y * picture.width + x) * 4;
      return picture.pixels.sublist(at, at + 4);
    }

    const red = [0, 0, 255, 255];
    const white = [255, 255, 255, 255];

    /// A page whose left half is red, 200 by 100 points as it shows, though
    /// the PDF may have it lying on its side.
    Future<OpenPdfPage> halfRedPage({bool onItsSide = false}) async {
      final path = p.join(temp.path, 'red.pdf');
      File(path).writeAsBytesSync(
        pdfOf([
          '<< /Type /Catalog /Pages 2 0 R >>',
          '<< /Type /Pages /Count 1 /Kids [3 0 R] >>',
          '<< /Type /Page /Parent 2 0 R /Contents 4 0 R '
              '${onItsSide ? '/MediaBox [0 0 100 200] /Rotate 90' : '/MediaBox [0 0 200 100]'} >>',
          // Turned clockwise, what's at the bottom comes to the left.
          pdfStream('1 0 0 rg 0 0 100 100 re f'),
        ]),
      );
      final pdf = await const PdfReader().open(path);
      addTearDown(pdf.close);
      return pdf.pages.single;
    }

    for (final onItsSide in [false, true]) {
      final how = onItsSide ? ', from a PDF that turns it' : '';
      test('looks as it shows, or is turned if asked$how', () async {
        final page = await halfRedPage(onItsSide: onItsSide);
        expect(page.size, const Size(200, 100));

        final whole = Offset.zero & page.size;
        final onItsEnd = Offset.zero & page.size.flipped;
        final upright = (await page.drawPixels(whole, 2))!;
        expect((upright.width, upright.height), (400, 200));
        expect(upright.pixels, hasLength(400 * 200 * 4));
        expect(colorAt(upright, 20, 100), red);
        expect(colorAt(upright, 380, 100), white);

        // What's on the left comes to the top, the right and the bottom.
        final once = (await page.drawPixels(onItsEnd, 2, quarterTurns: 1))!;
        expect((once.width, once.height), (200, 400));
        expect(colorAt(once, 100, 20), red);
        expect(colorAt(once, 100, 380), white);
        final twice = (await page.drawPixels(whole, 2, quarterTurns: 2))!;
        expect((twice.width, twice.height), (400, 200));
        expect(colorAt(twice, 380, 100), red);
        expect(colorAt(twice, 20, 100), white);
        final thrice = (await page.drawPixels(onItsEnd, 2, quarterTurns: 3))!;
        expect((thrice.width, thrice.height), (200, 400));
        expect(colorAt(thrice, 100, 380), red);
        expect(colorAt(thrice, 100, 20), white);

        // A strip across the middle, with where red ends in its middle.
        final strip = (await page.drawPixels(
          const Rect.fromLTWH(0, 90, 100, 20),
          2,
          quarterTurns: 1,
        ))!;
        expect((strip.width, strip.height), (200, 40));
        expect(strip.pixels, hasLength(200 * 40 * 4));
        expect(colorAt(strip, 100, 5), red);
        expect(colorAt(strip, 100, 35), white);
      });
    }

    test('is nothing when it takes too long, or has no pixels', () async {
      final path = p.join(temp.path, 'endless.pdf');
      File(path).writeAsBytesSync(_endlessPdf());
      final pdf = await const PdfReader(longestDrawing: Duration(seconds: 1))
          .open(path);
      addTearDown(pdf.close);

      const whole = Rect.fromLTWH(0, 0, 612, 792);
      expect(await pdf.pages.first.drawPixels(whole, 1), isNull);
      expect(await pdf.pages.last.drawPixels(whole, 1), isNotNull);
      expect(await pdf.pages.last.drawPixels(whole, 0.0001), isNull);
    });
  });

  test('says how much of a page its pictures cover', () async {
    /// [draws] puts a picture on a page of 200 by 100 points.
    Future<double> shareOf(String draws, {String more = ''}) async {
      final path = p.join(temp.path, 'pictures.pdf');
      File(path).writeAsBytesSync(
        pdfOf([
          '<< /Type /Catalog /Pages 2 0 R >>',
          '<< /Type /Pages /Count 1 /Kids [3 0 R] >>',
          '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 200 100] $more '
              '/Resources << /XObject << /Im 5 0 R >> >> /Contents 4 0 R >>',
          pdfStream(draws),
          pdfStream(
            [0],
            about:
                '/Type /XObject /Subtype /Image /Width 1 /Height 1 '
                '/ColorSpace /DeviceGray /BitsPerComponent 8',
          ),
        ]),
      );
      final pdf = await const PdfReader().open(path);
      try {
        return await pdf.pages.single.pictureShare();
      } finally {
        await pdf.close();
      }
    }

    const whole = 'q 200 0 0 100 0 0 cm /Im Do Q ';
    const quarter = 'q 100 0 0 50 0 0 cm /Im Do Q ';
    expect(await shareOf('0 0 200 100 re f'), 0);
    expect(await shareOf(whole), closeTo(1, 0.01));
    expect(await shareOf(quarter), closeTo(0.25, 0.01));
    expect(await shareOf(quarter, more: '/Rotate 90'), closeTo(0.25, 0.01));
    // In strips, as some scanners save a page.
    expect(
      await shareOf(
        [
          for (var strip = 0; strip < 10; strip++)
            'q 200 0 0 10 0 ${strip * 10} cm /Im Do Q ',
        ].join(),
      ),
      closeTo(1, 0.01),
    );
    // What's off the page doesn't count, nor what's under another picture.
    expect(
      await shareOf('q 200 0 0 100 150 0 cm /Im Do Q '),
      closeTo(0.25, 0.01),
    );
    expect(await shareOf(whole * 3), 1);
  });

  test('reads links to pages and to websites', () async {
    final path = p.join(temp.path, 'links.pdf');
    File(path).writeAsBytesSync(_pdfWithLinks());
    final pdf = await const PdfReader().open(path);
    addTearDown(pdf.close);

    final links = await pdf.pages.first.links();

    expect(links, hasLength(2));
    final toPage = links.firstWhere((link) => link.page != null);
    expect(toPage.page, 1);
    expect(toPage.url, isNull);
    expect(toPage.areas.single, const Rect.fromLTRB(10, 50, 110, 100));
    final toWebsite = links.firstWhere((link) => link.url != null);
    expect(toWebsite.url, Uri.parse('https://example.com/'));
    expect(await pdf.pages.last.links(), isEmpty);
  });

  test('gives up drawing a page that never ends', () async {
    final path = p.join(temp.path, 'endless.pdf');
    File(path).writeAsBytesSync(_endlessPdf());
    final pdf = await const PdfReader(longestDrawing: Duration(seconds: 1))
        .open(path);
    addTearDown(pdf.close);

    final drawn = pdf.pages.first.draw(const Rect.fromLTWH(0, 0, 612, 792), 1);

    expect(await drawn.image, isNull);
    // The others still work.
    final other = pdf.pages.last.draw(const Rect.fromLTWH(0, 0, 612, 792), 1);
    final image = await other.image;
    expect((image!.width, image.height), (612, 792));
    image.dispose();
  });
}

/// Two pages: the first draws a big picture very small and very often, which
/// takes hours, though the file is small. The second is blank.
Uint8List _endlessPdf() {
  const side = 4000;
  return pdfOf([
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Count 2 /Kids [3 0 R 4 0 R] >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] '
        '/Resources << /XObject << /Im 6 0 R >> >> /Contents 5 0 R >>',
    '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 612 792] >>',
    pdfStream('q 6 0 0 6 9 9 cm /Im Do Q\n' * 200000),
    pdfStream(
      zlib.encode(Uint8List(side * side)),
      about:
          '/Type /XObject /Subtype /Image /Width $side /Height $side '
          '/ColorSpace /DeviceGray /BitsPerComponent 8 /Filter /FlateDecode',
    ),
  ]);
}

/// Two pages, 200 by 800 points; the first has a link to the second at the
/// top left, and one to a website at the bottom.
Uint8List _pdfWithLinks() => pdfOf([
  '<< /Type /Catalog /Pages 2 0 R >>',
  '<< /Type /Pages /Count 2 /Kids [3 0 R 4 0 R] >>',
  '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 200 800] '
      '/Annots [5 0 R 6 0 R] >>',
  '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 200 800] >>',
  '<< /Type /Annot /Subtype /Link /Rect [10 700 110 750] '
      '/Border [0 0 0] /Dest [4 0 R /Fit] >>',
  '<< /Type /Annot /Subtype /Link /Rect [10 10 190 30] '
      '/A << /S /URI /URI (https://example.com/) >> >>',
]);
