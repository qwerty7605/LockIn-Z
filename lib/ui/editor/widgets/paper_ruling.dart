import 'dart:math' as math;
import 'dart:ui';

import '../../../domain/models/notebook_page.dart';

/// Lines or dots of one color and size, ruled on paper.
class RulingMarks {
  const RulingMarks.lines(
    this.points, {
    required this.color,
    required this.width,
  }) : areDots = false;

  const RulingMarks.dots(
    this.points, {
    required this.color,
    required this.width,
  }) : areDots = true;

  /// For lines, each line's two ends one after the other; for dots, their
  /// centers. In points.
  final List<Offset> points;
  final Color color;

  /// The lines' thickness or the dots' diameter, in points.
  final double width;
  final bool areDots;
}

/// Space above the first ruled line, for a heading, and the margin line's
/// distance from the left edge: one inch each.
const paperTopSpace = 72.0;
const paperMarginLine = 72.0;

const _lineColor = Color(0xFFC5D5E8);
const _marginColor = Color(0xFFF2B8B5);
const _dotColor = Color(0xFFA9B7C1);

/// Whether paper of [color] is dark enough to need light lines.
bool isDarkPaper(int color) => Color(color).computeLuminance() < 0.2;

/// Lines, margin and dots that show on [paper] without standing out.
({Color line, Color margin, Color dot}) _colorsOn(PagePaper paper) {
  final base = Color(paper.color);
  Color mix(int color, double share) =>
      Color.lerp(base, Color(color), share)!.withValues(alpha: 1);
  final (:line, :margin, :dot) = paper.color == PagePaper.white
      ? (line: _lineColor, margin: _marginColor, dot: _dotColor)
      : isDarkPaper(paper.color)
      ? (
          line: mix(0xFFFFFFFF, 0.25),
          margin: mix(0xFFEF9A9A, 0.5),
          dot: mix(0xFFFFFFFF, 0.45),
        )
      : (
          line: mix(0xFF37526E, 0.25),
          margin: mix(0xFFD9534F, 0.4),
          dot: mix(0xFF263238, 0.4),
        );
  return switch (paper.lineColor) {
    final picked? => (line: Color(picked), margin: margin, dot: Color(picked)),
    null => (line: line, margin: margin, dot: dot),
  };
}

/// How far down the next line to write on is on [paper], in points: as far
/// as its lines are apart, about [usual] in whole squares on squared paper,
/// or just [usual] where there's nothing to write on.
double writingLineOn(PagePaper paper, {required double usual}) {
  final spacing = paper.spacingPoints;
  return switch (paper.style) {
    PaperStyle.lined ||
    PaperStyle.cornell ||
    PaperStyle.checklist ||
    PaperStyle.twoColumns ||
    PaperStyle.calligraphy => spacing,
    PaperStyle.handwriting => spacing * _handwritingRow,
    PaperStyle.music => spacing * (_staff + _staffGap),
    PaperStyle.grid ||
    PaperStyle.boldGrid ||
    PaperStyle.dotted => math.max(1, (usual / spacing).round()) * spacing,
    PaperStyle.blank || PaperStyle.isometric || PaperStyle.hexagons => usual,
  };
}

/// Where writing starts on [paper] on a page of [pageSize]: how far from
/// the left, or from the left and the top where there's no margin, and the
/// first line to write on from the top, if it has lines for that.
({double left, double? line}) writingStartOn(PagePaper paper, Size pageSize) {
  final side = math.min(_side, pageSize.width * 0.1);
  final line = paperTopSpace + paper.spacingPoints;
  return switch (paper.style) {
    PaperStyle.lined ||
    PaperStyle.handwriting => (left: paperMarginLine, line: line),
    PaperStyle.cornell => (left: cornellParts(pageSize).cueRight, line: line),
    PaperStyle.checklist => (left: 0, line: line),
    PaperStyle.twoColumns || PaperStyle.calligraphy => (left: side, line: line),
    _ => (left: side, line: null),
  };
}

