import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

/// A line of the laser pointer, in page coordinates, its color as 32-bit
/// ARGB.
typedef LaserLine = ({int color, List<Offset> points});

/// The lines the laser pointer drew on a page. They're only on the screen:
/// never saved, undone or exported.
@immutable
class LaserMarks {
  const LaserMarks({this.lines = const [], this.isFading = false});

  /// How long the lines stay after the last one ends, and how long they
  /// take to fade.
  static const staysFor = Duration(milliseconds: 1200);
  static const fadesFor = Duration(milliseconds: 500);

  final List<LaserLine> lines;
  final bool isFading;

  LaserMarks startingAt(Offset point, int color) => LaserMarks(
    lines: [
      ...lines,
      (color: color, points: [point]),
    ],
  );

  /// The last line goes on to [point].
  LaserMarks goingTo(Offset point) => LaserMarks(
    lines: [
      ...lines.take(lines.length - 1),
      (color: lines.last.color, points: [...lines.last.points, point]),
    ],
  );

  LaserMarks get withoutLast =>
      LaserMarks(lines: lines.sublist(0, lines.length - 1));

  LaserMarks get fading => LaserMarks(lines: lines, isFading: true);
}

/// Shows [marks] and fades them.
class LaserLayer extends StatelessWidget {
  const LaserLayer(this.marks, {super.key, required this.pageWidth});

  final ValueListenable<LaserMarks> marks;

  /// The page's width in page coordinates.
  final double pageWidth;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
    valueListenable: marks,
    builder: (context, marks, _) => marks.lines.isEmpty
        ? const SizedBox.expand()
        : AnimatedOpacity(
            opacity: marks.isFading ? 0 : 1,
            duration: marks.isFading ? LaserMarks.fadesFor : Duration.zero,
            child: RepaintBoundary(
              child: CustomPaint(
                size: Size.infinite,
                painter: LaserPainter(marks, pageWidth: pageWidth),
              ),
            ),
          ),
  );
}

/// Draws lines of light, as wide at any zoom: a white middle in a glow, so
/// they stand out on any paper.
class LaserPainter extends CustomPainter {
  const LaserPainter(this.marks, {required this.pageWidth});

  final LaserMarks marks;
  final double pageWidth;

  static const _glow = 12.0;
  static const _light = 5.0;
  static const _middle = 1.8;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.width / pageWidth;
    for (final (:color, :points) in marks.lines) {
      for (final (width, shade) in [
        (_glow, Color(color).withValues(alpha: 0.25)),
        (_light, Color(color)),
        (_middle, const Color(0xFFFFFFFF)),
      ]) {
        final paint = Paint()..color = shade;
        final first = points.first * scale;
        if (points.length == 1) {
          canvas.drawCircle(first, width / 2, paint);
          continue;
        }
        final path = Path()..moveTo(first.dx, first.dy);
        for (final point in points.skip(1)) {
          path.lineTo(point.dx * scale, point.dy * scale);
        }
        canvas.drawPath(
          path,
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round
            ..strokeJoin = StrokeJoin.round,
        );
      }
    }
  }

  @override
  bool shouldRepaint(LaserPainter oldDelegate) =>
      oldDelegate.marks != marks || oldDelegate.pageWidth != pageWidth;
}
