import 'dart:math' as math;
import 'dart:ui';

import '../../../domain/models/stroke.dart';
import '../../../domain/models/tape_pattern.dart';

/// One step of an outline: a move, a line or a cubic curve, or closing it.
sealed class MotifStep {
  const MotifStep();
}

class MoveStep extends MotifStep {
  const MoveStep(this.to);
  final Offset to;
}

class LineStep extends MotifStep {
  const LineStep(this.to);
  final Offset to;
}

class CurveStep extends MotifStep {
  const CurveStep(this.handle1, this.handle2, this.to);
  final Offset handle1;
  final Offset handle2;
  final Offset to;
}

class CloseStep extends MotifStep {
  const CloseStep();
}

/// A filled outline in one color, in page points, ready for the screen or
/// a PDF.
class MotifShape {
  const MotifShape(this.steps, this.color);
  final List<MotifStep> steps;

  /// 32-bit ARGB.
  final int color;

  Path toPath() {
    final path = Path();
    for (final step in steps) {
      switch (step) {
        case MoveStep(:final to):
          path.moveTo(to.dx, to.dy);
        case LineStep(:final to):
          path.lineTo(to.dx, to.dy);
        case CurveStep(:final handle1, :final handle2, :final to):
          path.cubicTo(
            handle1.dx,
            handle1.dy,
            handle2.dx,
            handle2.dy,
            to.dx,
            to.dy,
          );
        case CloseStep():
          path.close();
      }
    }
    return path;
  }
}

/// Which color of the tape's set a part is drawn in.
enum _Ink { dark, light, accent, leaf, sun }

/// A part of a motif, in a box from -0.5 to 0.5 each way, y down.
typedef _Part = (_Ink, List<MotifStep>);

/// How far a cubic curve's handles reach to draw a quarter ellipse.
const _k = 0.5522847498;

List<MotifStep> _ellipse(double x, double y, double rx, double ry) => [
  MoveStep(Offset(x + rx, y)),
  CurveStep(
    Offset(x + rx, y + ry * _k),
    Offset(x + rx * _k, y + ry),
    Offset(x, y + ry),
  ),
  CurveStep(
    Offset(x - rx * _k, y + ry),
    Offset(x - rx, y + ry * _k),
    Offset(x - rx, y),
  ),
  CurveStep(
    Offset(x - rx, y - ry * _k),
    Offset(x - rx * _k, y - ry),
    Offset(x, y - ry),
  ),
  CurveStep(
    Offset(x + rx * _k, y - ry),
    Offset(x + rx, y - ry * _k),
    Offset(x + rx, y),
  ),
  const CloseStep(),
];

List<MotifStep> _circle(double x, double y, double r) => _ellipse(x, y, r, r);

List<MotifStep> _polygon(List<Offset> points) => [
  MoveStep(points.first),
  for (final point in points.skip(1)) LineStep(point),
  const CloseStep(),
];

List<MotifStep> _heartAt(double x, double y, double size) => [
  MoveStep(Offset(x, y + 0.38 * size)),
  CurveStep(
    Offset(x - 0.55 * size, y + 0.02 * size),
    Offset(x - 0.32 * size, y - 0.42 * size),
    Offset(x, y - 0.15 * size),
  ),
  CurveStep(
    Offset(x + 0.32 * size, y - 0.42 * size),
    Offset(x + 0.55 * size, y + 0.02 * size),
    Offset(x, y + 0.38 * size),
  ),
  const CloseStep(),
];

final List<_Part> _cat = [
  (
    _Ink.dark,
    [
      ..._ellipse(0, 0.08, 0.36, 0.3),
      ..._polygon(const [
        Offset(-0.34, -0.02),
        Offset(-0.3, -0.42),
        Offset(-0.04, -0.2),
      ]),
      ..._polygon(const [
        Offset(0.34, -0.02),
        Offset(0.3, -0.42),
        Offset(0.04, -0.2),
      ]),
    ],
  ),
  (_Ink.light, [..._circle(-0.13, 0.04, 0.055), ..._circle(0.13, 0.04, 0.055)]),
  (
    _Ink.accent,
    [
      ..._polygon(const [
        Offset(-0.05, 0.13),
        Offset(0.05, 0.13),
        Offset(0, 0.19),
      ]),
      ..._circle(-0.22, 0.17, 0.05),
      ..._circle(0.22, 0.17, 0.05),
    ],
  ),
];

