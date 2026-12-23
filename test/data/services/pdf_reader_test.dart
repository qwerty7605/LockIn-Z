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