/// How far from the sides writing starts where no line marks a margin.
const _side = 36.0;

/// How many spaces high a staff is, the gap to the next one, and a row to
/// learn to write on with the room for tails.
const _staff = 4;
const _staffGap = 7;
const _handwritingRow = 1.6;

/// The most squares a page is ruled in: far more than on a poster. Drawing
/// more would fill the phone's memory.
const _mostSquares = 400000;

/// The marks of [paper] on a page of [pageSize], in points. Spacing is in
/// points too, so it scales with the page like real paper; on a page as big
/// as a wall it's wider.
List<RulingMarks> paperRuling(PagePaper paper, Size pageSize) {
  final width = pageSize.width;
  final height = pageSize.height;
  var spacing = paper.spacingPoints;
  while (width / spacing * (height / spacing) > _mostSquares) {
    spacing *= 2;
  }
  final colors = _colorsOn(paper);
  return switch (paper.style) {
    PaperStyle.blank => const [],
    PaperStyle.lined => [
      RulingMarks.lines(
        [
          for (var y = paperTopSpace; y < height - spacing; y += spacing) ...[
            Offset(0, y),
            Offset(width, y),
          ],
        ],
        color: colors.line,
        width: 0.6,
      ),
      RulingMarks.lines(
        [const Offset(paperMarginLine, 0), Offset(paperMarginLine, height)],
        color: colors.margin,
        width: 0.8,
      ),
    ],
    PaperStyle.grid => [
      RulingMarks.lines(
        [
          for (var x = spacing; x < width; x += spacing) ...[
            Offset(x, 0),
            Offset(x, height),
          ],
          for (var y = spacing; y < height; y += spacing) ...[
            Offset(0, y),
            Offset(width, y),
          ],
        ],
        color: colors.line,
        width: 0.4,
      ),
    ],
    PaperStyle.dotted => [
      RulingMarks.dots(
        [
          for (var x = spacing; x < width; x += spacing)
            for (var y = spacing; y < height; y += spacing) Offset(x, y),
        ],
        color: colors.dot,
        width: 1.4,
      ),
    ],
    PaperStyle.cornell => _cornell(pageSize, spacing, colors),
    PaperStyle.checklist => _checklist(pageSize, spacing, colors),
    PaperStyle.music => _music(pageSize, spacing, colors),
    PaperStyle.boldGrid => _boldGrid(pageSize, spacing, colors),
    PaperStyle.hexagons => _hexagons(pageSize, spacing, colors),
    PaperStyle.handwriting => _handwriting(pageSize, spacing, colors),
    PaperStyle.twoColumns => _twoColumns(pageSize, spacing, colors),
    PaperStyle.calligraphy => _calligraphy(pageSize, spacing, colors),
    PaperStyle.isometric => [
      RulingMarks.dots(
        [
          for (
            var (y, row) = (spacing, 0);
            y < height;
            (y, row) = (y + spacing * math.sqrt(3) / 2, row + 1)
          )
            for (
              var x = row.isOdd ? spacing * 1.5 : spacing;
              x < width;
              x += spacing
            )
              Offset(x, y),
        ],
        color: colors.dot,
        width: 1.4,
      ),
    ],
  };
}

/// Where a Cornell page's cue column ends and its summary starts.
({double cueRight, double summaryTop}) cornellParts(Size pageSize) =>
    (cueRight: pageSize.width * 0.3, summaryTop: pageSize.height * 0.8);

List<RulingMarks> _cornell(
  Size pageSize,
  double spacing,
  ({Color line, Color margin, Color dot}) colors,
) {
  final Size(:width, :height) = pageSize;
  final (:cueRight, :summaryTop) = cornellParts(pageSize);
  return [
    RulingMarks.lines(
      [
        for (var y = paperTopSpace; y < height - spacing; y += spacing) ...[
          Offset(0, y),
          Offset(width, y),
        ],
      ],
      color: colors.line,
      width: 0.6,
    ),
    RulingMarks.lines(
      [
        const Offset(0, paperTopSpace),
        Offset(width, paperTopSpace),
        Offset(cueRight, paperTopSpace),
        Offset(cueRight, summaryTop),
        Offset(0, summaryTop),
        Offset(width, summaryTop),
      ],
      color: colors.margin,
      width: 1.2,
    ),
  ];
}