final List<_Part> _paw = [
  (
    _Ink.dark,
    [
      ..._ellipse(0, 0.16, 0.22, 0.18),
      ..._ellipse(-0.27, -0.08, 0.085, 0.1),
      ..._ellipse(-0.1, -0.26, 0.085, 0.1),
      ..._ellipse(0.1, -0.26, 0.085, 0.1),
      ..._ellipse(0.27, -0.08, 0.085, 0.1),
    ],
  ),
];

final List<_Part> _bunny = [
  (
    _Ink.light,
    [
      ..._ellipse(-0.12, -0.2, 0.08, 0.22),
      ..._ellipse(0.12, -0.2, 0.08, 0.22),
      ..._ellipse(0, 0.16, 0.28, 0.24),
    ],
  ),
  (
    _Ink.accent,
    [
      ..._ellipse(-0.12, -0.2, 0.035, 0.15),
      ..._ellipse(0.12, -0.2, 0.035, 0.15),
    ],
  ),
  (
    _Ink.dark,
    [
      ..._circle(-0.1, 0.12, 0.035),
      ..._circle(0.1, 0.12, 0.035),
      ..._circle(0, 0.2, 0.03),
    ],
  ),
];

final List<_Part> _bear = [
  (
    _Ink.dark,
    [
      ..._circle(-0.25, -0.2, 0.12),
      ..._circle(0.25, -0.2, 0.12),
      ..._ellipse(0, 0.06, 0.34, 0.3),
    ],
  ),
  (_Ink.light, _ellipse(0, 0.16, 0.14, 0.1)),
  (
    _Ink.dark,
    [
      ..._circle(0, 0.12, 0.04),
      ..._circle(-0.13, -0.02, 0.04),
      ..._circle(0.13, -0.02, 0.04),
    ],
  ),
];

final List<_Part> _fish = [
  (
    _Ink.dark,
    [
      ..._ellipse(-0.06, 0, 0.3, 0.18),
      ..._polygon(const [
        Offset(0.18, 0),
        Offset(0.44, -0.2),
        Offset(0.44, 0.2),
      ]),
    ],
  ),
  (_Ink.light, _circle(-0.2, -0.04, 0.045)),
];

final List<_Part> _heart = [(_Ink.accent, _heartAt(0, 0, 1))];

final List<_Part> _star = [
  (
    _Ink.light,
    _polygon([
      for (var i = 0; i < 10; i++)
        Offset(
          math.cos(-math.pi / 2 + i * math.pi / 5) * (i.isEven ? 0.42 : 0.18),
          math.sin(-math.pi / 2 + i * math.pi / 5) * (i.isEven ? 0.42 : 0.18) +
              0.04,
        ),
    ]),
  ),
];

final List<_Part> _flower = [
  (
    _Ink.light,
    [
      for (var i = 0; i < 5; i++)
        ..._circle(
          math.cos(-math.pi / 2 + i * 2 * math.pi / 5) * 0.2,
          math.sin(-math.pi / 2 + i * 2 * math.pi / 5) * 0.2,
          0.15,
        ),
    ],
  ),
  (_Ink.sun, _circle(0, 0, 0.11)),
];

final List<_Part> _strawberry = [
  (
    _Ink.accent,
    [
      const MoveStep(Offset(0, 0.42)),
      const CurveStep(
        Offset(-0.42, 0.1),
        Offset(-0.36, -0.26),
        Offset(0, -0.2),
      ),
      const CurveStep(Offset(0.36, -0.26), Offset(0.42, 0.1), Offset(0, 0.42)),
      const CloseStep(),
    ],
  ),
  (
    _Ink.leaf,
    [
      ..._polygon(const [
        Offset(-0.22, -0.24),
        Offset(0, -0.36),
        Offset(0.22, -0.24),
        Offset(0, -0.16),
      ]),
    ],
  ),
  (
    _Ink.light,
    [
      ..._circle(-0.1, 0, 0.025),
      ..._circle(0.1, 0, 0.025),
      ..._circle(0, 0.14, 0.025),
      ..._circle(-0.12, 0.2, 0.022),
      ..._circle(0.12, 0.2, 0.022),
    ],
  ),
];

final List<_Part> _cloud = [
  (
    _Ink.light,
    [
      ..._circle(-0.2, 0.08, 0.16),
      ..._circle(0, -0.04, 0.22),
      ..._circle(0.21, 0.08, 0.15),
      ..._ellipse(0, 0.14, 0.32, 0.1),
    ],
  ),
];

