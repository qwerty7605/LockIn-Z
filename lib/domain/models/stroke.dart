/// The drawing tools that leave ink. Stored by name, so values can be added
/// but never renamed.
enum StrokeTool {
  pen,
  pencil,
  brush,
  highlighter,

  /// An even line through the points, with sharp corners, for shapes.
  line,

  /// The same in pencil, and in highlighter, for strokes made straight or
  /// into a neat shape.
  pencilLine,
  highlighterLine,

  /// A strip that hides what's under it until it's tapped, for learning
  /// things by heart.
  tape,

  /// Pen kinds: an even, fine line whatever the pressure; a fountain pen,
  /// thin to thick with pressure and tapered; and a calligraphy pen, whose
  /// flat nib draws thick or thin by the stroke's direction.
  fineliner,
  fountain,
  calligraphy,

  /// A brush kind: a broad felt tip with an even width.
  marker,

  /// Tape that only decorates, often with a pattern, and doesn't hide
  /// what's under it.
  washi;

  /// The kinds the pen and the brush can draw with, the first being each
  /// one's own.
  static const penKinds = [pen, fineliner, fountain, calligraphy];
  static const brushKinds = [brush, marker];

  /// Tape that hides, for learning by heart, and tape that decorates.
  static const tapeKinds = [tape, washi];

  /// Whether it's tape of either kind, drawn in strips with square ends.
  bool get isTape => this == tape || this == washi;

  /// What the user calls it.
  String get label => switch (this) {
    pen => 'Ballpoint',
    fineliner => 'Fineliner',
    fountain => 'Fountain pen',
    calligraphy => 'Calligraphy',
    brush => 'Brush pen',
    marker => 'Marker',
    pencil => 'Pencil',
    highlighter => 'Highlighter',
    line => 'Line',
    pencilLine => 'Pencil line',
    highlighterLine => 'Highlighter line',
    tape => 'Hides to learn',
    washi => 'Decorates',
  };

  /// Whether it draws an even line through the points, corners and all,
  /// rather than one that flows and follows the pressure.
  bool get isEven => switch (this) {
    line || pencilLine || highlighterLine || tape || washi => true,
    pen ||
    pencil ||
    brush ||
    highlighter ||
    fineliner ||
    fountain ||
    calligraphy ||
    marker => false,
  };

  /// What draws even lines that look like this tool's.
  StrokeTool get even => switch (this) {
    pen ||
    brush ||
    line ||
    fineliner ||
    fountain ||
    calligraphy ||
    marker => line,
    pencil || pencilLine => pencilLine,
    highlighter || highlighterLine => highlighterLine,
    tape => tape,
    washi => washi,
  };
}

/// One sampled point of a stroke, in page coordinates (PDF points).
class StrokePoint {
  const StrokePoint({
    required this.x,
    required this.y,
    this.pressure = defaultPressure,
    this.tilt = 0,
    this.orientation = 0,
    this.time = 0,
  });

  /// Used for fingers and mice, which don't sense pressure. Draws a stroke at
  /// exactly its base width.
  static const defaultPressure = 0.5;

  final double x;
  final double y;

  /// From 0 (lightest touch) to 1 (hardest press).
  final double pressure;

  /// Radians from upright: 0 when the pen is perpendicular to the screen,
  /// up to π/2 when it lies flat.
  final double tilt;

  /// Radians; the direction the pen points along the screen.
  final double orientation;

  /// Milliseconds since the stroke started, so a recording can be replayed
  /// from the moment this point was written.
  final int time;
}

/// A finished stroke of ink on a page.
class Stroke {
  const Stroke({
    required this.id,
    required this.pageId,
    required this.tool,
    required this.color,
    required this.width,
    required this.points,
    required this.startedAt,
    this.pattern,
    this.roundEnds = 0,
  });

  final String id;
  final String pageId;
  final StrokeTool tool;

  /// For tape, the [TapePattern] printed on it by name; null for plain.
  final String? pattern;

  /// For tape, how round its ends are: 0 cut square, 1 a half circle, like
  /// a stadium. The tape stays as long either way.
  final double roundEnds;

  /// 32-bit ARGB, as returned by `Color.toARGB32()`.
  final int color;

  /// Base width in page points. Pressure makes the line thinner or thicker.
  final double width;

  final List<StrokePoint> points;

  /// When the first point was drawn, in UTC. Strokes are painted in this
  /// order, and recordings use it to find the moment a stroke was written.
  final DateTime startedAt;

  Stroke copyWith({
    String? id,
    int? color,
    double? width,
    List<StrokePoint>? points,
    double? roundEnds,
  }) => Stroke(
    id: id ?? this.id,
    pageId: pageId,
    tool: tool,
    color: color ?? this.color,
    width: width ?? this.width,
    points: points ?? this.points,
    startedAt: startedAt,
    pattern: pattern,
    roundEnds: roundEnds ?? this.roundEnds,
  );
}
