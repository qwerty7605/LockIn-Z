import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../domain/models/class_schedule.dart';
import '../../../domain/models/schedule_font.dart';
import '../../core/readable_color.dart';
import 'schedule_backdrop.dart';
import 'schedule_days.dart';
import 'schedule_doodles.dart';
import 'schedule_header.dart';
import 'schedule_pen.dart';
import 'schedule_week.dart';

/// Draws [schedule]'s picture on [canvas], [size] big, with the user's
/// [photo] if its design has one. Its background goes on [around] it.
/// Returns the pen it was drawn with, which knows where everything is.
SchedulePen paintSchedule(
  Canvas canvas,
  Size size,
  ClassSchedule schedule, {
  OpenedPhoto? photo,
  EdgeInsets around = EdgeInsets.zero,
}) {
  // What's on it is drawn first, on its own, so that the patterns and
  // drawings behind can keep clear of the words.
  var pen = SchedulePen(schedule, size, photo: photo);
  var (:content, :sheet) = _contentOf(pen);
  final hasPanel = pen.design.panel != SchedulePanel.none;
  if (pen.hasPhoto && !hasPanel) {
    // Again in colors for the parts of the photo that words turned out to
    // stand on, which leaves more of it as it is.
    content.dispose();
    pen = SchedulePen.again(pen);
    (:content, :sheet) = _contentOf(pen);
  }

  canvas
    ..save()
    ..clipRect(around.inflateRect(Offset.zero & size));
  if (around == EdgeInsets.zero) {
    paintBackdrop(canvas, pen);
  } else {
    _paintBackdropAround(canvas, pen);
  }
  if (hasPanel) {
    canvas.save();
    if (pen.turned case final turned?) canvas.transform(turned.storage);
    paintPanel(canvas, pen, sheet);
    canvas.restore();
  }
  final look = pen.look;
  final isPhone = look.size == ScheduleSize.phone;
  final unit = pen.unit;
  paintDoodles(
    canvas,
    pen,
    // Clear of the lock screen's clock and buttons.
    within: Rect.fromLTRB(
      1.2 * unit,
      isPhone && look.clockSpace ? pen.sheet.top - 5 * unit : 1.2 * unit,
      size.width - 1.2 * unit,
      isPhone && look.buttonSpace ? pen.sheet.bottom : size.height - 1.2 * unit,
    ),
  );
  canvas
    ..drawPicture(content)
    ..restore();
  content.dispose();
  return pen;
}

/// Draws the background of [pen]'s picture and, on every side of it, the
/// same mirrored, so that it goes on where the picture ends.
void _paintBackdropAround(Canvas canvas, SchedulePen pen) {
  final Size(:width, :height) = pen.size;
  final recorder = ui.PictureRecorder();
  paintBackdrop(Canvas(recorder)..clipRect(Offset.zero & pen.size), pen);
  final backdrop = recorder.endRecording();
  for (final x in const [-1, 0, 1]) {
    for (final y in const [-1, 0, 1]) {
      canvas
        ..save()
        ..translate(x == 1 ? 2 * width : 0, y == 1 ? 2 * height : 0)
        ..scale(x == 0 ? 1 : -1, y == 0 ? 1 : -1)
        ..drawPicture(backdrop)
        ..restore();
    }
  }
  backdrop.dispose();
}

