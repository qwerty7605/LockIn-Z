import 'dart:math' as math;
import 'dart:ui' show LineMetrics, PointMode;

import 'package:flutter/painting.dart';

import '../../../domain/models/page_text.dart';
import '../../../domain/models/placed_words.dart';
import '../../../domain/models/text_font.dart';
import '../../../domain/models/text_look.dart';
import '../../core/readable_color.dart';
import 'page_image_frame.dart';
import 'table_layout.dart';

/// How far apart lines are, as a share of the font size, in every font.
const textLineHeight = 1.3;

/// Letters that look the same on one line: where they start, and the line
/// they stand on, from the top left of the text.
typedef TextPiece = ({
  String text,
  double x,
  double baseline,
  double fontSize,
  int color,
  bool bold,
  bool italic,
});

/// A line drawn under or through letters.
typedef TextStroke = ({double from, double to, double y, int color});

/// What stands before a line that isn't letters: a bullet or a checkbox, in
/// [box].
typedef LineSign = ({LineLook look, Rect box, int line, int color});

/// Typed text laid out in its frame's width, in page points. Dispose of it.
/// Lines that look alike are laid out together, and those of lists each on
/// their own, beside what stands before them.
class LaidOutText {
  LaidOutText(this.text) {
    final content = text.content;
    final look = text.look ?? TextLook.plain;
    if (look.lines.isEmpty) {
      _add(look, 0, content.length, LineLook.plain, 0, '');
      return;
    }
    final said = content.split('\n');
    final markers = look.markersOf(content);
    var start = 0;
    for (var line = 0; line < said.length;) {
      final looks = look.line(line);
      var end = start + said[line].length;
      var next = line + 1;
      if (looks.marker == LineMarker.none) {
        while (next < said.length && look.line(next) == looks) {
          end += 1 + said[next].length;
          next++;
        }
      }
      _add(look, start, end, looks, line, markers[line]);
      line = next;
      start = end + 1;
    }
  }

  final PageText text;
  final _blocks = <_Block>[];
  double _height = 0;

  double get height => _height;

  /// How wide its longest line is, with what stands before it.
  double get longestLine => [
    0.0,
    for (final block in _blocks) block.indent + block.painter.maxIntrinsicWidth,
  ].reduce(math.max);

  void _add(
    TextLook look,
    int start,
    int end,
    LineLook line,
    int index,
    String marker,
  ) {
    final said = text.content.substring(start, end);
    final size = text.fontSize * line.size.scale;
    final rightToLeft = readsFromRight(said.isEmpty ? text.content : said);
    final indent = line.marker == LineMarker.none
        ? 0.0
        : size * 1.6 * (line.level + 1);
    final height = textLineHeight * look.spacing;
    final base = _style(text, line, size).copyWith(height: height);
    final raised = <TextRun>[];
    TextSpan spanOf(TextRun run) {
      final letters = text.content.substring(run.start, run.end);
      final style = letterStyle(run.look, base);
      if (!isShifted(run.look)) return TextSpan(text: letters, style: style);
      raised.add(run);
      // It only keeps the room: what shows is painted higher or lower.
      return TextSpan(
        text: letters,
        style: style.copyWith(
          color: const Color(0x00000000),
          decoration: TextDecoration.none,
        ),
      );
    }

    final width = math.max(text.width - indent, size / 2);
    final aligned = rightToLeft || look.side != TextSide.start;
    final painter = TextPainter(
      text: look.runs.isEmpty
          ? TextSpan(text: said, style: base)
          : TextSpan(
              style: base,
              children: [
                for (final run in look.between(start, end)) spanOf(run),
              ],
            ),
      strutStyle: StrutStyle(
        fontFamily: TextFont.appName,
        fontSize: size,
        height: height,
        forceStrutHeight: true,
      ),
      textAlign: switch (look.side) {
        TextSide.start => TextAlign.start,
        TextSide.center => TextAlign.center,
        TextSide.end => TextAlign.end,
        TextSide.justified => TextAlign.justify,
      },
      textDirection: rightToLeft ? TextDirection.rtl : TextDirection.ltr,
    )..layout(minWidth: aligned && width.isFinite ? width : 0, maxWidth: width);
    final block = _Block(
      painter: painter,
      start: start,
      end: end,
      line: index,
      look: line,
      top: _height,
      left: rightToLeft ? 0 : indent,
      indent: indent,
      size: size,
      marker: marker,
      rightToLeft: rightToLeft,
      base: base,
    );
    _blocks.add(block);
    _height += painter.height;
    for (final run in raised) {
      _raise(block, run);
    }
  }

