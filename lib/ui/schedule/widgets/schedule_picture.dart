import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../domain/models/class_schedule.dart';
import '../../../domain/models/schedule_font.dart';
import '../drawing/schedule_drawing.dart';
import '../drawing/schedule_pen.dart';

/// [schedule]'s picture, as big as fits, in the shape of its size.
class SchedulePreview extends StatelessWidget {
  const SchedulePreview({
    super.key,
    required this.schedule,
    this.photo,
    this.showsClock = false,
  });

  final ClassSchedule schedule;

  /// The user's photo, for designs with one behind them.
  final OpenedPhoto? photo;

  /// Whether the lock screen's clock and buttons show faintly where the
  /// picture leaves room for them. They aren't part of it.
  final bool showsClock;

  @override
  Widget build(BuildContext context) {
    final size = schedule.look.size;
    return Semantics(
      label: 'Picture of the schedule',
      image: true,
      child: AspectRatio(
        aspectRatio: size.width / size.height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.18),
                blurRadius: 12,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: RepaintBoundary(
            child: FittedBox(
              child: CustomPaint(
                size: Size(size.width.toDouble(), size.height.toDouble()),
                painter: SchedulePainter(
                  schedule,
                  photo: photo,
                  showsClock: showsClock,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Draws a schedule's picture, at the size of its look in pixels.
class SchedulePainter extends CustomPainter {
  /// Drawn again when one of the user's own fonts is ready.
  SchedulePainter(this.schedule, {this.photo, this.showsClock = false})
    : super(repaint: PaintingBinding.instance.systemFonts);

  final ClassSchedule schedule;
  final OpenedPhoto? photo;
  final bool showsClock;

  @override
  void paint(Canvas canvas, Size size) {
    final pen = paintSchedule(canvas, size, schedule, photo: photo);
    if (showsClock && schedule.look.size == ScheduleSize.phone) {
      _paintLockScreen(canvas, pen);
    }
  }

  /// The lock screen's clock and buttons over a phone's wallpaper, faintly.
  void _paintLockScreen(Canvas canvas, SchedulePen pen) {
    final size = pen.size;
    final look = pen.look;
    final unit = pen.unit;
    Color faint(Rect area) =>
        pen.inkOnFill(pen.backdropIn(area)).withValues(alpha: 0.4);
    if (look.clockSpace) {
      final area = Rect.fromLTWH(0, 0, size.width, clockHeightOn(size));
      var y = area.height * 0.3;
      for (final (words, height) in const [('Monday', 4.0), ('10:30', 17.0)]) {
        final painter = pen.words(
          words,
          size: height * unit,
          color: faint(area),
          width: size.width,
          align: TextAlign.center,
          font: ScheduleFont.plain,
        );
        pen.put(canvas, painter, Offset(0, y));
        y += height * 1.25 * unit;
      }
    }
    if (look.buttonSpace) {
      final high = size.height * buttonsShare;
      for (final x in const [0.14, 0.86]) {
        final center = Offset(size.width * x, size.height - high * 0.5);
        final area = Rect.fromCircle(center: center, radius: 6 * unit);
        canvas.drawCircle(
          center,
          6 * unit,
          Paint()..color = faint(area).withValues(alpha: 0.2),
        );
      }
    }
  }

  @override
  bool shouldRepaint(SchedulePainter oldDelegate) =>
      oldDelegate.schedule != schedule ||
      oldDelegate.photo != photo ||
      oldDelegate.showsClock != showsClock;
}

/// [schedule]'s picture as a PNG, as wide and high as [pixels] says, or its
/// look's size. As a wallpaper that the phone shows [zoom] times as large as
/// its screen, it's all on the part that can be seen, with only its
/// background around that.
Future<Uint8List> schedulePng(
  ClassSchedule schedule, {
  OpenedPhoto? photo,
  (int, int)? pixels,
  double zoom = 1,
}) async {
  final size = schedule.look.size;
  final (width, height) = pixels ?? (size.width, size.height);
  // In whole pixels, for sharp edges.
  double unseen(int side) => ((side - side / zoom) / 2).ceilToDouble();
  final (left, top) = (unseen(width), unseen(height));
  final recorder = ui.PictureRecorder();
  paintSchedule(
    Canvas(recorder)..translate(left, top),
    Size(width - 2 * left, height - 2 * top),
    schedule,
    photo: photo,
    around: EdgeInsets.symmetric(horizontal: left, vertical: top),
  );
  final picture = recorder.endRecording();
  final image = await picture.toImage(width, height);
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  } finally {
    image.dispose();
    picture.dispose();
  }
}