final List<_Part> _dot = [
  (_Ink.light, [..._circle(-0.25, -0.2, 0.13), ..._circle(0.25, 0.2, 0.13)]),
];

/// The motifs [pattern] repeats, one after the other.
List<List<_Part>> _motifsOf(TapePattern pattern) => switch (pattern) {
  TapePattern.cats => [_cat, _paw],
  TapePattern.paws => [_paw],
  TapePattern.bunnies => [_bunny, _heart],
  TapePattern.bears => [_bear],
  TapePattern.fish => [_fish],
  TapePattern.hearts => [_heart],
  TapePattern.stars => [_star],
  TapePattern.flowers => [_flower],
  TapePattern.strawberries => [_strawberry],
  TapePattern.clouds => [_cloud],
  TapePattern.dots => [_dot],
};

/// The colors printed on tape of [tape]'s color: darker and lighter than
/// it, and a few to go with any.
int _colorOf(_Ink ink, Color tape) {
  final light = tape.computeLuminance() > 0.45;
  return switch (ink) {
    _Ink.dark => Color.lerp(tape, const Color(0xFF3B2449), light ? 0.62 : 0.4)!,
    _Ink.light => Color.lerp(tape, const Color(0xFFFFFFFF), 0.82)!,
    _Ink.accent => const Color(0xFFF06292),
    _Ink.leaf => const Color(0xFF66BB6A),
    _Ink.sun => const Color(0xFFFFCA28),
  }.toARGB32();
}

/// The most pictures printed along one strip: enough for one that goes back
/// and forth over a whole page. Drawing more would fill the memory.
const _mostMotifs = 3000;

/// The pictures printed along [stroke], if it's tape with a pattern, in
/// page points. They follow the strip's direction and stay inside it.
List<MotifShape> tapeMotifs(Stroke stroke) {
  final pattern = TapePattern.byName(stroke.pattern);
  final points = stroke.points;
  if (pattern == null || !stroke.tool.isTape || points.length < 2) {
    return const [];
  }
  final motifs = _motifsOf(pattern);
  final size = stroke.width * 0.66;
  var gap = stroke.width * 1.1;
  final tape = Color(stroke.color);
  final shapes = <MotifShape>[];
  var total = 0.0;
  for (var i = 1; i < points.length; i++) {
    total +=
        (Offset(points[i].x, points[i].y) -
                Offset(points[i - 1].x, points[i - 1].y))
            .distance;
  }
  // Rounded ends leave less room at each end.
  final inset = stroke.roundEnds.clamp(0.0, 1.0) * stroke.width * 0.25;
  final room = total - 2 * inset;
  // As many as fit whole, spread evenly from end to end.
  if (room < size) return const [];
  final count = math.min(((room - size) / gap).floor() + 1, _mostMotifs);
  if (count == _mostMotifs) gap = (room - size) / (count - 1);
  var along = inset + (room - (count - 1) * gap) / 2;
  final last = along + (count - 1) * gap;
  var walked = 0.0;
  var index = 0;
  for (var i = 1; i < points.length; i++) {
    final from = Offset(points[i - 1].x, points[i - 1].y);
    final to = Offset(points[i].x, points[i].y);
    final length = (to - from).distance;
    if (length == 0) continue;
    final direction = (to - from) / length;
    // Motifs stand upright when the strip runs left to right.
    final flip = direction.dx < 0 ? -1.0 : 1.0;
    final across = Offset(-direction.dy, direction.dx) * flip;
    final forward = direction * flip;
    while (along <= walked + length && along <= last + 0.001) {
      final center = from + direction * (along - walked);
      Offset place(Offset unit) =>
          center + forward * (unit.dx * size) + across * (unit.dy * size);
      for (final (ink, steps) in motifs[index % motifs.length]) {
        shapes.add(
          MotifShape([
            for (final step in steps)
              switch (step) {
                MoveStep(:final to) => MoveStep(place(to)),
                LineStep(:final to) => LineStep(place(to)),
                CurveStep(:final handle1, :final handle2, :final to) =>
                  CurveStep(place(handle1), place(handle2), place(to)),
                CloseStep() => step,
              },
          ], _colorOf(ink, tape)),
        );
      }
      index++;
      along += gap;
    }
    walked += length;
  }
  return shapes;
}
