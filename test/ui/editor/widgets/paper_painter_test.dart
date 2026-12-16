import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/ui/editor/widgets/paper_painter.dart';

const _a4 = Size(NotebookPage.a4Width, NotebookPage.a4Height);

/// Paints [style] on a canvas the size of the page, one pixel per point,
/// and returns the image's pixels.
Future<ByteData> _paint(PaperStyle style, {Size size = _a4}) async {
  final recorder = PictureRecorder();
  PaperPainter(style, pageSize: size).paint(Canvas(recorder), size);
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
    expect(_inkedPixels(await _paint(PaperStyle.blank)), 0);
    for (final style in [
      PaperStyle.lined,
      PaperStyle.grid,
      PaperStyle.dotted,
    ]) {
      expect(
        _inkedPixels(await _paint(style)),
        greaterThan(0),
        reason: '$style',
      );
    }
  });

  test('repaints only when the style changes', () {
    const lined = PaperPainter(PaperStyle.lined, pageSize: _a4);

    expect(
      lined.shouldRepaint(const PaperPainter(PaperStyle.lined, pageSize: _a4)),
      isFalse,
    );
    expect(
      lined.shouldRepaint(const PaperPainter(PaperStyle.grid, pageSize: _a4)),
      isTrue,
    );
    expect(
      lined.shouldRepaint(
        const PaperPainter(PaperStyle.lined, pageSize: Size(720, 540)),
      ),
      isTrue,
    );
  });

  test('rules pages of any size out to their edges', () async {
    const slide = Size(720, 540);
    final pixels = await _paint(PaperStyle.lined, size: slide);

    // The first line is 72 points down; check its alpha near the right edge.
    final alpha = pixels.getUint8((72 * slide.width.toInt() + 710) * 4 + 3);
    expect(alpha, greaterThan(0));
  });
}
