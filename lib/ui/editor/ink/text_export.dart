import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flutter/painting.dart';

import '../../../data/services/font_file.dart';
import '../../../domain/models/page_export.dart';
import '../../../domain/models/page_image.dart';
import '../../../domain/models/page_text.dart';
import 'page_image_frame.dart';
import 'text_layer_painter.dart';
import 'text_layout.dart';

/// Scripts whose letters join or stack, which a PDF can't do by itself,
/// and marks put over letters.
final _needsShaping = RegExp(
  r'[\u0300-\u036F\u0590-\u109F\u1780-\u18AF\uFB1D-\uFDFF\uFE70-\uFEFC]',
);

/// [text] as real text for a PDF, in [font]'s letters, each word where it
/// shows on screen. Null if the PDF couldn't show it as the screen does;
/// use [drawText] then.
TextExport? textExport(PageText text, Uint8List font) {
  if (_needsShaping.hasMatch(text.content)) return null;
  try {
    final file = FontFile(font);
    if (!file.isTrueType || !file.covers(text.content)) return null;
  } on FormatException {
    return null;
  }
  final painter = layOutText(text);
  final lines = painter.computeLineMetrics();
  final words = <TextExportWord>[];
  void add(int start, int end) {
    final boxes = painter.getBoxesForSelection(
      TextSelection(baseOffset: start, extentOffset: end),
    );
    if (boxes.isEmpty) return;
    if (boxes.length > 1 && end - start > 1) {
      // Too long for one line.
      for (var i = start; i < end; i++) {
        add(i, i + 1);
      }
      return;
    }
    final box = boxes.first;
    final middle = (box.top + box.bottom) / 2;
    final line = lines.reduce(
      (a, b) => (_middleOf(a) - middle).abs() <= (_middleOf(b) - middle).abs()
          ? a
          : b,
    );
    words.add((
      text: text.content.substring(start, end),
      x: text.x + box.left,
      baseline: text.y + line.baseline,
    ));
  }

  for (final word in RegExp(r'\S+').allMatches(text.content)) {
    add(word.start, word.end);
  }
  painter.dispose();
  final middle = text.frame.center;
  return TextExport(
    words: words,
    font: font,
    fontSize: text.fontSize,
    color: text.color,
    middleX: middle.dx,
    middleY: middle.dy,
    rotation: text.rotation,
  );
}

double _middleOf(LineMetrics line) =>
    line.baseline + (line.descent - line.ascent) / 2;

/// [text] as a picture of it, for text a PDF can't show.
Future<ImageExport> drawText(PageText text) async {
  // Letters may reach out of the frame a little.
  final frame = text.frame.inflate(text.fontSize / 2);
  // Sharp in print, within reason.
  final scale = math.min(4.0, 4000 / frame.longestSide);
  final recorder = PictureRecorder();
  final canvas = Canvas(recorder)
    ..scale(scale)
    ..translate(-frame.left, -frame.top);
  paintText(canvas, text.copyWith(rotation: 0));
  final picture = recorder.endRecording();
  final image = await picture.toImage(
    (frame.width * scale).ceil(),
    (frame.height * scale).ceil(),
  );
  picture.dispose();
  final bytes = await image.toByteData(format: ImageByteFormat.png);
  image.dispose();
  return ImageExport.drawn(
    Uint8List.sublistView(bytes!),
    format: ImageFormat.png,
    x: frame.left,
    y: frame.top,
    width: frame.width,
    height: frame.height,
    rotation: text.rotation,
  );
}
