import 'dart:typed_data';

import 'notebook_page.dart';
import 'page_image.dart';

/// A notebook page as it goes into an exported PDF. Sizes and positions are
/// in points, with y going down from the top of the page as it shows. It's
/// drawn bottom first: the PDF page, [paper], [images], [texts], then
/// [ink].
class PageExport {
  const PageExport({
    required this.width,
    required this.height,
    this.pdf,
    this.paper = const [],
    this.images = const [],
    this.texts = const [],
    this.ink = const [],
  });

  final double width;
  final double height;

  /// The PDF page under everything, copied as it is so its text stays
  /// selectable.
  final PdfPageRef? pdf;

  /// The paper's ruling.
  final List<PdfShape> paper;

  /// The images, bottom first.
  final List<ImageExport> images;

  /// The typed text, bottom first.
  final List<TextExport> texts;

  /// The ink, in drawing order.
  final List<PdfShape> ink;
}

/// A word of exported text: where it starts, and the line it stands on,
/// before the text is turned.
typedef TextExportWord = ({String text, double x, double baseline});

/// Typed text on an exported page, which stays text in the PDF.
class TextExport {
  const TextExport({
    required this.words,
    required this.font,
    required this.fontSize,
    required this.color,
    this.bold = false,
    this.italic = false,
    this.behind = const [],
    this.note,
    this.noteSide = 0,
    required this.middleX,
    required this.middleY,
    this.rotation = 0,
  });

  final List<TextExportWord> words;

  /// The font's file, which goes into the PDF.
  final Uint8List font;
  final double fontSize;

  /// 32-bit ARGB.
  final int color;
  final bool bold;
  final bool italic;

  /// What's drawn under its words, on the page as it is.
  final List<PdfShape> behind;

  /// What a sticky note says, which PDF readers open when its sign is
  /// tapped; null for other text. The sign is [noteSide] wide and high.
  final String? note;
  final double noteSide;

  /// What it's turned about, clockwise, by [rotation] radians.
  final double middleX;
  final double middleY;
  final double rotation;
}

/// An image on an exported page, from its kept file, or drawn for the
/// export.
class ImageExport {
  const ImageExport({
    required String this.path,
    required this.format,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.crop = ImageCrop.whole,
    this.rotation = 0,
  }) : bytes = null;

  /// An image file that's only in memory.
  const ImageExport.drawn(
    Uint8List this.bytes, {
    required this.format,
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.rotation = 0,
  }) : path = null,
       crop = ImageCrop.whole;

  /// Where the image's file is, unless it's in [bytes].
  final String? path;
  final Uint8List? bytes;
  final ImageFormat format;

  /// Where its top-left corner is, and its size, as it shows before it's
  /// turned by [rotation].
  final double x;
  final double y;
  final double width;
  final double height;

  /// The part of the picture it shows.
  final ImageCrop crop;

  /// How far it's turned clockwise about its middle, in radians.
  final double rotation;
}

/// A shape drawn on an exported page.
class PdfShape {
  /// A shape filled with [color], like a stroke's outline.
  const PdfShape.fill(this.path, {required this.color, this.multiply = false})
    : lineWidth = null,
      roundEnds = false;

  /// The lines of [path], [lineWidth] thick.
  const PdfShape.lines(
    this.path, {
    required this.color,
    required double this.lineWidth,
    this.roundEnds = false,
    this.multiply = false,
  });

  /// Built with [PdfPathBuilder].
  final Float64List path;

  /// 32-bit ARGB; the alpha makes it see-through.
  final int color;

  /// How thick the lines are; null for filled shapes.
  final double? lineWidth;

  /// Whether lines have round ends and corners.
  final bool roundEnds;

  /// Whether the color multiplies with what's under it, like a highlighter's.
  final bool multiply;
}

/// Builds a [PdfShape]'s path: each step's code, then its points' x and y.
class PdfPathBuilder {
  static const move = 0.0;
  static const line = 1.0;
  static const curve = 2.0;
  static const close = 3.0;

  final _values = <double>[];

  bool get isEmpty => _values.isEmpty;

  void moveTo(double x, double y) => _values.addAll([move, x, y]);

  void lineTo(double x, double y) => _values.addAll([line, x, y]);

  /// A cubic Bézier curve to ([x], [y]).
  void curveTo(
    double x1,
    double y1,
    double x2,
    double y2,
    double x,
    double y,
  ) => _values.addAll([curve, x1, y1, x2, y2, x, y]);

  void closePath() => _values.add(close);

  Float64List build() => Float64List.fromList(_values);
}
