import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import '../../../data/services/font_file.dart';
import '../../../domain/models/page_export.dart';
import '../../../domain/models/page_image.dart';
import '../../../domain/models/page_text.dart';
import '../../../domain/models/text_look.dart';
import 'page_image_frame.dart';
import 'text_layer_painter.dart';
import 'text_layout.dart';

/// Scripts whose letters join or stack, which a PDF can't do by itself,
/// and marks put over letters.
final _needsShaping = RegExp(
  r'[\u0300-\u036F\u0590-\u109F\u1780-\u18AF\uFB1D-\uFDFF\uFE70-\uFEFC]',
);

/// [text] as real text for a PDF, in [font]'s letters, each word where it
/// shows on screen, the letters that look alike together. Null if the PDF
/// couldn't show it as the screen does; use [drawText] then.
List<TextExport>? textExports(PageText text, Uint8List font) {
  if (text.isNote) return [_noteExport(text, font)];
  final look = text.look;
  final said = look == null
      ? text.content
      : '${text.content} ${look.markersOf(text.content).join().replaceAll(_signs, '')}';
  if (_needsShaping.hasMatch(said)) return null;
  try {
    final file = FontFile(font);
    if (!file.isTrueType || !file.covers(said)) return null;
  } on FormatException {
    return null;
  }
  final laidOut = LaidOutText(text);
  final alike =
      <
        ({double fontSize, int color, bool bold, bool italic}),
        List<TextExportWord>
      >{};
  for (final piece in laidOut.pieces) {
    alike
        .putIfAbsent((
          fontSize: piece.fontSize,
          color: piece.color,
          bold: piece.bold,
          italic: piece.italic,
        ), () => [])
        .add((
          text: piece.text,
          x: text.x + piece.x,
          baseline: text.y + piece.baseline,
        ));
  }
  final behind = _shapesOf(text, laidOut);
  laidOut.dispose();
  final middle = text.frame.center;
  TextExport export(
    List<TextExportWord> words, {
    required double fontSize,
    required int color,
    bool bold = false,
    bool italic = false,
    List<PdfShape> behind = const [],
  }) => TextExport(
    words: words,
    font: font,
    fontSize: fontSize,
    color: color,
    bold: bold,
    italic: italic,
    behind: behind,
    middleX: middle.dx,
    middleY: middle.dy,
    rotation: text.rotation,
  );
  return [
    if (behind.isNotEmpty)
      export(
        const [],
        fontSize: text.fontSize,
        color: text.color,
        behind: behind,
      ),
    for (final MapEntry(key: look, value: words) in alike.entries)
      export(
        words,
        fontSize: look.fontSize,
        color: look.color,
        bold: look.bold,
        italic: look.italic,
      ),
  ];
}

/// A sticky note for a PDF: its sign, and what it says for the reader to
/// open.
TextExport _noteExport(PageText text, Uint8List font) {
  final middle = text.frame.center;
  Float64List path(List<Offset> points, {bool closed = true}) {
    final path = PdfPathBuilder();
    for (final (i, point) in points.indexed) {
      final at = turnedAbout(middle, point, text.rotation);
      i == 0 ? path.moveTo(at.dx, at.dy) : path.lineTo(at.dx, at.dy);
    }
    if (closed) path.closePath();
    return path.build();
  }

  final (:paper, :corner, :lines) = noteIn(text.frame);
  final ink = noteInk(Color(text.color)).toARGB32();
  final thick = text.width * 0.06;
  final around = path(paper);
  return TextExport(
    words: const [],
    font: font,
    fontSize: text.fontSize,
    color: text.color,
    note: text.content,
    behind: [
      PdfShape.fill(around, color: text.color),
      PdfShape.lines(around, color: ink, lineWidth: thick),
      PdfShape.fill(path(corner), color: ink),
      for (final (from, to) in lines)
        PdfShape.lines(
          path([from, to], closed: false),
          color: ink,
          lineWidth: thick,
          roundEnds: true,
        ),
    ],
    middleX: middle.dx,
    middleY: middle.dy,
    noteSide: text.width,
  );
}