  /// Lays out the letters of [run] higher or lower than the others.
  void _raise(_Block block, TextRun run) {
    for (final (:start, :end, :box, :baseline) in _parts(
      block,
      run.start,
      run.end,
    )) {
      final style = letterStyle(run.look, block.base);
      final painter = TextPainter(
        text: TextSpan(text: text.content.substring(start, end), style: style),
        textDirection: block.painter.textDirection,
      )..layout();
      final at =
          baseline +
          shiftOf(run.look, block.size) -
          painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
      block.shifted.add((painter: painter, at: Offset(box.left, at)));
    }
  }

  /// The letters from [start] up to [end] of [block], a part for each line
  /// they're on, with where that is from the top left of the text.
  List<({int start, int end, Rect box, double baseline})> _parts(
    _Block block,
    int start,
    int end,
  ) {
    final parts = <({int start, int end, Rect box, double baseline})>[];
    for (final part in _cut(block, start, end)) {
      if (parts.isNotEmpty && parts.last.baseline == part.baseline) {
        parts.last = (
          start: parts.last.start,
          end: part.end,
          box: parts.last.box.expandToInclude(part.box),
          baseline: part.baseline,
        );
      } else {
        parts.add(part);
      }
    }
    return parts;
  }

  Iterable<({int start, int end, Rect box, double baseline})> _cut(
    _Block block,
    int start,
    int end,
  ) sync* {
    if (start >= end) return;
    final boxes = block.painter.getBoxesForSelection(
      TextSelection(
        baseOffset: start - block.start,
        extentOffset: end - block.start,
      ),
    );
    if (boxes.isEmpty) return;
    final top = boxes.first.top;
    final apart = boxes.any((box) => (box.top - top).abs() > block.size / 2);
    if (apart && end - start > 1) {
      final middle = _cutAt(start, end);
      yield* _cut(block, start, middle);
      yield* _cut(block, middle, end);
      return;
    }
    final box = boxes
        .map((box) => box.toRect())
        .reduce((a, b) => a.expandToInclude(b));
    yield (
      start: start,
      end: end,
      box: box.shift(Offset(block.left, block.top)),
      baseline: block.top + block.baselineAt(box.center.dy),
    );
  }

  /// The middle between [start] and [end], never within a character.
  int _cutAt(int start, int end) {
    final middle = (start + end) ~/ 2;
    final unit = text.content.codeUnitAt(middle);
    return middle > start + 1 && unit >= 0xDC00 && unit <= 0xDFFF
        ? middle - 1
        : middle;
  }

  /// The boxes around the letters from [start] up to [end], from the top
  /// left of the text.
  List<Rect> boxesOf(int start, int end) => [
    // All of a sticky note is behind its sign.
    if (text.isNote)
      Offset.zero & text.frame.size
    else
      for (final block in _blocks)
        if (start < block.end && end > block.start)
          for (final box in block.painter.getBoxesForSelection(
            TextSelection(
              baseOffset: math.max(start, block.start) - block.start,
              extentOffset: math.min(end, block.end) - block.start,
            ),
          ))
            box.toRect().shift(Offset(block.left, block.top)),
  ];

  /// Where the first line that goes below [height] starts; null if all of it
  /// fits, and never the very start.
  int? startOfLineBelow(double height) {
    if (_height <= height) return null;
    for (final block in _blocks) {
      if (block.top + block.painter.height <= height) continue;
      final line = block.painter.getLineBoundary(
        block.painter.getPositionForOffset(
          Offset(0, math.max(0, height - block.top)),
        ),
      );
      final start = block.start + line.start;
      if (start > 0) return start;
      return math.max(1, math.min(block.start + line.end, block.end));
    }
    return null;
  }

