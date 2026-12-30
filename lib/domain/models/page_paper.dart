import 'planner_template.dart';

export 'planner_template.dart';

/// The ruling printed on a page. Stored by name, so values can be added but
/// never renamed.
enum PaperStyle {
  blank,

  /// 22 points, between college and wide rule.
  lined(22 / pointsPerMm),
  grid(5),
  dotted(5),

  /// Cornell notes: a cue column on the left, notes on the right and a
  /// summary at the bottom, all lined.
  cornell(22 / pointsPerMm),

  /// Lines with a box at the start of each, to tick off.
  checklist(9),

  /// Music staves of five lines; the spacing is between a staff's lines.
  music(2),

  /// Dots in triangles, for drawing in 3D.
  isometric(5),

  /// Squares with every fifth line bolder, like engineering paper.
  boldGrid(5),

  /// Hexagons, for chemistry and maps; the spacing is a side's length.
  hexagons(5),

  /// Lines for learning to write: a dashed line halfway between two solid
  /// ones, with room under them for tails. The spacing is from the top line
  /// to the bottom one.
  handwriting(10),

  /// Lined, in two columns, such as for words and their meanings.
  twoColumns(22 / pointsPerMm),

  /// Lined, with lines slanting like italic letters, for calligraphy.
  calligraphy(10);

  const PaperStyle([this.defaultSpacing = 0]);

  /// The space between lines or dots unless the user picks another, in
  /// millimeters.
  final double defaultSpacing;
}

/// Points, the unit of a page's coordinates, in a millimeter.
const pointsPerMm = 72 / 25.4;

/// What a page looks like before anything is written on it.
class PagePaper {
  const PagePaper({
    this.style = PaperStyle.blank,
    this.spacing,
    this.color = white,
    this.lineColor,
    this.template,
  });

  /// For a planner notebook's page, the year, month, week or day printed on
  /// it. It stays with the page whatever paper is picked.
  final PlannerTemplate? template;

  static const white = 0xFFFFFFFF;

  /// The least and most space between lines or dots, in millimeters.
  static const minSpacing = 2.0;
  static const maxSpacing = 15.0;

  final PaperStyle style;

  /// The space between lines or dots in millimeters, or null for the
  /// style's usual one.
  final double? spacing;

  /// The paper's own color, as opaque 32-bit ARGB. Pages from PDFs keep the
  /// PDF's.
  final int color;

  /// The color of lines and dots, or null for one that suits the paper.
  final int? lineColor;

  /// The space between lines or dots, in millimeters.
  double get spacingMm =>
      (spacing ?? style.defaultSpacing).clamp(minSpacing, maxSpacing);

  /// The space between lines or dots, in points.
  double get spacingPoints => spacingMm * pointsPerMm;

  /// Other lines, as far apart as is usual for them.
  PagePaper withStyle(PaperStyle style) => PagePaper(
    style: style,
    color: color,
    lineColor: lineColor,
    template: template,
  );

  PagePaper withSpacing(double spacing) => PagePaper(
    style: style,
    spacing: spacing,
    color: color,
    lineColor: lineColor,
    template: template,
  );

  PagePaper withColor(int color) => PagePaper(
    style: style,
    spacing: spacing,
    color: color,
    lineColor: lineColor,
    template: template,
  );

  PagePaper withLineColor(int? lineColor) => PagePaper(
    style: style,
    spacing: spacing,
    color: color,
    lineColor: lineColor,
    template: template,
  );

  /// The same paper with [template]'s printing.
  PagePaper withTemplate(PlannerTemplate template) => PagePaper(
    style: style,
    spacing: spacing,
    color: color,
    lineColor: lineColor,
    template: template,
  );

  /// The same paper without a planner's printing, for a page added after.
  PagePaper get withoutTemplate => template == null
      ? this
      : PagePaper(
          style: style,
          spacing: spacing,
          color: color,
          lineColor: lineColor,
        );

  @override
  bool operator ==(Object other) =>
      other is PagePaper &&
      other.style == style &&
      other.spacing == spacing &&
      other.color == color &&
      other.lineColor == lineColor &&
      other.template == template;

  @override
  int get hashCode => Object.hash(style, spacing, color, lineColor, template);

  @override
  String toString() => 'PagePaper($style, $spacing mm, $color, $lineColor)';
}