/// Everything [pen]'s picture says, and the sheet it's on.
({ui.Picture content, Rect sheet}) _contentOf(SchedulePen pen) {
  final Size(:width, :height) = pen.size;
  final unit = pen.unit;
  final look = pen.look;
  final design = pen.design;
  var sheet = pen.sheet;
  final bottom = sheet.bottom;
  final recorder = ui.PictureRecorder();
  final content = Canvas(recorder);
  if (look.showCredit) {
    // Under the sheet, if there's one.
    final stands = pen.backdropIn(
      Rect.fromLTRB(
        sheet.right - 9 * unit,
        bottom - 2.4 * unit,
        sheet.right,
        bottom,
      ),
    );
    final ink = pen.inkOnFill(stands);
    final soft = Color.lerp(ink, stands.first, 0.12)!;
    bool reads(Color color) =>
        stands.every((under) => contrastOf(color, under) >= 4.5);
    final credit = pen.words(
      'LockIn Z',
      size: 1.8 * unit,
      color: reads(soft) ? soft : ink,
      width: sheet.width,
      bold: true,
      align: TextAlign.right,
      font: ScheduleFont.plain,
      halo: pen.hasPhoto || !reads(ink),
    );
    final creditHeight = credit.height;
    pen.put(content, credit, Offset(sheet.left, bottom - creditHeight));
    // Its color is for that corner only.
    pen.bare.clear();
    sheet = Rect.fromLTRB(
      sheet.left,
      sheet.top,
      sheet.right,
      sheet.bottom - creditHeight - 1.2 * unit,
    );
  }

  Rect inside = sheet;
  if (design.panel != SchedulePanel.none) {
    if (design.tilt != 0) {
      // Small enough for its corners to stay on the picture.
      final angle = design.tilt.abs() * math.pi / 180;
      final (sin, cos) = (math.sin(angle), math.cos(angle));
      final both = math.cos(2 * angle);
      final wide = (sheet.width * cos - sheet.height * sin) / both;
      final high = (sheet.height * cos - sheet.width * sin) / both;
      sheet = Rect.fromCenter(
        center: sheet.center,
        width: math.max(wide, sheet.width * 0.6),
        height: math.max(high, sheet.height * 0.6),
      );
      pen.turned =
          Matrix4.translationValues(sheet.center.dx, sheet.center.dy, 0)
            ..rotateZ(design.tilt * math.pi / 180)
            ..translateByDouble(-sheet.center.dx, -sheet.center.dy, 0, 1);
      content.transform(pen.turned!.storage);
    }
    inside = sheet.deflate(SchedulePen.panelInset * unit);
  }

  final header = paintHeader(content, pen, inside);
  var under = inside.bottom;
  if (design.panel == SchedulePanel.receipt) {
    // Receipts end in a bar code.
    final bars = Rect.fromLTRB(
      inside.left + inside.width * 0.18,
      under - 4.6 * unit,
      inside.right - inside.width * 0.18,
      under - 0.6 * unit,
    );
    paintBars(content, pen, bars);
    pen.keepOff(bars);
    under = bars.top - 1.4 * unit;
  }
  if (design.doodles != ScheduleDoodles.none && width < height * 1.1) {
    // Room for a row of drawings under the classes. Wide pictures have it
    // beside the title.
    under -= (3 + 7 * design.doodleAmount) * unit;
  }
  if (pen.note.isNotEmpty) {
    final note = pen.words(
      pen.note,
      font: ScheduleFont.of(design.titleFont).isScript
          ? design.titleFont
          : design.textFont,
      size: 2.7 * unit * design.textSize,
      color: pen.groundInk,
      width: inside.width,
      lines: 2,
      align: TextAlign.center,
      halo: pen.needsHalo,
      even: true,
    );
    final noteHeight = note.height;
    pen.put(content, note, Offset(inside.left, under - noteHeight));
    under -= noteHeight + 1.6 * unit;
  }
  final area = Rect.fromLTRB(
    inside.left,
    inside.top + (header == 0 ? 0 : header + 2.2 * unit),
    inside.right,
    under,
  );
  if (pen.schedule.meetings.isEmpty) {
    final painter = pen.words(
      'Add classes to see them here',
      size: 3 * unit,
      color: pen.groundMuted,
      width: area.width,
      lines: 2,
      align: TextAlign.center,
      halo: pen.needsHalo,
    );
    pen.put(
      content,
      painter,
      Offset(area.left, area.center.dy - painter.height / 2),
    );
  } else {
    switch (design.layout) {
      case ScheduleLayout.grid:
        paintWeek(content, pen, area);
      case ScheduleLayout.table:
        paintTable(content, pen, area);
      case _:
        paintDays(content, pen, area);
    }
  }
  return (content: recorder.endRecording(), sheet: sheet);
}
