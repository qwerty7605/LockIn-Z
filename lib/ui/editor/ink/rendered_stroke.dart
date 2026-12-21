import 'dart:ui';

import '../../../domain/models/stroke.dart';
import 'stroke_outline.dart';
import 'tape_outline.dart';
import 'tape_patterns.dart';

/// A stroke with its path built once, so repainting the page is cheap.
/// It's built when first needed, such as when its page first shows, and can
/// be let go of again: a big notebook has far more strokes than are ever in
/// view at once.
class RenderedStroke {
  RenderedStroke(this.stroke, {this._isComplete = true});

  final Stroke stroke;
  final bool _isComplete;

  /// The shape to draw with [paint], in page coordinates.
  Path get path => _path ??= _pathFor(stroke, _isComplete);
  Path? _path;
  late final Paint paint = _paintFor(stroke);

  /// For dark paper, where a highlight that multiplies with what's under it
  /// wouldn't show.
  late final Paint onDarkPaint = inkLook(stroke.tool).multiply
      ? (_paintFor(stroke)..blendMode = BlendMode.srcOver)
      : paint;

  /// For tape that shows what's under it: only a hint of where it is.
  late final Paint shownThroughPaint = _paintFor(stroke)
    ..color = paint.color.withValues(alpha: 0.25);

  /// The pictures printed on patterned tape, drawn over [path], with their
  /// paints.
  List<(Path, Paint)> get motifs => _motifs ??= [
    for (final motif in tapeMotifs(stroke))
      (motif.toPath(), Paint()..color = Color(motif.color)),
  ];
  List<(Path, Paint)>? _motifs;

  /// Lets go of [path] and [motifs], for a page far from view. They're
  /// built again when needed.
  void forgetShapes() {
    _path = null;
    _motifs = null;
  }

  /// Draws the stroke with [paint], and its pictures unless [plain].
  void paintOn(Canvas canvas, Paint paint, {bool plain = false}) {
    canvas.drawPath(path, paint);
    if (plain) return;
    for (final (path, paint) in motifs) {
      canvas.drawPath(path, paint);
    }
  }

  /// The area the stroke covers, in page coordinates.
  late final Rect bounds = isPolyline(stroke)
      ? path.getBounds().inflate(stroke.width / 2)
      : path.getBounds();
}

/// How see-through each tool's ink is, and whether it multiplies with what's
/// under it.
({double opacity, bool multiply}) inkLook(StrokeTool tool) => switch (tool) {
  StrokeTool.pen ||
  StrokeTool.brush ||
  StrokeTool.fineliner ||
  StrokeTool.fountain ||
  StrokeTool.calligraphy ||
  StrokeTool.line ||
  StrokeTool.tape => (opacity: 1, multiply: false),
  // Paper tape: what's under it shows a little.
  StrokeTool.washi => (opacity: 0.88, multiply: false),
  // Felt-tip ink: crossing strokes show a little darker.
  StrokeTool.marker => (opacity: 0.9, multiply: true),
  // Graphite: slightly see-through, so crossing lines look darker.
  StrokeTool.pencil || StrokeTool.pencilLine => (opacity: 0.8, multiply: false),
  // See-through, and multiplied so ink underneath stays dark, as with a
  // real highlighter.
  StrokeTool.highlighter ||
  StrokeTool.highlighterLine => (opacity: 0.4, multiply: true),
};

/// Whether even lines in [tool]'s ink end round, rather than cut straight
/// like tape.
bool hasRoundEnds(StrokeTool tool) => !tool.isTape;

/// Whether [stroke] is drawn as an even polyline, so shapes keep sharp
/// corners. Everything else is a filled outline whose width follows the
/// pressure.
bool isPolyline(Stroke stroke) =>
    stroke.tool.isEven && stroke.points.length > 1;

/// Whether [stroke] is tape with rounded ends, drawn filled from its
/// outline.
bool isRoundTape(Stroke stroke) =>
    stroke.tool.isTape && stroke.roundEnds > 0 && stroke.points.length > 1;

/// The outline of tape with rounded ends.
List<Offset> roundTapeOutline(Stroke stroke) => tapeOutline(
  [for (final point in stroke.points) Offset(point.x, point.y)],
  stroke.width,
  stroke.roundEnds,
);

Path _pathFor(Stroke stroke, bool isComplete) {
  final points = stroke.points;
  if (isRoundTape(stroke)) {
    return Path()..addPolygon(roundTapeOutline(stroke), true);
  }
  if (isPolyline(stroke)) {
    final path = Path()..moveTo(points.first.x, points.first.y);
    for (final point in points.skip(1)) {
      path.lineTo(point.x, point.y);
    }
    return path;
  }
  return strokeOutline(
    points,
    tool: stroke.tool,
    width: stroke.width,
    isComplete: isComplete,
  );
}

Paint _paintFor(Stroke stroke) {
  final color = Color(stroke.color);
  final look = inkLook(stroke.tool);
  final paint = Paint()
    ..color = color.withValues(alpha: color.a * look.opacity);
  if (isPolyline(stroke) && !isRoundTape(stroke)) {
    paint
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke.width
      ..strokeCap = hasRoundEnds(stroke.tool) ? StrokeCap.round : StrokeCap.butt
      ..strokeJoin = StrokeJoin.round;
  }
  if (look.multiply) paint.blendMode = BlendMode.multiply;
  return paint;
}
