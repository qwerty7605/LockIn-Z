import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:lockin_z/data/services/pdf_writer.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/page_export.dart';
import 'package:lockin_z/domain/models/page_image.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../helpers/fonts.dart';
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

/// A PNG image [width] by [height]: red on its left half, see-through on
/// its right.
List<int> _halfRedPng(int width, int height) {
  final image = img.Image(width: width, height: height, numChannels: 4);
  for (var y = 0; y < height; y++) {
    for (var x = 0; x < width; x++) {
      if (x < width / 2) image.setPixelRgba(x, y, 255, 0, 0, 255);
    }
  }
  return img.encodePng(image);
}

/// A JPEG photo stored 32 by 16 pixels, red on its left half and blue on
/// its right, with the EXIF [orientation] tag.
List<int> _redBlueJpeg({int? orientation}) {
  final image = img.Image(width: 32, height: 16);
  for (var y = 0; y < 16; y++) {
    for (var x = 0; x < 32; x++) {
      image.setPixelRgb(x, y, x < 16 ? 255 : 0, 0, x < 16 ? 0 : 255);
    }
  }
  if (orientation != null) image.exif.imageIfd.orientation = orientation;
  return img.encodeJpg(image);
}

bool _isRed(int argb) => (argb >> 16 & 0xFF) > 200 && (argb & 0xFF) < 60;

