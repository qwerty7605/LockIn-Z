import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' show Offset, Rect, Size;

import 'package:pdfrx/pdfrx.dart';

import '../../domain/models/outside_text.dart';

/// Reads PDF files with pdfrx.
class PdfReader {
  const PdfReader();

  /// The size of each page of the PDF at [path] in points, as the page shows:
  /// rotated pages come back rotated. Throws if the file isn't a PDF that can
  /// be read, or needs a password.
  Future<List<Size>> pageSizes(String path) async {
    final document = await _openDocument(path);
    try {
      return [for (final page in document.pages) Size(page.width, page.height)];
    } finally {
      await document.dispose();
    }
  }

  /// The text of each page of the PDF at [path], in reading order; empty
  /// for pages that are only pictures, like scans. Throws like [pageSizes].
  Future<List<String>> pageTexts(String path) async {
    final document = await _openDocument(path);
    try {
      return [
        for (final page in document.pages)
          // Some PDFs have half an emoji, which can't be shown.
          wellFormed(
            (await page.loadSearchText(ensureLoaded: true))?.trim() ?? '',
          ),
      ];
    } finally {
      await document.dispose();
    }
  }

  /// Opens the PDF at [path] to draw its pages. Close it when done. Throws
  /// like [pageSizes].
  Future<OpenPdf> open(String path) async =>
      _PdfrxDocument(await _openDocument(path));

  static Future<PdfDocument> _openDocument(String path) async {
    // Sets pdfrx up the first time; does nothing after that.
    await pdfrxFlutterInitialize();
    return PdfDocument.openFile(path);
  }
}

/// A PDF open for drawing its pages.
abstract interface class OpenPdf {
  /// Its pages, in order.
  List<OpenPdfPage> get pages;

  /// Frees the file and the memory it holds. Its pages can't draw after this.
  Future<void> close();
}

/// A link on a PDF page: where it is, in points from the page's top-left
/// corner, and the page it goes to, counted from 0, or the web address.
typedef PdfPageLink = ({List<Rect> areas, int? page, Uri? url});

/// A page of an open PDF.
abstract interface class OpenPdfPage {
  /// Size in points, as the page shows.
  Size get size;

  /// Starts drawing the part [area] of the page, in points, at [scale] pixels
  /// per point.
  PdfDrawing draw(Rect area, double scale);

  /// Draws the whole page on white at [scale] pixels per point, as a PNG
  /// image. Throws if the page can't be drawn.
  Future<Uint8List> drawPng(double scale);

  /// Where each letter of the page's text is, in points from its top-left
  /// corner; spaces left out. Empty for a page with no text, such as a
  /// scan.
  Future<List<Rect>> letterBoxes();

  /// The page's links to other pages and to websites, such as a planner's
  /// tabs. Only links made as links, not addresses merely written out.
  Future<List<PdfPageLink>> links();
}

/// A drawing of part of a PDF page, finished or not.
class PdfDrawing {
  PdfDrawing({
    required this.area,
    required this.scale,
    required this.image,
    required this._onCancel,
  });

  /// The part of the page drawn, in points: the part asked for, rounded out
  /// to whole pixels.
  final Rect area;

  /// Pixels per point.
  final double scale;

  /// The drawing; null if it was cancelled or the page couldn't be drawn.
  /// Whoever awaits it owns the image and must dispose it.
  final Future<ui.Image?> image;

  final void Function() _onCancel;

  /// Stops the drawing if it hasn't finished; [image] then gives null.
  void cancel() => _onCancel();
}

class _PdfrxDocument implements OpenPdf {
  _PdfrxDocument(this._document)
    : pages = [for (final page in _document.pages) _PdfrxPage(page)];

  final PdfDocument _document;

  @override
  final List<OpenPdfPage> pages;

  @override
  Future<void> close() => _document.dispose();
}

class _PdfrxPage implements OpenPdfPage {
  _PdfrxPage(this._page);

  final PdfPage _page;

  @override
  Size get size => Size(_page.width, _page.height);

  Future<List<Rect>>? _letters;
  Future<List<PdfPageLink>>? _links;

  @override
  Future<List<PdfPageLink>> links() => _links ??= () async {
    final links = await _page.loadLinks(enableAutoLinkDetection: false);
    return [
      for (final link in links)
        if (link.dest != null || link.url != null)
          (
            areas: [for (final rect in link.rects) rect.toRect(page: _page)],
            page: link.dest == null ? null : link.dest!.pageNumber - 1,
            url: link.dest == null ? link.url : null,
          ),
    ];
  }();

  @override
  Future<List<Rect>> letterBoxes() => _letters ??= () async {
    final text = await _page.loadText();
    if (text == null) return const <Rect>[];
    final count = math.min(text.fullText.length, text.charRects.length);
    return [
      for (var i = 0; i < count; i++)
        if (text.fullText[i].trim().isNotEmpty)
          text.charRects[i].toRect(page: _page),
    ];
  }();

  @override
  Future<Uint8List> drawPng(double scale) async {
    final image = await draw(Offset.zero & size, scale).image;
    if (image == null) throw StateError("Couldn't draw the page");
    try {
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      return png!.buffer.asUint8List();
    } finally {
      image.dispose();
    }
  }

  @override
  PdfDrawing draw(Rect area, double scale) {
    final fullWidth = _page.width * scale;
    final fullHeight = _page.height * scale;
    final maxX = fullWidth.round();
    final maxY = fullHeight.round();
    final left = (area.left * scale).floor().clamp(0, maxX);
    final top = (area.top * scale).floor().clamp(0, maxY);
    final right = (area.right * scale).ceil().clamp(left, maxX);
    final bottom = (area.bottom * scale).ceil().clamp(top, maxY);
    final drawn = Rect.fromPoints(
      Offset(left / scale, top / scale),
      Offset(right / scale, bottom / scale),
    );
    if (right == left || bottom == top) {
      return PdfDrawing(
        area: drawn,
        scale: scale,
        image: Future.value(),
        onCancel: () {},
      );
    }
    final cancellation = _page.createCancellationToken();
    return PdfDrawing(
      area: drawn,
      scale: scale,
      image: _page.renderForDisplay(
        x: left,
        y: top,
        width: right - left,
        height: bottom - top,
        fullWidth: fullWidth,
        fullHeight: fullHeight,
        cancellationToken: cancellation,
      ),
      onCancel: cancellation.cancel,
    );
  }
}
