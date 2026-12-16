import 'dart:async';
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

/// Says every file is a PDF with pages of [sizes], or, if [sizes] is null,
/// that no file is a PDF.
class FakePdfReader implements PdfReader {
  FakePdfReader([this.sizes = const [Size(612, 792)]]);

  final List<Size>? sizes;

  /// The PDFs opened, in order.
  final opened = <FakeOpenPdf>[];

  @override
  Future<List<Size>> pageSizes(String path) async => _sizes();

  @override
  Future<OpenPdf> open(String path) async {
    final pdf = FakeOpenPdf(path, _sizes());
    opened.add(pdf);
    return pdf;
  }

  List<Size> _sizes() => sizes ?? (throw const FormatException('Not a PDF'));
}

class FakeOpenPdf implements OpenPdf {
  FakeOpenPdf(this.path, List<Size> sizes)
    : pages = [for (final size in sizes) FakeOpenPdfPage(size)];

  final String path;
  bool closed = false;

  @override
  final List<FakeOpenPdfPage> pages;

  @override
  Future<void> close() async => closed = true;
}

/// A page that keeps every drawing asked of it.
class FakeOpenPdfPage implements OpenPdfPage {
  FakeOpenPdfPage([this.size = const Size(612, 792)]);

  @override
  final Size size;

  /// Whether drawings wait for [FakePdfDrawing.finish] rather than finishing
  /// at once.
  bool holdDrawings = false;

  final drawings = <FakePdfDrawing>[];

  @override
  PdfDrawing draw(Rect area, double scale) {
    final drawing = FakePdfDrawing(area, scale);
    drawings.add(drawing);
    if (!holdDrawings) drawing.finish();
    return drawing.drawing;
  }
}

class FakePdfDrawing {
  FakePdfDrawing(this.area, this.scale);

  final Rect area;
  final double scale;
  final _image = Completer<Image?>();
  bool cancelled = false;

  /// The image it finished with.
  Image? image;

  late final drawing = PdfDrawing(
    area: area,
    scale: scale,
    image: _image.future,
    onCancel: () => cancelled = true,
  );

  /// Finishes with a one-pixel image, or with nothing if cancelled.
  void finish() {
    if (cancelled) return _image.complete();
    final recorder = PictureRecorder();
    Canvas(recorder).drawColor(const Color(0xFF808080), BlendMode.src);
    final picture = recorder.endRecording();
    _image.complete(image = picture.toImageSync(1, 1));
    picture.dispose();
  }
}
