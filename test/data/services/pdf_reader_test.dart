import 'dart:io';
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
}
