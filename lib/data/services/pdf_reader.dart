import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;
import 'dart:ui' show Offset, Rect, Size;

import 'package:pdfrx/pdfrx.dart';

import '../../domain/models/outside_text.dart';

/// Reads PDF files with pdfrx.
class PdfReader {
  const PdfReader({this.longestDrawing = const Duration(minutes: 2)});

  /// How long it may take until one of the drawings asked for is done. All
  /// are given up then: a PDF can be made so that a page never ends, which
  /// keeps the others waiting. Up to four are drawn at once, by turns.
  final Duration longestDrawing;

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
      _PdfrxDocument(await _openDocument(path), longestDrawing);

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

/// A page drawn into memory: its pixels, row by row from the top left, with
/// four bytes for each: blue, green, red and how solid it is.
typedef PagePixels = ({Uint8List pixels, int width, int height});

/// The text of a PDF page, and the box around what it says from one place in
/// it up to another; null if there's nothing to see there.
typedef PdfPageWords = ({String text, Rect? Function(int start, int end) at});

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

  /// Draws the part [area] of the page on white at [scale] pixels per point,
  /// after turning the page by [quarterTurns] clockwise. [area] is in points
  /// from the turned page's top-left corner. Null if it can't be drawn, or
  /// takes too long. What the user looks at is drawn first.
  Future<PagePixels?> drawPixels(
    Rect area,
    double scale, {
    int quarterTurns = 0,
  });

  /// How much of the page its pictures cover, from 0 to 1: about 1 for a
  /// scan.
  Future<double> pictureShare();

  /// Where each letter of the page's text is, in points from its top-left
  /// corner; spaces left out. Empty for a page with no text, such as a
  /// scan.
  Future<List<Rect>> letterBoxes();

  /// The page's text, as [PdfReader.pageTexts] gives it but for spaces at
  /// its ends, and where it is, in points from the page's top-left corner.
  /// Null for a page with far more text than fits on paper.
  Future<PdfPageWords?> words();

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

  /// The drawing; null if it was cancelled, took too long, or the page
  /// couldn't be drawn.
  /// Whoever awaits it owns the image and must dispose it.
  final Future<ui.Image?> image;

  final void Function() _onCancel;

  /// Stops the drawing if it hasn't finished; [image] then gives null.
  void cancel() => _onCancel();
}

class _PdfrxDocument implements OpenPdf {
  _PdfrxDocument(PdfDocument document, Duration longestDrawing)
    : this._(document, _DrawingLimit(longestDrawing));

  _PdfrxDocument._(this._document, _DrawingLimit limit)
    : pages = [for (final page in _document.pages) _PdfrxPage(page, limit)];

  final PdfDocument _document;

  @override
  final List<OpenPdfPage> pages;

  @override
  Future<void> close() => _document.dispose();
}

class _PdfrxPage implements OpenPdfPage {
  _PdfrxPage(this._page, this._limit);

  final PdfPage _page;
  final _DrawingLimit _limit;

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

  /// The most letters looked at to tell where they are, which is done
  /// between two pictures of the screen: some 30 pages of print.
  static const _mostLetters = 100000;

  @override
  Future<PdfPageWords?> words() async {
    final raw = await _page.loadText();
    if (raw == null) return (text: '', at: (_, _) => null);
    if (raw.fullText.length > _mostLetters) return null;
    final text = await _page.loadStructuredText();
    final boxes = text.charRects;
    return (
      text: text.fullText,
      at: (start, end) {
        Rect? place;
        for (var i = start; i < math.min(end, boxes.length); i++) {
          if (text.fullText[i].trim().isEmpty) continue;
          final letter = boxes[i].toRect(page: _page);
          if (!letter.isFinite || letter.isEmpty) continue;
          place = place?.expandToInclude(letter) ?? letter;
        }
        return place;
      },
    );
  }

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
  Future<PagePixels?> drawPixels(
    Rect area,
    double scale, {
    int quarterTurns = 0,
  }) async {
    final whole = (quarterTurns.isEven ? size : size.flipped) * scale;
    final width = (area.width * scale).round();
    final height = (area.height * scale).round();
    if (width < 1 || height < 1) return null;
    final cancellation = _page.createCancellationToken();
    final image = await _limit.during(
      cancellation,
      () => _page.render(
        x: (area.left * scale).round(),
        y: (area.top * scale).round(),
        width: width,
        height: height,
        fullWidth: whole.width.roundToDouble(),
        fullHeight: whole.height.roundToDouble(),
        rotationOverride:
            PdfPageRotation.values[(_page.rotation.index + quarterTurns) % 4],
        cancellationToken: cancellation,
        priority: PdfPageRenderPriority.low,
      ),
    );
    if (image == null) return null;
    try {
      return (
        // The image's own bytes are gone once it's disposed.
        pixels: Uint8List.fromList(image.pixels),
        width: image.width,
        height: image.height,
      );
    } finally {
      image.dispose();
    }
  }

  @override
  Future<double> pictureShare() async {
    final sheet = Offset.zero & size;
    if (sheet.isEmpty) return 0;
    var covered = 0.0;
    for (final picture in await _page.loadImages()) {
      final shown = picture.bounds.toRect(page: _page).intersect(sheet);
      if (!shown.isEmpty) covered += shown.width * shown.height;
    }
    return math.min(covered / (sheet.width * sheet.height), 1);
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
      image: _limit.during(
        cancellation,
        () => _page.renderForDisplay(
          x: left,
          y: top,
          width: right - left,
          height: bottom - top,
          fullWidth: fullWidth,
          fullHeight: fullHeight,
          cancellationToken: cancellation,
        ),
      ),
      onCancel: cancellation.cancel,
    );
  }
}

/// Gives up a PDF's drawings once none has been done for [longest].
class _DrawingLimit {
  _DrawingLimit(this.longest);

  final Duration longest;

  /// The drawings under way or waiting for their turn.
  final _drawings = <PdfPageRenderCancellationToken>{};
  Timer? _timer;

  Future<T> during<T>(
    PdfPageRenderCancellationToken drawing,
    Future<T> Function() draw,
  ) async {
    _drawings.add(drawing);
    if (_timer == null) _start();
    try {
      return await draw();
    } finally {
      _drawings.remove(drawing);
      _start();
    }
  }

  void _start() {
    _timer?.cancel();
    _timer = null;
    if (_drawings.isEmpty) return;
    // Counted in steps, as time also passes while the device has the app
    // stand still in the background: that's one step, however long.
    const steps = 10;
    var passed = 0;
    _timer = Timer.periodic(longest ~/ steps, (timer) {
      if (++passed < steps) return;
      timer.cancel();
      for (final drawing in _drawings) {
        drawing.cancel();
      }
    });
  }
}