  void paint(Canvas canvas, Offset offset) {
    canvas
      ..save()
      ..translate(offset.dx, offset.dy);
    for (final block in _blocks) {
      block.painter.paint(canvas, Offset(block.left, block.top));
      for (final (:painter, :at) in block.shifted) {
        painter.paint(canvas, at);
      }
      final number = _numberOf(block);
      if (number != null) {
        number.painter.paint(canvas, number.at);
        number.painter.dispose();
      }
    }
    for (final sign in signs) {
      paintSign(canvas, sign);
    }
    canvas.restore();
  }

  /// The number or letter before [block], if it's in such a list.
  ({TextPainter painter, Offset at, double baseline})? _numberOf(_Block block) {
    if (block.look.marker != LineMarker.number &&
        block.look.marker != LineMarker.letter) {
      return null;
    }
    final painter = TextPainter(
      text: TextSpan(text: block.marker, style: block.base),
      textDirection: TextDirection.ltr,
    )..layout();
    final baseline = block.top + block.baselineAt(0);
    final gap = block.size * 0.4;
    return (
      painter: painter,
      baseline: baseline,
      at: Offset(
        block.rightToLeft
            ? block.left + text.width - block.indent + gap
            : block.left - gap - painter.width,
        baseline -
            painter.computeDistanceToActualBaseline(TextBaseline.alphabetic),
      ),
    );
  }

  /// The bullets and checkboxes before its lines.
  List<LineSign> get signs => [
    for (final block in _blocks)
      if (block.look.marker == LineMarker.bullet ||
          block.look.marker == LineMarker.checkbox)
        (
          look: block.look,
          line: block.line,
          color: text.color,
          box: Rect.fromCenter(
            center: Offset(
              block.rightToLeft
                  ? text.width - block.indent + block.size * 0.8
                  : block.left - block.size * 0.8,
              block.top + block.baselineAt(0) - block.size * 0.35,
            ),
            width: block.size * 0.8,
            height: block.size * 0.8,
          ),
        ),
  ];

  /// Its letters, word by word, for a PDF.
  List<TextPiece> get pieces {
    final pieces = <TextPiece>[];
    final look = text.look ?? TextLook.plain;
    for (final block in _blocks) {
      final said = text.content.substring(block.start, block.end);
      for (final word in RegExp(r'\S+').allMatches(said)) {
        for (final run in look.between(
          block.start + word.start,
          block.start + word.end,
        )) {
          for (final part in _parts(block, run.start, run.end)) {
            final style = letterStyle(run.look, block.base);
            pieces.add((
              text: text.content.substring(part.start, part.end),
              x: part.box.left,
              baseline: part.baseline + shiftOf(run.look, block.size),
              fontSize: style.fontSize!,
              color: run.look.color ?? text.color,
              bold: style.fontWeight == FontWeight.w700,
              italic: style.fontStyle == FontStyle.italic,
            ));
          }
        }
      }
      if (_numberOf(block) case (:final painter, :final at, :final baseline)) {
        painter.dispose();
        pieces.add((
          text: block.marker,
          x: at.dx,
          baseline: baseline,
          fontSize: block.size,
          color: text.color,
          bold: block.look.size != LineSize.normal,
          italic: false,
        ));
      }
    }
    return pieces;
  }

  /// What's behind its letters, for a PDF.
  List<({Rect box, int color})> get highlights => [
    for (final (:part, :run, block: _) in _marked)
      if (run.look.highlight case final color?) (box: part.box, color: color),
  ];

  /// The lines under and through its letters, for a PDF.
  List<TextStroke> get strokes => [
    for (final (:part, :run, :block) in _marked) ...[
      if (run.look.has(LetterMark.underline) || text.link != null)
        (
          from: part.box.left,
          to: part.box.right,
          y: part.baseline + block.size * 0.12,
          color: run.look.color ?? text.color,
        ),
      if (run.look.has(LetterMark.strike))
        (
          from: part.box.left,
          to: part.box.right,
          y: part.baseline - block.size * 0.27,
          color: run.look.color ?? text.color,
        ),
    ],
  ];

  Iterable<
    ({
      ({int start, int end, Rect box, double baseline}) part,
      TextRun run,
      _Block block,
    })
  >
  get _marked sync* {
    final look = text.look ?? TextLook.plain;
    for (final block in _blocks) {
      for (final run in look.between(block.start, block.end)) {
        if (run.look == LetterLook.plain && text.link == null) continue;
        for (final part in _parts(block, run.start, run.end)) {
          yield (part: part, run: run, block: block);
        }
      }
    }
  }

