import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui';

import 'package:lockin_z/data/services/pdf_reader.dart';
import 'package:lockin_z/data/services/pdf_readings.dart';
import 'package:lockin_z/data/services/pdf_store.dart';
import 'package:lockin_z/data/services/pdf_writer.dart';
import 'package:lockin_z/domain/models/page_export.dart';

/// A small valid PDF with a page per entry of [pageSizes], given as (width,
/// height) in points. A page's entry in [texts] puts that text on it, in
/// Helvetica at 24 points, 100 points across and up; its entry in
/// [rotations] turns it that many degrees clockwise to show.
Uint8List minimalPdf([
  List<(double, double)> pageSizes = const [(612, 792)],
  List<String?> texts = const [],
  List<int> rotations = const [],
]) {
  final count = pageSizes.length;
  final contentsStart = 3 + count;
  final fontObject = contentsStart + count;
  final objects = [
    '<< /Type /Catalog /Pages 2 0 R >>',
    '<< /Type /Pages /Count $count /Kids '
        '[${[for (var i = 0; i < count; i++) '${i + 3} 0 R'].join(' ')}] >>',
    for (final (i, (width, height)) in pageSizes.indexed)
      '<< /Type /Page /Parent 2 0 R /MediaBox [0 0 $width $height] '
          '/Rotate ${i < rotations.length ? rotations[i] : 0} '
          '/Resources << /Font << /F1 $fontObject 0 R >> >> '
          '/Contents ${contentsStart + i} 0 R >>',
    for (var i = 0; i < count; i++)
      pdfStream(switch (i < texts.length ? texts[i] : null) {
        // Moves the origin without restoring it, as some PDFs do: ink added
        // later must not move with it.
        final text? => '1 0 0 1 100 100 cm BT /F1 24 Tf 0 0 Td ($text) Tj ET',
        null => '',
      }),
    '<< /Type /Font /Subtype /Type1 /BaseFont /Helvetica >>',
  ];
  return pdfOf(objects);
}

/// A PDF made of [objects], numbered from 1: each a text, or bytes. The
/// first is the catalog. [more] goes in the trailer.
Uint8List pdfOf(List<Object> objects, {String more = ''}) {
  final pdf = BytesBuilder()..add(ascii.encode('%PDF-1.7\n'));
  final offsets = <int>[];
  for (final (index, object) in objects.indexed) {
    offsets.add(pdf.length);
    pdf
      ..add(ascii.encode('${index + 1} 0 obj\n'))
      ..add(object is List<int> ? object : ascii.encode('$object'))
      ..add(ascii.encode('\nendobj\n'));
  }
  final xref = pdf.length;
  final end = StringBuffer(
    'xref\n0 ${objects.length + 1}\n0000000000 65535 f \n',
  );
  for (final offset in offsets) {
    end.write('${'$offset'.padLeft(10, '0')} 00000 n \n');
  }
  end.write(
    'trailer\n<< /Size ${objects.length + 1} /Root 1 0 R $more>>\n'
    'startxref\n$xref\n%%EOF\n',
  );
  pdf.add(ascii.encode('$end'));
  return pdf.takeBytes();
}

/// What a page of a PDF made by [pdfOf] draws, or anything else that's
/// [content] with [about] it.
Uint8List pdfStream(Object content, {String about = ''}) {
  final bytes = content is List<int> ? content : ascii.encode('$content');
  return Uint8List.fromList([
    ...ascii.encode('<< $about /Length ${bytes.length} >>\nstream\n'),
    ...bytes,
    ...ascii.encode('\nendstream'),
  ]);
}

/// Keeps "copies" in memory, for tests that shouldn't touch files.
class MemoryPdfStore implements PdfStore {
  /// The kept files' IDs, each with the path it was copied from.
  final files = <String, String>{};

  @override
  PdfReadings readings = PdfReadings(null);

  @override
  Future<String> pathOf(String fileId) async => '/pdfs/$fileId.pdf';

  @override
  Future<String> copyIn(String fileId, String sourcePath) async {
    files[fileId] = sourcePath;
    return pathOf(fileId);
  }

  @override
  Future<void> moveIn(String fileId, String sourcePath) async =>
      files.putIfAbsent(fileId, () => sourcePath);

  @override
  Future<List<String>> sameAs(String path, Iterable<String> fileIds) async => [
    for (final fileId in fileIds)
      if (files[fileId] == path) fileId,
  ];

  @override
  Future<void> delete(String fileId) async => files.remove(fileId);

  @override
  Future<String> newExportPath(String fileName) async => '/exports/$fileName';

  /// What [addExport] "wrote", by path.
  final exports = <String, Uint8List>{};

  @override
  Future<String> addExport(String fileName, Uint8List bytes) async {
    exports['/exports/$fileName'] = bytes;
    return '/exports/$fileName';
  }

