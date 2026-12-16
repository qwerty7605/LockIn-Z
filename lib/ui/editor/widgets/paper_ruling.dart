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

/// Distance between ruled lines: about 7.8 mm, between college and wide rule.
const paperLineSpacing = 22.0;

/// Space above the first ruled line, for a heading, and the margin line's
/// distance from the left edge: one inch each.
const paperTopSpace = 72.0;
const paperMarginLine = 72.0;

/// Size of grid squares and distance between dots: 5 mm.
const paperGridSpacing = 72 / 25.4 * 5;

const _lineColor = Color(0xFFC5D5E8);
const _marginColor = Color(0xFFF2B8B5);
const _dotColor = Color(0xFFA9B7C1);

/// The marks of [style] on a page of [pageSize], in points. Spacing is in
/// points too, so it scales with the page like real paper.
List<RulingMarks> paperRuling(PaperStyle style, Size pageSize) {
  final width = pageSize.width;
  final height = pageSize.height;
  return switch (style) {
    PaperStyle.blank => const [],
    PaperStyle.lined => [
      RulingMarks.lines(
        [
          for (
            var y = paperTopSpace;
            y < height - paperLineSpacing;
            y += paperLineSpacing
          ) ...[Offset(0, y), Offset(width, y)],
        ],
        color: _lineColor,
        width: 0.6,
      ),
      RulingMarks.lines(
        [const Offset(paperMarginLine, 0), Offset(paperMarginLine, height)],
        color: _marginColor,
        width: 0.8,
      ),
    ],
    PaperStyle.grid => [
      RulingMarks.lines(
        [
          for (var x = paperGridSpacing; x < width; x += paperGridSpacing) ...[
            Offset(x, 0),
            Offset(x, height),
          ],
          for (var y = paperGridSpacing; y < height; y += paperGridSpacing) ...[
            Offset(0, y),
            Offset(width, y),
          ],
        ],
        color: _lineColor,
        width: 0.4,
      ),
    ],
    PaperStyle.dotted => [
      RulingMarks.dots(
        [
          for (var x = paperGridSpacing; x < width; x += paperGridSpacing)
            for (var y = paperGridSpacing; y < height; y += paperGridSpacing)
              Offset(x, y),
        ],
        color: _dotColor,
        width: 1.4,
      ),
    ],
  };
}
