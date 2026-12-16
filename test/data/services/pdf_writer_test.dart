import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/pdf_writer.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/page_export.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../helpers/pdf.dart';

const _red = 0xFFFF0000;
const _white = 0xFFFFFFFF;
const _source = PdfPageRef(fileId: 'source', index: 0);

/// A filled square, in points with y going down.
PdfShape _square(
  double left,
  double top,
  double size,
  int color, {
  bool multiply = false,
}) {
  final path = PdfPathBuilder()
    ..moveTo(left, top)
    ..lineTo(left + size, top)
    ..lineTo(left + size, top + size)
    ..lineTo(left, top + size)
    ..closePath();
  return PdfShape.fill(path.build(), color: color, multiply: multiply);
}

/// The color at ([x], [y]) on [page] drawn at a pixel per point, as ARGB.
Future<int> _pixel(PdfPage page, double x, double y) async {
  final image = (await page.render())!;
  try {
    final i = (y.floor() * image.width + x.floor()) * 4;
    final bgra = image.pixels;
    return 0xFF000000 | bgra[i + 2] << 16 | bgra[i + 1] << 8 | bgra[i];
  } finally {
    image.dispose();
  }
}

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
    temp = await Directory.systemTemp.createTemp('pdf_writer_test');
  });

  tearDown(() => temp.delete(recursive: true));

  String sourcePdf(
    List<(double, double)> sizes, {
    List<String?> texts = const [],
    List<int> rotations = const [],
  }) {
    final file = File('${temp.path}/source.pdf')
      ..writeAsBytesSync(minimalPdf(sizes, texts, rotations));
    return file.path;
  }

  Future<PdfDocument> write(
    List<PageExport> pages, {
    Map<String, String> pdfPaths = const {},
  }) async {
    final path = '${temp.path}/out.pdf';
    await const PdfWriter().write(pages, pdfPaths: pdfPaths, path: path);
    final document = await PdfDocument.openFile(path);
    addTearDown(document.dispose);
    return document;
  }

  test('writes new pages of each size with their shapes', () async {
    final document = await write([
      PageExport(width: 200, height: 100, shapes: [_square(20, 20, 40, _red)]),
      const PageExport(width: 300, height: 400),
    ]);

    expect(
      [for (final page in document.pages) (page.width, page.height)],
      [(200, 100), (300, 400)],
    );
    expect(await _pixel(document.pages.first, 40, 40), _red);
    expect(await _pixel(document.pages.first, 150, 80), _white);
  });

  test('copies PDF pages so their text stays text', () async {
    final document = await write(
      [
        PageExport(
          width: 300,
          height: 200,
          pdf: _source,
          shapes: [_square(10, 10, 20, 0xFF0000FF)],
        ),
      ],
      pdfPaths: {
        'source': sourcePdf([(300, 200)], texts: ['Hello']),
      },
    );

    final page = document.pages.single;
    expect((page.width, page.height), (300, 200));
    expect((await page.loadText())!.fullText, contains('Hello'));
    // Where it was drawn, though the page's own drawing moved the origin.
    expect(await _pixel(page, 20, 20), 0xFF0000FF);
  });

  test('draws on turned pages where the ink shows', () async {
    final document = await write(
      [
        PageExport(
          width: 100,
          height: 200,
          pdf: _source,
          shapes: [_square(10, 150, 20, 0xFF00AA00)],
        ),
      ],
      pdfPaths: {
        'source': sourcePdf([(200, 100)], rotations: [90]),
      },
    );

    final page = document.pages.single;
    expect((page.width, page.height), (100, 200));
    expect(await _pixel(page, 20, 160), 0xFF00AA00);
    expect(await _pixel(page, 20, 40), _white);
  });

  test('multiplies highlighter colors with what is under them', () async {
    final document = await write([
      PageExport(
        width: 100,
        height: 100,
        shapes: [
          _square(0, 0, 50, 0xFF000000),
          _square(25, 25, 50, 0x66FFFF00, multiply: true),
        ],
      ),
    ]);

    final page = document.pages.single;
    // Black stays black under it.
    expect(await _pixel(page, 35, 35), 0xFF000000);
    // White turns a see-through yellow: blue drops to 60%.
    final overWhite = await _pixel(page, 65, 65);
    expect(overWhite >> 8, 0xFFFFFF);
    expect(overWhite & 0xFF, closeTo(153, 2));
  });

  test('draws lines with round ends', () async {
    final line =
        (PdfPathBuilder()
              ..moveTo(20, 50)
              ..lineTo(80, 50))
            .build();
    final document = await write([
      PageExport(
        width: 100,
        height: 100,
        shapes: [
          PdfShape.lines(line, color: _red, lineWidth: 10, roundEnds: true),
        ],
      ),
    ]);

    final page = document.pages.single;
    expect(await _pixel(page, 50, 50), _red);
    expect(await _pixel(page, 16, 50), _red);
    expect(await _pixel(page, 50, 60), _white);
  });

  test('fails when a page comes from a PDF it does not have', () async {
    await expectLater(
      const PdfWriter().write(
        [const PageExport(width: 10, height: 10, pdf: _source)],
        pdfPaths: const {},
        path: '${temp.path}/out.pdf',
      ),
      throwsA(isA<PdfWriteException>()),
    );
  });
}
