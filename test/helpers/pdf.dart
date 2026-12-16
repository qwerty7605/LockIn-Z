import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:lockin_z/data/services/pdf_reader.dart';
import 'package:lockin_z/data/services/pdf_store.dart';

/// A small valid PDF with one empty page per entry of [pageSizes], given as
/// (width, height) in points.
Uint8List minimalPdf([List<(double, double)> pageSizes = const [(612, 792)]]) {
  final objects = [
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Count ${pageSizes.length} /Kids '
        '[${[for (var i = 0; i < pageSizes.length; i++) '${i + 3} 0 R'].join(' ')}] >>',
    for (final (width, height) in pageSizes)
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $width $height] >>',
  ];
  final pdf = StringBuffer('%PDF-1.4\n');
  final offsets = <int>[];
  for (final (index, object) in objects.indexed) {
    offsets.add(pdf.length);
    pdf.write('${index + 1} 0 obj\n$object\nendobj\n');
  }
  final xref = pdf.length;
  pdf.write('xref\n0 ${objects.length + 1}\n0000000000 65535 f \n');
  for (final offset in offsets) {
    pdf.write('${offset.toString().padLeft(10, '0')} 00000 n \n');
  }
  pdf.write(
    'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R >>\n'
    'startxref\n$xref\n%%EOF\n',
  );
  // All ASCII, so the offsets above count bytes.
  return ascii.encode(pdf.toString());
}

/// Keeps "copies" in memory, for tests that shouldn't touch files.
class MemoryPdfStore implements PdfStore {
  /// The kept files' IDs, each with the path it was copied from.
  final files = <String, String>{};

  @override
  Future<String> pathOf(String fileId) async => '/pdfs/$fileId.pdf';

  @override
  Future<String> copyIn(String fileId, String sourcePath) async {
    files[fileId] = sourcePath;
    return pathOf(fileId);
  }

  @override
  Future<void> delete(String fileId) async => files.remove(fileId);

  @override
  Future<Set<String>> fileIds() async => files.keys.toSet();
}

/// Says every file is a PDF with [sizes] pages, or, if [sizes] is null,
/// that no file is a PDF.
class FakePdfReader implements PdfReader {
  const FakePdfReader([this.sizes = const [Size(612, 792)]]);

  final List<Size>? sizes;

  @override
  Future<List<Size>> pageSizes(String path) async =>
      sizes ?? (throw const FormatException('Not a PDF'));
}
