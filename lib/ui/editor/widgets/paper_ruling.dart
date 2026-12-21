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

/// The marks of [paper] on a page of [pageSize], in points. Spacing is in
/// points too, so it scales with the page like real paper.
List<RulingMarks> paperRuling(PagePaper paper, Size pageSize) {
  final width = pageSize.width;
  final height = pageSize.height;
  final spacing = paper.spacingPoints;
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
  const side = 36.0;
  final staff = spacing * 4;
  final gap = spacing * 7;
  return [
    RulingMarks.lines(
      [
        for (
          var top = paperTopSpace;
          top + staff < height - side;
          top += staff + gap
        )
          for (var line = 0; line < 5; line++) ...[
            Offset(side, top + line * spacing),
            Offset(width - side, top + line * spacing),
          ],
      ],
      color: Color.lerp(colors.line, const Color(0xFF000000), 0.35)!,
      width: 0.6,
    ),
  ];
}