/// Bullets and checkboxes, which are drawn.
final _signs = RegExp('[•◦▪☐☑]');

/// What's drawn with [text]'s letters, on its page, bottom first: its box,
/// the colors behind words, lines under and through them, bullets and
/// checkboxes.
List<PdfShape> _shapesOf(PageText text, LaidOutText laidOut) {
  final middle = text.frame.center;
  Offset place(Offset point) =>
      turnedAbout(middle, text.frame.topLeft + point, text.rotation);
  Float64List polygon(List<Offset> points, {bool closed = true}) {
    final path = PdfPathBuilder();
    for (final (i, point) in points.indexed) {
      final at = place(point);
      i == 0 ? path.moveTo(at.dx, at.dy) : path.lineTo(at.dx, at.dy);
    }
    if (closed) path.closePath();
    return path.build();
  }

  List<Offset> corners(Rect box) => [
    box.topLeft,
    box.topRight,
    box.bottomRight,
    box.bottomLeft,
  ];
  // Round shapes as corners close together.
  List<Offset> round(Rect box, double radius) => [
    for (final (corner, from) in [
      (box.topLeft + Offset(radius, radius), math.pi),
      (box.topRight + Offset(-radius, radius), -math.pi / 2),
      (box.bottomRight + Offset(-radius, -radius), 0.0),
      (box.bottomLeft + Offset(radius, -radius), math.pi / 2),
    ])
      for (var i = 0; i <= 6; i++)
        corner + Offset.fromDirection(from + i * math.pi / 12, radius),
  ];

  final shapes = <PdfShape>[];
  final look = text.look;
  if (look != null && look.hasBox) {
    final box = polygon(
      round(
        boxAround(text).shift(-text.frame.topLeft),
        text.fontSize * boxRoundness,
      ),
    );
    if (look.fill case final fill?) shapes.add(PdfShape.fill(box, color: fill));
    if (look.border case final border?) {
      shapes.add(
        PdfShape.lines(box, color: border, lineWidth: text.fontSize * boxLine),
      );
    }
  }
  for (final (:box, :color) in laidOut.highlights) {
    shapes.add(PdfShape.fill(polygon(corners(box)), color: color));
  }
  for (final (:from, :to, :y, :color) in laidOut.strokes) {
    shapes.add(
      PdfShape.lines(
        polygon([Offset(from, y), Offset(to, y)], closed: false),
        color: color,
        lineWidth: math.max(0.5, text.fontSize / 16),
      ),
    );
  }
  for (final (look: line, :box, line: _, :color) in laidOut.signs) {
    final size = box.width;
    if (line.marker == LineMarker.checkbox) {
      shapes.add(
        PdfShape.lines(
          polygon(round(box, size * 0.15)),
          color: color,
          lineWidth: size * 0.09,
        ),
      );
      if (line.isDone) {
        shapes.add(
          PdfShape.lines(
            polygon(tickIn(box), closed: false),
            color: color,
            lineWidth: size * 0.14,
            roundEnds: true,
          ),
        );
      }
      continue;
    }
    final small = Rect.fromCenter(
      center: box.center,
      width: size * 0.38,
      height: size * 0.38,
    );
    shapes.add(switch (line.level % 3) {
      0 => PdfShape.fill(polygon(round(small, size * 0.19)), color: color),
      1 => PdfShape.lines(
        polygon(round(small, size * 0.19)),
        color: color,
        lineWidth: size * 0.09,
      ),
      _ => PdfShape.fill(polygon(corners(small)), color: color),
    });
  }
  return shapes;
}

/// [text] as a picture of it, for text a PDF can't show.
Future<ImageExport> drawText(PageText text) async {
  // Letters may reach out of the frame a little, and so does its box.
  final frame = text.frame.inflate(text.fontSize * 0.7);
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