  void dispose() {
    for (final block in _blocks) {
      block.painter.dispose();
      for (final (:painter, at: _) in block.shifted) {
        painter.dispose();
      }
    }
  }

  static TextStyle _style(PageText text, LineLook line, double size) =>
      TextStyle(
        fontFamily: text.font ?? TextFont.appName,
        // For characters the font hasn't, or while it isn't here.
        fontFamilyFallback: const [TextFont.appName],
        fontSize: size,
        fontWeight: line.size == LineSize.normal ? null : FontWeight.w700,
        color: Color(text.color),
        decoration: text.link == null ? null : TextDecoration.underline,
        decorationColor: Color(text.color),
      );
}

/// Whether letters that look like [look] are higher or lower than others.
bool isShifted(LetterLook look) =>
    look.has(LetterMark.raised) || look.has(LetterMark.lowered);

/// How much lower letters that look like [look] stand, among others of
/// [size].
double shiftOf(LetterLook look, double size) => look.has(LetterMark.raised)
    ? -size * 0.36
    : look.has(LetterMark.lowered)
    ? size * 0.16
    : 0;

/// How letters that look like [look] are drawn, among others in [base].
TextStyle letterStyle(LetterLook look, TextStyle base) {
  if (look == LetterLook.plain) return base;
  final color = look.color == null ? null : Color(look.color!);
  return base.copyWith(
    fontSize: isShifted(look) ? base.fontSize! * 0.65 : null,
    fontWeight: look.has(LetterMark.bold) ? FontWeight.w700 : null,
    fontStyle: look.has(LetterMark.italic) ? FontStyle.italic : null,
    color: color,
    decorationColor: color,
    backgroundColor: look.highlight == null ? null : Color(look.highlight!),
    decoration: TextDecoration.combine([
      if (look.has(LetterMark.underline) ||
          base.decoration == TextDecoration.underline)
        TextDecoration.underline,
      if (look.has(LetterMark.strike)) TextDecoration.lineThrough,
    ]),
  );
}

class _Block {
  _Block({
    required this.painter,
    required this.start,
    required this.end,
    required this.line,
    required this.look,
    required this.top,
    required this.left,
    required this.indent,
    required this.size,
    required this.marker,
    required this.rightToLeft,
    required this.base,
  });

  final TextPainter painter;
  final int start;
  final int end;
  final int line;
  final LineLook look;
  final double top;
  final double left;
  final double indent;
  final double size;
  final String marker;
  final bool rightToLeft;
  final TextStyle base;

  /// Its higher and lower letters.
  final shifted = <({TextPainter painter, Offset at})>[];

  late final List<LineMetrics> _lines = painter.computeLineMetrics();

  /// Where the line of it nearest to [y] stands, both from its own top. One
  /// that says nothing yet has a baseline too.
  double baselineAt(double y) => _lines.isEmpty
      ? painter.computeDistanceToActualBaseline(TextBaseline.alphabetic)
      : _lines
            .reduce(
              (a, b) =>
                  (_middleOf(a) - y).abs() <= (_middleOf(b) - y).abs() ? a : b,
            )
            .baseline;

  static double _middleOf(LineMetrics line) =>
      line.baseline + (line.descent - line.ascent) / 2;
}

/// How large a sticky note's sign is, as a share of the letters' size.
const noteSize = 1.6;

/// The parts of a sticky note's sign in [box]: its paper, with a corner
/// folded over, that corner, and lines like writing.
({List<Offset> paper, List<Offset> corner, List<(Offset, Offset)> lines})
noteIn(Rect box) {
  final fold = box.width * 0.3;
  Offset at(double x, double y) =>
      box.topLeft + Offset(box.width * x, box.height * y);
  return (
    paper: [
      box.topLeft,
      box.topRight,
      box.bottomRight - Offset(0, fold),
      box.bottomRight - Offset(fold, 0),
      box.bottomLeft,
    ],
    corner: [
      box.bottomRight - Offset(0, fold),
      box.bottomRight - Offset(fold, fold),
      box.bottomRight - Offset(fold, 0),
    ],
    lines: [
      (at(0.2, 0.26), at(0.8, 0.26)),
      (at(0.2, 0.48), at(0.8, 0.48)),
      (at(0.2, 0.7), at(0.5, 0.7)),
    ],
  );
}

