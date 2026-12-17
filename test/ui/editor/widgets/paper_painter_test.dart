import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/ui/editor/widgets/paper_painter.dart';
import 'package:lockin_z/ui/editor/widgets/paper_ruling.dart';

const _a4 = Size(NotebookPage.a4Width, NotebookPage.a4Height);

/// Paints [paper] on a canvas the size of the page, one pixel per point,
/// and returns the image's pixels.
Future<ByteData> _paint(PagePaper paper, {Size size = _a4}) async {
  final recorder = PictureRecorder();
  PaperPainter(paper, pageSize: size).paint(Canvas(recorder), size);
  final image = await recorder.endRecording().toImage(
    size.width.ceil(),
    size.height.ceil(),
  );
  return (await image.toByteData())!;
}

/// How many pixels have any paint on them.
int _inkedPixels(ByteData pixels) {
  var count = 0;
  for (var i = 3; i < pixels.lengthInBytes; i += 4) {
    if (pixels.getUint8(i) != 0) count++;
  }
  return count;
}

void main() {
  test('blank paper stays blank and the others are ruled', () async {
    expect(
      _inkedPixels(await _paint(const PagePaper(style: PaperStyle.blank))),
      0,
    );
    for (final style in [
      PaperStyle.lined,
      PaperStyle.grid,
      PaperStyle.dotted,
    ]) {
      expect(
        _inkedPixels(await _paint(PagePaper(style: style))),
        greaterThan(0),
        reason: '$style',
      );
    }
  });

  test('lines and dots are as far apart as picked', () {
    const size = Size(720, 720);
    int dots(double mm) => paperRuling(
      PagePaper(style: PaperStyle.dotted, spacing: mm),
      size,
    ).single.points.length;

    // A 10-inch page has 25 whole centimeters across.
    expect(dots(10), 25 * 25);
    expect(dots(5), 50 * 50);
    // Never so close that a page can't be drawn.
    expect(dots(0.001), dots(PagePaper.minSpacing));
  });

  test('lines suit the paper, unless their color is picked', () {
    double brightness(PagePaper paper) =>
        paperRuling(paper, _a4).single.color.computeLuminance();
    const white = PagePaper(style: PaperStyle.grid);
    final black = white.withColor(0xFF000000);

    expect(brightness(white), inExclusiveRange(0.4, 1));
    expect(brightness(black), inExclusiveRange(0.02, 0.5));
    expect(
      paperRuling(black.withLineColor(0xFF00695C), _a4).single.color,
      const Color(0xFF00695C),
    );
  });

  test('repaints only when the style changes', () {
    const lined = PaperPainter(
      PagePaper(style: PaperStyle.lined),
      pageSize: _a4,
    );

    expect(
      lined.shouldRepaint(
        const PaperPainter(PagePaper(style: PaperStyle.lined), pageSize: _a4),
      ),
      isFalse,
    );
    expect(
      lined.shouldRepaint(
        const PaperPainter(PagePaper(style: PaperStyle.grid), pageSize: _a4),
      ),
      isTrue,
    );
    expect(
      lined.shouldRepaint(
        const PaperPainter(
          PagePaper(style: PaperStyle.lined),
          pageSize: Size(720, 540),
        ),
      ),
      isTrue,
    );
  });

  test('rules pages of any size out to their edges', () async {
    const slide = Size(720, 540);
    final pixels = await _paint(
      const PagePaper(style: PaperStyle.lined),
      size: slide,
    );

    // The first line is 72 points down; check its alpha near the right edge.
    final alpha = pixels.getUint8((72 * slide.width.toInt() + 710) * 4 + 3);
    expect(alpha, greaterThan(0));
  });
}