List<RulingMarks> _checklist(
  Size pageSize,
  double spacing,
  ({Color line, Color margin, Color dot}) colors,
) {
  final Size(:width, :height) = pageSize;
  final box = spacing * 0.5;
  const left = 36.0;
  return [
    RulingMarks.lines(
      [
        for (var y = paperTopSpace; y < height - spacing; y += spacing) ...[
          Offset(0, y),
          Offset(width, y),
        ],
      ],
      color: colors.line,
      width: 0.6,
    ),
    RulingMarks.lines(
      [
        for (
          var y = paperTopSpace + spacing;
          y < height - spacing;
          y += spacing
        ) ...[
          // The box sits on the line, like a word.
          for (final (from, to) in [
            (Offset(left, y - box * 1.3), Offset(left + box, y - box * 1.3)),
            (
              Offset(left + box, y - box * 1.3),
              Offset(left + box, y - box * 0.3),
            ),
            (Offset(left + box, y - box * 0.3), Offset(left, y - box * 0.3)),
            (Offset(left, y - box * 0.3), Offset(left, y - box * 1.3)),
          ]) ...[from, to],
        ],
      ],
      color: colors.margin,
      width: 0.9,
    ),
  ];
}

List<RulingMarks> _music(
  Size pageSize,
  double spacing,
  ({Color line, Color margin, Color dot}) colors,
) {
  final Size(:width, :height) = pageSize;
  final staff = spacing * _staff;
  final gap = spacing * _staffGap;
  return [
    RulingMarks.lines(
      [
        for (
          var top = paperTopSpace;
          top + staff < height - _side;
          top += staff + gap
        )
          for (var line = 0; line < 5; line++) ...[
            Offset(_side, top + line * spacing),
            Offset(width - _side, top + line * spacing),
          ],
      ],
      color: Color.lerp(colors.line, const Color(0xFF000000), 0.35)!,
      width: 0.6,
    ),
  ];
}

typedef _Colors = ({Color line, Color margin, Color dot});

/// Lines across [pageSize] [spacing] apart, below the space for a heading.
List<Offset> _rows(Size pageSize, double spacing) => [
  for (var y = paperTopSpace; y < pageSize.height - spacing; y += spacing) ...[
    Offset(0, y),
    Offset(pageSize.width, y),
  ],
];

List<RulingMarks> _boldGrid(Size pageSize, double spacing, _Colors colors) {
  final Size(:width, :height) = pageSize;
  final thin = <Offset>[];
  final bold = <Offset>[];
  for (var (x, i) = (spacing, 1); x < width; (x, i) = (x + spacing, i + 1)) {
    (i % 5 == 0 ? bold : thin).addAll([Offset(x, 0), Offset(x, height)]);
  }
  for (var (y, i) = (spacing, 1); y < height; (y, i) = (y + spacing, i + 1)) {
    (i % 5 == 0 ? bold : thin).addAll([Offset(0, y), Offset(width, y)]);
  }
  return [
    RulingMarks.lines(thin, color: colors.line, width: 0.4),
    RulingMarks.lines(bold, color: colors.line, width: 1.1),
  ];
}

/// Flat-topped hexagons with sides [side] long, cut off at the page's
/// edges.
List<RulingMarks> _hexagons(Size pageSize, double side, _Colors colors) {
  final Size(:width, :height) = pageSize;
  final rise = side * math.sqrt(3) / 2;
  final points = <Offset>[];
  for (
    var (x, column) = (0.0, 0);
    x - side < width;
    (x, column) = (x + side * 1.5, column + 1)
  ) {
    for (var y = column.isOdd ? rise : 0.0; y - rise < height; y += rise * 2) {
      final corners = [
        for (var k = 0; k < 6; k++)
          Offset(
            x + side * math.cos(math.pi / 3 * k),
            y + side * math.sin(math.pi / 3 * k),
          ),
      ];
      // Each hexagon draws the three sides on its right; its neighbors
      // draw the rest.
      for (var k = 0; k < 3; k++) {
        if (_clip(corners[(k + 5) % 6], corners[k], pageSize) case (
          final from,
          final to,
        )) {
          points.addAll([from, to]);
        }
      }
    }
  }
  return [RulingMarks.lines(points, color: colors.line, width: 0.5)];
}