bool _isBlue(int argb) => (argb & 0xFF) > 200 && (argb >> 16 & 0xFF) < 60;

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

  group('typed text', () {
    TextExport text(
      List<TextExportWord> words, {
      double fontSize = 20,
      double rotation = 0,
      bool bold = false,
      bool italic = false,
      List<PdfShape> behind = const [],
    }) => TextExport(
      bold: bold,
      italic: italic,
      behind: behind,
      words: words,
      font: appFont(),
      fontSize: fontSize,
      color: _red,
      middleX: 100,
      middleY: 100,
      rotation: rotation,
    );

    test('stays text that can be found, with any letters', () async {
      final document = await write([
        PageExport(
          width: 300,
          height: 200,
          texts: [
            text([
              (text: 'Señor', x: 20, baseline: 50),
              (text: 'Жук', x: 100, baseline: 50),
            ]),
          ],
        ),
      ]);

      final found = await document.pages.single.loadText();
      expect(found!.fullText.trim(), matches(r'^Señor\s+Жук$'));
    });

    test('is wider in bold, and leans in italics, and stays text', () async {
      // A big "I" is a bar standing on its line.
      PageExport page({bool bold = false, bool italic = false}) => PageExport(
        width: 200,
        height: 200,
        texts: [
          text(
            [(text: 'I', x: 90, baseline: 130)],
            fontSize: 80,
            bold: bold,
            italic: italic,
          ),
        ],
      );
      final document = await write([
        page(),
        page(bold: true),
        page(italic: true),
      ]);
      Future<List<int>> redOn(PdfPage page, int y) async => [
        for (var x = 70; x < 140; x++)
          if (_isRed(await _pixel(page, x.toDouble(), y.toDouble()))) x,
      ];
      final [plain, bold, italic] = document.pages;

      expect(
        (await redOn(bold, 100)).length,
        greaterThan((await redOn(plain, 100)).length),
      );
      expect(await redOn(plain, 80), await redOn(plain, 120));
      expect(
        (await redOn(italic, 80)).first,
        greaterThan((await redOn(italic, 120)).first),
      );
      for (final page in document.pages) {
        expect((await page.loadText())!.fullText.trim(), 'I');
      }
    });

    test('of a sticky note can be opened in PDF readers', () async {
      await write([
        PageExport(
          width: 200,
          height: 200,
          texts: [
            TextExport(
              words: const [],
              font: appFont(),
              fontSize: 15,
              color: 0xFFFFD54F,
              note: 'Krebs',
              noteSide: 24,
              middleX: 100,
              middleY: 50,
            ),
          ],
        ),
      ]);

      final file = latin1.decode(
        File('${temp.path}/out.pdf').readAsBytesSync(),
      );
      expect(file, matches(RegExp(r'/Subtype\s*/Text\b')));
      expect(file, contains('Krebs'));
      final rect = RegExp(r'/Rect\s*\[([^\]]+)\]').firstMatch(file)![1]!;
      expect(rect.trim().split(RegExp(r'\s+')).map(double.parse), [
        88,
        138,
        112,
        162,
      ]);
    });

    test('stands on its line in its color, turned about its middle', () async {
      // A big "I" is a bar standing on its line.
      PageExport page(double rotation) => PageExport(
        width: 200,
        height: 200,
        texts: [
          text(
            [(text: 'I', x: 90, baseline: 130)],
            fontSize: 80,
            rotation: rotation,
          ),
        ],
      );
      final document = await write([page(0), page(math.pi / 2)]);
      final [upright, turned] = document.pages;

      // Finds the bar's extent along a line of pixels.
      Future<List<int>> redOn(PdfPage page, {int? x, int? y}) async => [
        for (var i = 0; i < 200; i++)
          if (_isRed(
            await _pixel(page, (x ?? i).toDouble(), (y ?? i).toDouble()),
          ))
            i,
      ];

      final across = await redOn(upright, y: 100);
      expect(across, isNotEmpty);
      final down = await redOn(upright, x: across[across.length ~/ 2]);
      expect(down.last, closeTo(129, 1));
      expect(down.length, closeTo(80 * 0.71, 3));
      // Standing on x = 70 after a quarter turn about (100, 100).
      final column = await redOn(turned, x: 100);
      final row = await redOn(turned, y: column[column.length ~/ 2]);
      expect(row.first, closeTo(70, 1));
      expect(row.length, closeTo(down.length, 1));
    });
  });

  test('writes new pages of each size with their ink', () async {
    final document = await write([
      PageExport(width: 200, height: 100, ink: [_square(20, 20, 40, _red)]),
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
          ink: [_square(10, 10, 20, 0xFF0000FF)],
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
          ink: [_square(10, 150, 20, 0xFF00AA00)],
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
        ink: [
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
        ink: [
          PdfShape.lines(line, color: _red, lineWidth: 10, roundEnds: true),
        ],
      ),
    ]);

    final page = document.pages.single;
    expect(await _pixel(page, 50, 50), _red);
    expect(await _pixel(page, 16, 50), _red);
    expect(await _pixel(page, 50, 60), _white);
  });

  String imageFile(String name, List<int> bytes) =>
      (File('${temp.path}/$name')..writeAsBytesSync(bytes)).path;

  ImageExport place(
    String path,
    ImageFormat format,
    double x,
    double y,
    double width,
    double height, {
    ImageCrop crop = ImageCrop.whole,
    double rotation = 0,
  }) => ImageExport(
    path: path,
    format: format,
    crop: crop,
    rotation: rotation,
    x: x,
    y: y,
    width: width,
    height: height,
  );

  test('draws images over the paper and under the ink, see-through where '
      'they are', () async {
    final cutOut = imageFile('cut-out.png', _halfRedPng(40, 20));
    final document = await write([
      PageExport(
        width: 100,
        height: 100,
        paper: [_square(0, 0, 100, 0xFF0000FF)],
        images: [place(cutOut, ImageFormat.png, 10, 10, 80, 40)],
        ink: [_square(20, 20, 10, 0xFF00AA00)],
      ),
    ]);

    final page = document.pages.single;
    expect(await _pixel(page, 40, 40), _red);
    expect(await _pixel(page, 25, 25), 0xFF00AA00);
    // The see-through half shows the paper.
    expect(await _pixel(page, 70, 30), 0xFF0000FF);
    expect(await _pixel(page, 50, 80), 0xFF0000FF);
  });

  test('copies JPEG photos, turned as their EXIF tag says', () async {
    final document = await write([
      PageExport(
        width: 100,
        height: 100,
        images: [
          place(
            imageFile('plain.jpg', _redBlueJpeg()),
            ImageFormat.jpeg,
            10,
            10,
            80,
            40,
          ),
        ],
      ),
      // Tag 6 shows the photo turned a quarter clockwise: 16 by 32, red on
      // top.
      PageExport(
        width: 100,
        height: 100,
        images: [
          place(
            imageFile('turned.jpg', _redBlueJpeg(orientation: 6)),
            ImageFormat.jpeg,
            10,
            10,
            40,
            80,
          ),
        ],
      ),
    ]);

    final plain = document.pages.first;
    expect(_isRed(await _pixel(plain, 30, 30)), isTrue);
    expect(_isBlue(await _pixel(plain, 70, 30)), isTrue);
    final turned = document.pages.last;
    expect(_isRed(await _pixel(turned, 40, 25)), isTrue);
    expect(_isBlue(await _pixel(turned, 20, 75)), isTrue);
  });

  test('puts in only the part of cropped images that shows', () async {
    final document = await write([
      PageExport(
        width: 100,
        height: 100,
        images: [
          // The red half of the cut-out, stretched over the whole frame.
          place(
            imageFile('cut-out.png', _halfRedPng(40, 20)),
            ImageFormat.png,
            10,
            10,
            80,
            40,
            crop: const ImageCrop(0, 0, 0.5, 1),
          ),
          // The bottom half of the photo as it shows, turned: blue.
          place(
            imageFile('turned.jpg', _redBlueJpeg(orientation: 6)),
            ImageFormat.jpeg,
            10,
            55,
            40,
            40,
            crop: const ImageCrop(0, 0.5, 1, 1),
          ),
        ],
      ),
    ]);

    final page = document.pages.single;
    expect(await _pixel(page, 15, 30), _red);
    expect(await _pixel(page, 85, 30), _red);
    expect(_isBlue(await _pixel(page, 30, 60)), isTrue);
    expect(_isBlue(await _pixel(page, 30, 90)), isTrue);
  });

  test('turns images as they are turned on the page', () async {
    final document = await write([
      PageExport(
        width: 100,
        height: 100,
        images: [
          // Its red left half turns to the top.
          place(
            imageFile('cut-out.png', _halfRedPng(40, 20)),
            ImageFormat.png,
            10,
            30,
            80,
            40,
            rotation: math.pi / 2,
          ),
        ],
      ),
    ]);

    final page = document.pages.single;
    expect(await _pixel(page, 50, 25), _red);
    expect(await _pixel(page, 50, 75), _white);
    // Where it was before it turned.
    expect(await _pixel(page, 15, 50), _white);
  });

  test('places images on turned pages where they show', () async {
    final cutOut = imageFile('cut-out.png', _halfRedPng(40, 20));
    final document = await write(
      [
        PageExport(
          width: 100,
          height: 200,
          pdf: _source,
          images: [place(cutOut, ImageFormat.png, 10, 110, 80, 40)],
        ),
      ],
      pdfPaths: {
        'source': sourcePdf([(200, 100)], rotations: [90]),
      },
    );

    final page = document.pages.single;
    expect(await _pixel(page, 30, 130), _red);
    expect(await _pixel(page, 70, 130), _white);
    expect(await _pixel(page, 30, 60), _white);
  });

  test('keeps PDFs with images small', () async {
    final image = img.Image(width: 600, height: 600);
    img.fill(image, color: img.ColorRgb8(30, 120, 200));
    final path = imageFile('flat.png', img.encodePng(image));
    await write([
      PageExport(
        width: 100,
        height: 100,
        images: [place(path, ImageFormat.png, 0, 0, 100, 100)],
      ),
    ]);

    expect(File('${temp.path}/out.pdf').lengthSync(), lessThan(50000));
  });

  test('fails when an image file is gone', () async {
    await expectLater(
      const PdfWriter().write(
        [
          PageExport(
            width: 10,
            height: 10,
            images: [
              place('${temp.path}/gone.png', ImageFormat.png, 0, 0, 5, 5),
            ],
          ),
        ],
        pdfPaths: const {},
        path: '${temp.path}/out.pdf',
      ),
      throwsA(isA<PdfWriteException>()),
    );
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