  @override
  Future<Set<String>> fileIds() async => files.keys.toSet();
}

/// Says every file is a PDF with pages of [sizes], or, if [sizes] is null,
/// that no file is a PDF.
class FakePdfReader implements PdfReader {
  FakePdfReader([this.sizes = const [Size(612, 792)]]);

  final List<Size>? sizes;

  @override
  Duration get longestDrawing => const Duration(minutes: 2);

  /// Each page's text.
  List<String> texts = const [];

  /// How much of each page is covered by pictures.
  List<double> pictureShares = const [];

  /// The pages that can't be drawn into memory, counted from 0.
  Set<int> undrawable = const {};

  /// The PDFs opened, in order.
  final opened = <FakeOpenPdf>[];

  @override
  Future<List<Size>> pageSizes(String path) async => _sizes();

  @override
  Future<List<String>> pageTexts(String path) async => [
    for (var page = 0; page < _sizes().length; page++)
      page < texts.length ? texts[page] : '',
  ];

  /// Each page's links.
  List<List<PdfPageLink>> links = const [];

  @override
  Future<OpenPdf> open(String path) async {
    final pdf = FakeOpenPdf(path, _sizes());
    for (final (i, page) in pdf.pages.indexed) {
      if (i < links.length) page.pageLinks = links[i];
      if (i < texts.length) page.text = texts[i];
      if (i < pictureShares.length) page.share = pictureShares[i];
      page.isDrawable = !undrawable.contains(i);
    }
    opened.add(pdf);
    return pdf;
  }

  List<Size> _sizes() => sizes ?? (throw const FormatException('Not a PDF'));
}

class FakeOpenPdf implements OpenPdf {
  FakeOpenPdf(this.path, List<Size> sizes)
    : pages = [
        for (final (index, size) in sizes.indexed) FakeOpenPdfPage(size, index),
      ];

  final String path;
  bool closed = false;

  @override
  final List<FakeOpenPdfPage> pages;

  @override
  Future<void> close() async => closed = true;
}

/// A page that keeps every drawing asked of it.
class FakeOpenPdfPage implements OpenPdfPage {
  FakeOpenPdfPage([this.size = const Size(612, 792), this.index = 0]);

  @override
  final Size size;

  /// Its place in the PDF, counted from 0.
  final int index;

  /// Whether drawings wait for [FakePdfDrawing.finish] rather than finishing
  /// at once.
  bool holdDrawings = false;

  final drawings = <FakePdfDrawing>[];

  /// The scale of each PNG image drawn.
  final pngScales = <double>[];

  /// What [drawPng] gives: the start of a PNG file.
  static final png = Uint8List.fromList([0x89, 0x50, 0x4E, 0x47]);

  @override
  Future<Uint8List> drawPng(double scale) async {
    pngScales.add(scale);
    return png;
  }

  /// The pictures drawn into memory, in order.
  final pixelDrawings = <({Rect area, double scale, int quarterTurns})>[];
  bool isDrawable = true;

  /// Gives no real picture, only which page it's of, how that's turned and
  /// which part it is, for `FakeTextScanner`.
  @override
  Future<PagePixels?> drawPixels(
    Rect area,
    double scale, {
    int quarterTurns = 0,
  }) async {
    final part = pixelDrawings
        .where((drawing) => drawing.quarterTurns == quarterTurns)
        .length;
    pixelDrawings.add((area: area, scale: scale, quarterTurns: quarterTurns));
    if (!isDrawable) return null;
    return (
      pixels: Uint8List.fromList([index, quarterTurns, part]),
      width: (area.width * scale).round(),
      height: (area.height * scale).round(),
    );
  }

  /// What [pictureShare] gives.
  double share = 0;

  @override
  Future<double> pictureShare() async => share;

  /// The letters [letterBoxes] gives.
  List<Rect> letters = const [];

  @override
  Future<List<Rect>> letterBoxes() async => letters;

  /// The text [words] gives, all on one line from (50, 100) on, each letter 10
  /// wide and 20 high; null as for a page with too much of it.
  String? text = '';

  @override
  Future<PdfPageWords?> words() async => switch (text) {
    final text? => (
      text: text,
      at: (start, end) =>
          Rect.fromLTRB(50 + 10.0 * start, 100, 50 + 10.0 * end, 120),
    ),
    null => null,
  };

  /// The links [links] gives.
  List<PdfPageLink> pageLinks = const [];

  @override
  Future<List<PdfPageLink>> links() async => pageLinks;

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

/// Keeps what it's asked to write instead of writing it.
class FakePdfWriter implements PdfWriter {
  final writes =
      <({List<PageExport> pages, Map<String, String> pdfPaths, String path})>[];

  @override
  Future<void> write(
    List<PageExport> pages, {
    required Map<String, String> pdfPaths,
    required String path,
  }) async => writes.add((pages: pages, pdfPaths: pdfPaths, path: path));
}
