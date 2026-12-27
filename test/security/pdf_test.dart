// Trying this much takes a while, and longer beside other tests.
@Timeout(Duration(minutes: 5))
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';
import 'dart:ui';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/data/repositories/pdf_scan_words_repository.dart';
import 'package:lockin_z/data/services/pdf_reader.dart';
import 'package:lockin_z/data/services/pdf_store.dart';
import 'package:lockin_z/data/services/text_scanner.dart';
import 'package:lockin_z/domain/models/outside_values.dart';
import 'package:lockin_z/domain/models/schedule_reading.dart';
import 'package:path/path.dart' as p;
import 'package:pdfrx/pdfrx.dart';

import '../helpers/pdf.dart';

/// PDFs come from anywhere. PDFium, which reads them, is made to stand
/// anything; these are for what the app does with what it says.
///
/// PDFs that take all the memory, or never end inside PDFium, can't be tried
/// here: they'd end the tests too. The app leaves those out once they've
/// closed it; see `pdf_readings_test.dart`.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const catalog = '<< /Type /Catalog /Pages 2 0 R >>';
  const pages = '<< /Type /Pages /Count 1 /Kids [3 0 R] >>';
  const font = '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>';
  String page({
    String box = '0 0 612 792',
    String resources = '/Font << /F1 5 0 R >>',
    String more = '',
  }) =>
      '<< /Type /Page /Parent 2 0 R /MediaBox [$box] '
      '/Resources << $resources >> /Contents 4 0 R $more >>';

  /// A PDF of one page that draws [content].
  Uint8List draws(
    String content, {
    String box = '0 0 612 792',
    String resources = '/Font << /F1 5 0 R >>',
    String more = '',
    List<Object> others = const [],
  }) => pdfOf([
    catalog,
    pages,
    page(box: box, resources: resources, more: more),
    pdfStream(content),
    font,
    ...others,
  ]);
  Uint8List form(String content, String resources, {String more = ''}) =>
      pdfStream(
        content,
        about:
            '/Type /XObject /Subtype /Form /BBox [0 0 612 792] $more '
            '/Resources << $resources >>',
      );

  final good = draws('BT /F1 24 Tf 100 700 Td (Good page) Tj ET 0 0 m 9 9 l S');
  final random = Random(7);
  final traps = <String, Uint8List>{
    'nothing at all': Uint8List(0),
    'only noise': Uint8List.fromList([
      ...'%PDF-1.7\n'.codeUnits,
      for (var i = 0; i < 100000; i++) random.nextInt(256),
    ]),
    for (var i = 1; i < 8; i++)
      '$i eighths of a PDF': good.sublist(0, good.length * i ~/ 8),
    for (var i = 0; i < 25; i++)
      'a PDF damaged at ${i + 1} places': Uint8List.fromList(good)
        ..setAll(random.nextInt(good.length - i - 1), [
          for (var j = 0; j <= i; j++) random.nextInt(256),
        ]),
    'pages in themselves': pdfOf([
      catalog,
      '<< /Type /Pages /Count 5 /Kids [2 0 R 2 0 R] >>',
    ]),
    for (final count in ['2000000000', '-5', '(five)'])
      '$count pages, it says': pdfOf([
        catalog,
        '<< /Type /Pages /Count $count /Kids [3 0 R] >>',
        page(),
        pdfStream('0 0 m 9 9 l S'),
        font,
      ]),
    for (final box in [
      '0 0 0 0',
      '0 0 1e30 1e30',
      '0 0 99999999 99999999',
      '500 500 0 0',
      '0 0 14400 1',
      '0 0 1 14400',
      'x y z w',
      '0 0 0.0001 0.0001',
      '-2147483648 -2147483648 2147483647 2147483647',
      '0 0 612',
    ])
      'a page of [$box]': draws('0 0 m 9 9 l S', box: box),
    'pages turned halfway': draws('0 0 m 9 9 l S', more: '/Rotate 45'),
    'a page in huge units': draws('0 0 m 9 9 l S', more: '/UserUnit 75000'),
    'lists in lists': draws('', more: '/X ${'[' * 100000}${']' * 100000}'),
    'a drawing in itself': draws(
      '/A Do',
      resources: '/XObject << /A 6 0 R >>',
      others: [form('/A Do 0 0 m 9 9 l S', '/XObject << /A 6 0 R >>')],
    ),
    'a drawing 300 deep': draws(
      '/A Do',
      resources: '/XObject << /A 6 0 R >>',
      others: [
        for (var i = 7; i < 307; i++)
          form(
            '/A Do 0 0 9 9 re f',
            '/XObject << /A $i 0 R >>',
            more: '/Group << /S /Transparency /I true >>',
          ),
        form('0 0 9 9 re f', ''),
      ],
    ),
    'dashes too small to see': draws(
      '[0.0001 0.0001] 0 d 0.1 w 0 0 m 612 792 l S',
    ),
    'letters of any size': draws(
      'BT /F1 1e30 Tf 1e30 -1e30 Td (far) Tj /F1 0 Tf (zero) Tj '
      '/F1 -5 Tf (minus) Tj ET 1e38 0 0 1e38 1e38 1e38 cm (x) Tj',
    ),
    'half an emoji': pdfOf([
      catalog,
      pages,
      page(),
      pdfStream('BT /F1 24 Tf 100 100 Td (AABBCCAC) Tj ET'),
      '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica '
          '/ToUnicode 6 0 R >>',
      pdfStream(
        '/CIDInit /ProcSet findresource begin begincmap '
        '1 begincodespacerange <00> <ff> endcodespacerange '
        '3 beginbfchar <41> <d83e> <42> <0000> <43> <${'0041' * 5000}> '
        'endbfchar endcmap end',
      ),
    ]),
    'links to what is not a website': draws(
      '',
      more:
          '/Annots [${['/URI (javascript:alert\\(1\\))', '/URI (file:///data/data/x)', '/URI (intent:#Intent;component=a/b;end)', '/URI (https://${'a' * 300000}.com)', '/URI <ffffffff>', '/URI (\\377\\376\\000\\330)'].map((url) => '<< /Type /Annot /Subtype /Link /Rect [0 0 50 50] '
              '/A << /S /URI $url >> >>').join(' ')} '
          '<< /Type /Annot /Subtype /Link /Rect [0 0 1e30 9] '
          '/Dest [99999999 /XYZ 0 0 0] >> '
          '<< /Type /Annot /Subtype /Link /Rect [x y z w] '
          '/A << /S /Launch /F (/system/bin/sh) >> >>]',
    ),
    'a page of 20,000 pictures': draws(
      'q 9 0 0 9 9 9 cm /Im Do Q ' * 20000,
      resources: '/XObject << /Im 6 0 R >>',
      others: [_dot],
    ),
    'pictures of any size': draws(
      '1e30 0 0 1e30 -1e30 -1e30 cm /Im Do 0 0 0 0 0 0 cm /Im Do '
      '1e38 1e38 1e38 1e38 1e38 1e38 cm /Im Do',
      resources: '/XObject << /Im 6 0 R >>',
      others: [_dot],
    ),
    'a lock': pdfOf([
      catalog,
      pages,
      page(),
      pdfStream(''),
      font,
      '<< /Filter /Standard /V 2 /R 3 /Length 128 /P -44 '
          '/O <${'11' * 32}> /U <${'22' * 32}> >>',
    ], more: '/Encrypt 6 0 R /ID [<00> <00>] '),
    'a program that never ends': pdfOf([
      '<< /Type /Catalog /Pages 2 0 R '
          '/OpenAction << /S /JavaScript /JS (while\\(true\\){}) >> >>',
      pages,
      page(),
      pdfStream(''),
      font,
    ]),
  };

  late Directory temp;

  setUpAll(() async {
    // pdfrx would otherwise ask the platform for a cache folder.
    Pdfrx.cacheDirectoryPath = (await Directory.systemTemp.createTemp(
      'pdfrx_cache',
    )).path;
  });

  setUp(() async {
    temp = await Directory.systemTemp.createTemp('hostile_pdfs');
  });

  tearDown(() => temp.delete(recursive: true));

  test('any PDF is refused, or read to the end', () async {
    const reader = PdfReader(longestDrawing: Duration(seconds: 10));
    final refused = <String>{};
    for (final MapEntry(key: name, value: bytes) in traps.entries) {
      final path = (File(
        p.join(temp.path, 'a.pdf'),
      )..writeAsBytesSync(bytes)).path;
      try {
        final sizes = await reader.pageSizes(path);
        final texts = await reader.pageTexts(path);
        expect(texts.length, sizes.length, reason: name);
        final pdf = await reader.open(path);
        for (final page in pdf.pages.take(3)) {
          final shown = Rect.fromLTWH(
            0,
            0,
            612,
            792,
          ).intersect(Offset.zero & page.size);
          (await page.draw(shown, 0.5).image)?.dispose();
          await page.letterBoxes();
          if (await page.words() case (:final text, :final at)?) {
            // Only where it can be shown.
            for (var i = 0; i < min(text.length, 200); i++) {
              final place = at(i, i + 5);
              expect(place?.isFinite ?? true, isTrue, reason: name);
            }
            expect(at(text.length, text.length + 9), isNull, reason: name);
          }
          expect(await page.pictureShare(), inInclusiveRange(0, 1));
          for (final link in await page.links()) {
            // Those it can't make sense of have neither.
            expect(link.page ?? link.url, isNotNull, reason: name);
          }
        }
        await pdf.close();
      } on Exception {
        // The app says that it can't read it.
        refused.add(name);
      }
    }
    expect(refused, containsAll(['nothing at all', 'only noise', 'a lock']));
    expect(refused.length, lessThan(traps.length ~/ 2));
  });

  test('any page is drawn small enough to read its words', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final pdfs = PdfRepository(
      db,
      PdfStore(directory: () async => Directory(p.join(temp.path, 'pdfs'))),
      reader: const PdfReader(longestDrawing: Duration(seconds: 10)),
    );
    final scanner = _HostileScanner();
    final words = PdfScanWordsRepository(
      db,
      pdfRepository: pdfs,
      scanner: scanner,
    );
    for (final MapEntry(key: name, value: bytes) in traps.entries) {
      final file = File(p.join(temp.path, 'a.pdf'))..writeAsBytesSync(bytes);
      final String id;
      try {
        id = (await pdfs.importPdf(file.path, fileName: 'a.pdf')).id;
      } on PdfImportException {
        continue;
      }
      final reader = words.start();
      for (final page in (await PageRepository(db).getPages(id)).take(3)) {
        final before = scanner.pictures;
        final read = await reader.wordsOn(page.pdf!, '');
        expect(
          scanner.pictures - before,
          lessThanOrEqualTo(PdfScanWordsRepository.mostPieces),
          reason: name,
        );
        expect(
          read.length,
          lessThanOrEqualTo(PdfScanWordsRepository.maxLength),
          reason: name,
        );
        // Half an emoji can't be drawn, sent or kept.
        expect(utf8.decode(utf8.encode(read)), read, reason: name);
      }
      await reader.close();
    }
    expect(scanner.pictures, greaterThan(20));
  });

  test('pages of impossible sizes become pages that can be shown', () async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final pdfs = PdfRepository(
      db,
      PdfStore(directory: () async => Directory(p.join(temp.path, 'pdfs'))),
    );
    var kept = 0;
    for (final MapEntry(key: name, value: bytes) in traps.entries) {
      final file = File(p.join(temp.path, 'a.pdf'))..writeAsBytesSync(bytes);
      final String id;
      try {
        id = (await pdfs.importPdf(file.path, fileName: 'a.pdf')).id;
      } on PdfImportException {
        continue;
      }
      kept++;
      for (final page in await PageRepository(db).getPages(id)) {
        for (final side in [page.width, page.height]) {
          expect(side, greaterThan(0), reason: name);
          expect(side, lessThanOrEqualTo(longestPageSide), reason: name);
        }
      }
    }
    expect(kept, greaterThan(20));
  });
}

/// A picture of one gray dot.
final _dot = pdfStream(
  [128],
  about:
      '/Type /XObject /Subtype /Image /Width 1 /Height 1 '
      '/ColorSpace /DeviceGray /BitsPerComponent 8',
);

/// Reads far too much in every picture, with half an emoji in it, and checks
/// that the picture isn't too big.
class _HostileScanner implements TextScanner {
  int pictures = 0;

  @override
  Future<List<ScannedLine>> scan(String path) => throw UnimplementedError();

  @override
  Future<List<ScannedLine>> scanPixels(PagePixels picture) async {
    pictures++;
    expect(
      picture.width * picture.height,
      lessThan(PdfScanWordsRepository.pixels * 1.01),
    );
    expect(picture.pixels, hasLength(picture.width * picture.height * 4));
    return [
      ScannedLine('a\uD83E', x: 0, y: 0, width: 9, height: 9),
      ScannedLine('\uDD8B' * 100000, x: 0, y: 9, width: 9, height: 9),
    ];
  }
}
