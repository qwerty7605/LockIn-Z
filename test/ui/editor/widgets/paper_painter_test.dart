import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/ui/editor/widgets/paper_painter.dart';

/// Paints [style] on a page-sized canvas and returns the image's pixels.
Future<ByteData> _paint(PaperStyle style) async {
  final recorder = PictureRecorder();
  const size = Size(NotebookPage.width, NotebookPage.height);
  PaperPainter(style).paint(Canvas(recorder), size);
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
    const lined = PaperPainter(PaperStyle.lined);

    expect(lined.shouldRepaint(const PaperPainter(PaperStyle.lined)), isFalse);
    expect(lined.shouldRepaint(const PaperPainter(PaperStyle.grid)), isTrue);
  });
}