List<RulingMarks> _handwriting(Size pageSize, double spacing, _Colors colors) {
  final Size(:width, :height) = pageSize;
  const dash = 5.0;
  const gap = 4.0;
  final solid = <Offset>[];
  final dashed = <Offset>[];
  // Below each line of writing, room for the tails of g, j, p and y.
  for (
    var top = paperTopSpace;
    top + spacing < height - spacing * 0.6;
    top += spacing * _handwritingRow
  ) {
    solid.addAll([
      Offset(0, top),
      Offset(width, top),
      Offset(0, top + spacing),
      Offset(width, top + spacing),
    ]);
    final middle = top + spacing / 2;
    for (var x = 0.0; x < width; x += dash + gap) {
      dashed.addAll([
        Offset(x, middle),
        Offset(math.min(x + dash, width), middle),
      ]);
    }
  }
  return [
    RulingMarks.lines(solid, color: colors.line, width: 0.8),
    RulingMarks.lines(dashed, color: colors.line, width: 0.5),
    RulingMarks.lines(
      [const Offset(paperMarginLine, 0), Offset(paperMarginLine, height)],
      color: colors.margin,
      width: 0.8,
    ),
  ];
}

List<RulingMarks> _twoColumns(Size pageSize, double spacing, _Colors colors) {
  final middle = pageSize.width / 2;
  return [
    RulingMarks.lines(_rows(pageSize, spacing), color: colors.line, width: 0.6),
    RulingMarks.lines(
      [Offset(middle, paperTopSpace), Offset(middle, pageSize.height)],
      color: colors.margin,
      width: 0.8,
    ),
  ];
}

/// How far calligraphy's slanting lines lean from lying flat.
const _slant = 55 * math.pi / 180;

List<RulingMarks> _calligraphy(Size pageSize, double spacing, _Colors colors) {
  final Size(:width, :height) = pageSize;
  final across = (height - paperTopSpace) / math.tan(_slant);
  final slants = <Offset>[];
  for (var x = -across; x < width; x += spacing * 2) {
    if (_clip(Offset(x, height), Offset(x + across, paperTopSpace), pageSize)
        case (final from, final to)) {
      slants.addAll([from, to]);
    }
  }
  return [
    RulingMarks.lines(_rows(pageSize, spacing), color: colors.line, width: 0.6),
    RulingMarks.lines(slants, color: colors.line, width: 0.35),
  ];
}

/// The part of the line from [from] to [to] on a page of [pageSize], or
/// null if it's all off the page.
(Offset, Offset)? _clip(Offset from, Offset to, Size pageSize) {
  // Liang and Barsky's way: how far along the line it enters and leaves.
  var enter = 0.0;
  var leave = 1.0;
  final delta = to - from;
  for (final (step, room) in [
    (-delta.dx, from.dx),
    (delta.dx, pageSize.width - from.dx),
    (-delta.dy, from.dy),
    (delta.dy, pageSize.height - from.dy),
  ]) {
    if (step == 0) {
      if (room < 0) return null;
      continue;
    }
    final at = room / step;
    if (step < 0) {
      enter = math.max(enter, at);
    } else {
      leave = math.min(leave, at);
    }
  }
  if (enter >= leave) return null;
  // Rounding can leave an end a hair off the page.
  Offset onPage(Offset point) => Offset(
    point.dx.clamp(0, pageSize.width),
    point.dy.clamp(0, pageSize.height),
  );
  return (onPage(from + delta * enter), onPage(from + delta * leave));
}