/// The dark color a sticky note's sign is drawn with on its own.
Color noteInk(Color paper) => shadeOf(paper, paper.computeLuminance() * 0.3);

/// Paints a sticky note's sign, on paper of [color].
void paintNote(Canvas canvas, Rect box, Color color) {
  final (:paper, :corner, :lines) = noteIn(box);
  final ink = noteInk(color);
  final line = Paint()
    ..color = ink
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = box.width * 0.06;
  final around = Path()..addPolygon(paper, true);
  canvas
    ..drawPath(around, Paint()..color = color)
    ..drawPath(around, line)
    ..drawPath(Path()..addPolygon(corner, true), Paint()..color = ink);
  for (final (from, to) in lines) {
    canvas.drawLine(from, to, line);
  }
}

/// Paints a bullet or a checkbox.
void paintSign(Canvas canvas, LineSign sign) {
  final (:look, :box, line: _, :color) = sign;
  final size = box.width;
  final stroke = Paint()
    ..color = Color(color)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = size * 0.09;
  final fill = Paint()..color = Color(color);
  if (look.marker == LineMarker.checkbox) {
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, Radius.circular(size * 0.15)),
      stroke,
    );
    if (look.isDone) {
      canvas.drawPoints(
        PointMode.polygon,
        tickIn(box),
        stroke..strokeWidth = size * 0.14,
      );
    }
    return;
  }
  switch (look.level % 3) {
    case 0:
      canvas.drawCircle(box.center, size * 0.2, fill);
    case 1:
      canvas.drawCircle(box.center, size * 0.19, stroke);
    default:
      canvas.drawRect(
        Rect.fromCenter(
          center: box.center,
          width: size * 0.36,
          height: size * 0.36,
        ),
        fill,
      );
  }
}

/// The corners of the tick in a checkbox.
List<Offset> tickIn(Rect box) => [
  box.topLeft + Offset(box.width * 0.24, box.height * 0.52),
  box.topLeft + Offset(box.width * 0.43, box.height * 0.71),
  box.topLeft + Offset(box.width * 0.77, box.height * 0.31),
];

/// How round the corners of a box around text are, and how thick its line
/// is, as shares of the letters' size.
const boxRoundness = 0.4;
const boxLine = 0.08;

/// The box behind text and around it, which reaches a little out of its
/// frame.
Rect boxAround(PageText text) => text.frame.inflate(text.fontSize * 0.6);

/// How wide the longest line of [text] is when no line wraps.
double unwrappedWidth(PageText text) {
  final laidOut = LaidOutText(text.copyWith(width: double.infinity));
  final width = laidOut.longestLine;
  laidOut.dispose();
  return width;
}

/// As many of [text]'s lines as fit in [height], at least one, in a frame as
/// high as they are, and the rest: empty if they all fit.
({PageText text, String rest}) firstLines(PageText text, double height) {
  final laidOut = LaidOutText(text);
  // The line that goes past [height] is the first that doesn't fit.
  final cut = laidOut.startOfLineBelow(height);
  laidOut.dispose();
  if (cut == null) return (text: fitted(text), rest: '');
  return (
    text: fitted(
      text.copyWith(content: text.content.substring(0, cut).trimRight()),
    ),
    rest: text.content.substring(cut).replaceFirst(_blankLines, '').trimRight(),
  );
}

final _blankLines = RegExp(r'^\s*\n');

/// [text] with its frame as high as its lines, or a table's rows, its first
/// line staying where it is.
PageText fitted(PageText text) {
  if (text.isNote) {
    final side = text.fontSize * noteSize;
    return text.copyWith(width: side, height: side);
  }
  final double height;
  if (text.table != null) {
    height = TableLayout(text).height;
  } else {
    final laidOut = LaidOutText(text);
    height = laidOut.height;
    laidOut.dispose();
  }
  if ((height - text.height).abs() < 0.01) return text;
  final middle =
      text.frame.center +
      turnedAbout(
        Offset.zero,
        Offset(0, (height - text.height) / 2),
        text.rotation,
      );
  return text.copyWith(
    x: middle.dx - text.width / 2,
    y: middle.dy - height / 2,
    height: height,
  );
}
