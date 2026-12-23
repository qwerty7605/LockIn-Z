import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../domain/models/class_schedule.dart';
import '../../core/readable_color.dart';
import 'schedule_pen.dart';

/// Draws the week in [area]: a column a day, with the hours down the side.
void paintWeek(Canvas canvas, SchedulePen pen, Rect area) =>
    _Week(canvas, pen, area).paint();

/// Draws the week in [area] as a table: a row for each time classes meet.
/// With too many different times for that, it's drawn as [paintWeek] does.
void paintTable(Canvas canvas, SchedulePen pen, Rect area) {
  final table = _Table(canvas, pen, area);
  if (table.slots.length * 4.6 * pen.unit > area.height - 6 * pen.unit) {
    paintWeek(canvas, pen, area);
  } else {
    table.paint();
  }
}

/// Draws the days' names in a row, each in the middle of its column, as
/// long as they all fit. [columnOf] is where a day's column is.
void _paintDayNames(
  Canvas canvas,
  SchedulePen pen,
  Rect row,
  double columnWidth,
) {
  final unit = pen.unit;
  final design = pen.design;
  final style = design.dayStyle;
  if (style == ScheduleDayStyle.band) {
    pen.box(
      canvas,
      row,
      BoxSkin(fill: pen.accent, stands: [pen.accent]),
      radius: pen.radiusOf(row, most: 4),
      shadow: false,
    );
  }
  final size = 2.35 * unit * design.textSize;
  final spacing = design.dayCapitals ? 0.12 * unit : 0.0;
  final width = columnWidth - (style == ScheduleDayStyle.pill ? 2.4 : 1) * unit;
  final names = [
    if (design.dayNames == ScheduleDayNames.long) ScheduleDayNames.long,
    if (design.dayNames != ScheduleDayNames.letter) ScheduleDayNames.short,
    ScheduleDayNames.letter,
  ];
  final fitting = names.firstWhere(
    (names) => pen.week.every(
      (day) =>
          pen.widthOf(
            pen.dayName(day.weekday, names),
            pen.dayFont,
            size,
            bold: true,
            spacing: spacing,
          ) <=
          width,
    ),
    orElse: () => ScheduleDayNames.letter,
  );
  for (final day in pen.week) {
    final left = row.left + day.index * columnWidth;
    var ink = pen.groundInk;
    if (style == ScheduleDayStyle.band) ink = pen.inkOnFill([pen.accent]);
    if (style == ScheduleDayStyle.pill) {
      final color = design.colorDays ? pen.dayColor(day) : pen.accent;
      final pill = Rect.fromLTRB(
        left + 0.35 * unit,
        row.top,
        left + columnWidth - 0.35 * unit,
        row.bottom,
      );
      pen.box(
        canvas,
        pill,
        BoxSkin(fill: color, stands: [color]),
        radius: math.min(pill.height / 2, (0.4 + design.corners * 6) * unit),
        shadow: false,
      );
      ink = pen.inkOnFill([color]);
    }
    final painter = pen.words(
      pen.dayName(day.weekday, fitting),
      font: pen.dayFont,
      size: size,
      color: ink,
      width: width,
      bold: true,
      align: TextAlign.center,
      spacing: spacing,
      halo: style == ScheduleDayStyle.plain && pen.needsHalo,
    );
    pen.put(
      canvas,
      painter,
      Offset(
        left + (columnWidth - width) / 2,
        row.center.dy - painter.height / 2,
      ),
    );
  }
}

/// The shade over [day]'s column, if it has one.
Color? _shadeOf(SchedulePen pen, ScheduleDay day) {
  final design = pen.design;
  if (design.lines != ScheduleLines.columns) return null;
  if (!design.colorDays && day.index.isOdd) return null;
  return (design.colorDays ? pen.dayColor(day) : pen.accent).withValues(
    alpha: pen.ground.first.computeLuminance() < 0.2 ? 0.2 : 0.14,
  );
}

/// The colors behind [day]'s classes, with [shade] over them.
List<Color> _under(SchedulePen pen, Color? shade) => shade == null
    ? pen.ground
    : [for (final each in pen.ground) Color.alphaBlend(shade, each)];

/// Draws the shades behind the columns in [grid].
void _paintColumns(
  Canvas canvas,
  SchedulePen pen,
  Rect grid,
  double columnWidth,
) {
  final design = pen.design;
  for (final day in pen.week) {
    final shade = _shadeOf(pen, day);
    if (shade == null) continue;
    final column = Rect.fromLTWH(
      grid.left + day.index * columnWidth,
      grid.top,
      columnWidth,
      grid.height,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        design.colorDays ? column.deflate(0.3 * pen.unit) : column,
        Radius.circular(design.corners * 3 * pen.unit),
      ),
      Paint()..color = shade,
    );
  }
}

Color _lineColor(SchedulePen pen) =>
    Color.lerp(pen.ground.first, pen.groundInk, switch (pen.design.lines) {
      ScheduleLines.drawn => 0.75,
      ScheduleLines.dotted => 0.45,
      _ => 0.16,
    })!;

class _Week {
  _Week(this.canvas, this.pen, this.area)
    : design = pen.design,
      unit = pen.unit;

  final Canvas canvas;
  final SchedulePen pen;
  final Rect area;
  final ScheduleDesign design;
  final double unit;

  void paint() {
    var (firstHour, lastHour) = pen.schedule.hours;
    // A few hours at least: a week with one class isn't one huge box.
    while (lastHour - firstHour < 6) {
      if (lastHour < 24) lastHour++;
      if (lastHour - firstHour < 6 && firstHour > 0) firstHour--;
    }
    final hours = lastHour - firstHour;
    final labelSize = 1.85 * unit * math.min(1.15, design.textSize);
    final labelWidth =
        pen.widthOf(
          pen.look.twentyFourHour ? '00:00' : '12 AM',
          design.textFont,
          labelSize,
          bold: true,
        ) +
        2.2 * unit;
    final headerHeight = 5.2 * unit * math.max(1, design.textSize * 0.9);
    final columnWidth = (area.width - labelWidth) / pen.week.length;
    final top = area.top + headerHeight + 0.9 * unit;
    final hourHeight = (area.bottom - top) / hours;
    final left = area.left + labelWidth;
    final grid = Rect.fromLTRB(left, top, area.right, area.bottom);

    _paintDayNames(
      canvas,
      pen,
      Rect.fromLTWH(left, area.top, grid.width, headerHeight),
      columnWidth,
    );
    _paintColumns(canvas, pen, grid, columnWidth);
    pen.keepOff(area);

    double at(int minutes) =>
        top + (minutes - firstHour * 60) / 60 * hourHeight;
    final blocks = [
      for (final day in pen.week)
        // Side by side where they overlap.
        for (final (:item, :lane, :lanes) in _lanes(day.classes))
          (
            day: day,
            item: item,
            rect: Rect.fromLTRB(
              left + (day.index + lane / lanes) * columnWidth,
              at(item.$2.start),
              left + (day.index + (lane + 1) / lanes) * columnWidth,
              at(item.$2.end),
            ).deflate(0.35 * unit),
          ),
    ];

    final free = [
      if (design.freePeriods)
        for (final day in pen.week)
          for (final (start, end) in _gaps(day))
            if (Rect.fromLTRB(
                  left + day.index * columnWidth,
                  at(start),
                  left + (day.index + 1) * columnWidth,
                  at(end),
                ).deflate(0.35 * unit)
                case final rect when rect.height >= 2 * unit)
              (day: day, rect: rect),
    ];

    // The lines go around the classes, as some see-through ones have words
    // on them, and around what's free.
    final color = _lineColor(pen);
    if (design.lines != ScheduleLines.columns) {
      canvas.save();
      for (final rect in [
        for (final each in blocks) each.rect,
        for (final each in free) each.rect,
      ]) {
        canvas.clipRect(rect, clipOp: ui.ClipOp.difference);
      }
      for (var h = 0; h <= hours; h++) {
        final y = top + h * hourHeight;
        pen.line(canvas, Offset(left, y), Offset(area.right, y), color: color);
      }
      if (design.lines == ScheduleLines.thin ||
          design.lines == ScheduleLines.drawn) {
        for (var i = 0; i <= pen.week.length; i++) {
          final x = left + i * columnWidth;
          pen.line(
            canvas,
            Offset(x, top),
            Offset(x, area.bottom),
            color: color,
          );
        }
      }
      canvas.restore();
    }

    // The hours down the side, or every other one if they're that close.
    final every = math.max(1, (1.3 * labelSize / hourHeight).ceil());
    for (var h = 0; h < hours; h += every) {
      final y = top + h * hourHeight;
      final painter = pen.words(
        pen.hourLabel(firstHour + h),
        size: labelSize,
        color: pen.groundMuted,
        width: labelWidth - 1.2 * unit,
        bold: true,
        align: TextAlign.right,
        halo: pen.needsHalo,
      );
      // Beside its line, where there is one. The first is under it, or as
      // far as the next one leaves room for.
      final height = painter.height;
      final up =
          design.lines == ScheduleLines.none ||
              design.lines == ScheduleLines.columns
          ? 0.0
          : h > 0
          ? height * 0.5
          : (height * 1.5 - every * hourHeight).clamp(0.0, height * 0.5);
      pen.put(canvas, painter, Offset(area.left, y - up));
    }
    for (final (:day, :rect) in free) {
      _free(rect, day);
    }
    for (final (:day, :item, :rect) in blocks) {
      _block(rect, day, item.$1, item.$2);
    }
  }

  /// The times between [day]'s classes, half an hour or more.
  List<(int, int)> _gaps(ScheduleDay day) {
    final gaps = <(int, int)>[];
    var end = -1;
    for (final (_, meeting) in day.classes) {
      if (end >= 0 && meeting.start - end >= 30) gaps.add((end, meeting.start));
      end = math.max(end, meeting.end);
    }
    return gaps;
  }

  void _free(Rect box, ScheduleDay day) {
    final shade = pen.groundInk.withValues(alpha: 0.07);
    canvas.drawRRect(
      RRect.fromRectAndRadius(box, Radius.circular(pen.radiusOf(box))),
      Paint()..color = shade,
    );
    pen.keepOff(box);
    final painter = pen.words(
      'Free',
      size: 1.7 * unit * design.textSize,
      color: legible(pen.groundMuted, [
        for (final each in _under(pen, _shadeOf(pen, day)))
          Color.alphaBlend(shade, each),
      ]),
      width: box.width - unit,
      align: TextAlign.center,
      halo: pen.needsHalo,
    );
    if (painter.height > box.height) {
      painter.dispose();
      return;
    }
    pen.put(
      canvas,
      painter,
      Offset(box.left + unit / 2, box.center.dy - painter.height / 2),
    );
  }

  void _block(
    Rect rect,
    ScheduleDay day,
    ScheduleClass each,
    ClassMeeting meeting,
  ) {
    final skin = pen.classSkin(
      pen.colorOf(each, day),
      other: pen.isOther(each),
      on: _under(pen, _shadeOf(pen, day)),
    );
    pen.box(canvas, rect, skin, radius: pen.radiusOf(rect, most: 5));
    final round = skin.isBare ? 0.0 : pen.radiusOf(rect);
    final inset = math.max(
      math.min(1.6 * unit, 0.5 * unit + round * 0.28),
      pen.insideOf(skin, round),
    );
    final left = rect.left + inset + (skin.bar == null ? 0.2 : 0.9) * unit;
    final width = rect.right - inset - left;
    if (width < 2 * unit || rect.height < 2 * unit) return;
    final top = rect.top + inset * 0.8;
    final bottom = rect.bottom - inset * 0.6;
    final inner = Rect.fromLTRB(left, top, left + width, bottom);
    canvas
      ..save()
      ..clipRect(rect);
    // Beside another class at the same time there may be no room for words
    // across.
    if (width < 7.5 * unit && inner.height > 1.2 * width) {
      pen.sideways(
        canvas,
        // They start at the bottom.
        Rect.fromLTRB(left, top, left + width, rect.bottom - inset * 1.3),
        (rect) => _putWords(rect, each, meeting, skin, inMiddle: true),
      );
    } else {
      _putWords(inner, each, meeting, skin);
    }
    canvas.restore();
  }

  void _putWords(
    Rect rect,
    ScheduleClass each,
    ClassMeeting meeting,
    BoxSkin skin, {
    bool inMiddle = false,
  }) {
    final painters = _blockWords(
      each,
      meeting,
      skin,
      width: rect.width,
      room: rect.height + (inMiddle ? 0 : 0.4 * unit),
    );
    final total = painters.fold(0.0, (sum, painter) => sum + painter.height);
    var y = design.centered || inMiddle
        ? math.max(rect.top, rect.center.dy - total / 2)
        : rect.top;
    for (final painter in painters) {
      final height = painter.height;
      pen.put(canvas, painter, Offset(rect.left, y));
      y += height;
    }
  }

  /// A class's name, and as many of its time, room and the rest as fit in
  /// [room] under it. A name comes whole before anything else: smaller
  /// words, or fewer of the rest, rather than a name that's cut.
  List<TextPainter> _blockWords(
    ScheduleClass each,
    ClassMeeting meeting,
    BoxSkin skin, {
    required double width,
    required double room,
  }) {
    final ink = pen.inkOn(skin);
    final muted = pen.mutedOn(skin);
    final halo = pen.needsHaloIn(skin);
    final align = design.centered ? TextAlign.center : TextAlign.left;
    final name = pen.namesOf(each).$1;
    final details = [pen.timeRange(meeting), ...pen.detailsOf(each, meeting)];
    final fit = (width / (12 * unit)).clamp(0.75, 1.2) * design.textSize;
    for (var shown = details.length; shown >= 0; shown--) {
      for (final smaller in const [1.0, 0.92, 0.84, 0.76, 0.68]) {
        final nameSize = 2.1 * unit * fit * smaller;
        final rest = [
          for (final detail in details.take(shown))
            pen.words(
              detail,
              size: 1.72 * unit * fit * smaller,
              color: muted,
              width: width,
              align: align,
              halo: halo,
            ),
        ];
        final nameRoom =
            room - rest.fold(0.0, (sum, painter) => sum + painter.height);
        final painter = pen.words(
          name,
          size: nameSize,
          color: ink,
          width: width,
          bold: true,
          align: align,
          lines: math.max(1, (nameRoom / (nameSize * 1.2)).floor()),
          smallest: 0.85,
          halo: halo,
        );
        final isLast = shown == 0 && smaller == 0.68;
        if (isLast ||
            pen.isWhole(painter, name) && painter.height <= nameRoom) {
          return [painter, ...rest];
        }
        painter.dispose();
        for (final painter in rest) {
          painter.dispose();
        }
      }
    }
    return const [];
  }

  /// [meetings] each with a lane, and how many lanes its group of
  /// overlapping meetings needs.
  List<({(ScheduleClass, ClassMeeting) item, int lane, int lanes})> _lanes(
    List<(ScheduleClass, ClassMeeting)> meetings,
  ) {
    final placed =
        <({(ScheduleClass, ClassMeeting) item, int lane, int lanes})>[];
    var group = <({(ScheduleClass, ClassMeeting) item, int lane})>[];
    var groupEnd = -1;
    final laneEnds = <int>[];
    void closeGroup() {
      for (final (:item, :lane) in group) {
        placed.add((item: item, lane: lane, lanes: laneEnds.length));
      }
      group = [];
      laneEnds.clear();
    }

    for (final item in meetings) {
      final meeting = item.$2;
      if (meeting.start >= groupEnd) closeGroup();
      var lane = laneEnds.indexWhere((end) => end <= meeting.start);
      if (lane < 0) {
        lane = laneEnds.length;
        laneEnds.add(meeting.end);
      } else {
        laneEnds[lane] = meeting.end;
      }
      group.add((item: item, lane: lane));
      groupEnd = math.max(groupEnd, meeting.end);
    }
    closeGroup();
    return placed;
  }
}

class _Table {
  _Table(this.canvas, this.pen, this.area)
    : design = pen.design,
      unit = pen.unit;

  final Canvas canvas;
  final SchedulePen pen;
  final Rect area;
  final ScheduleDesign design;
  final double unit;

  /// The times classes meet, earliest first.
  late final List<(int, int)> slots =
      {
        for (final (_, meeting) in pen.schedule.meetings)
          (meeting.start, meeting.end),
      }.toList()..sort(
        (a, b) => a.$1 != b.$1 ? a.$1.compareTo(b.$1) : a.$2.compareTo(b.$2),
      );

  void paint() {
    final headerHeight = 5.2 * unit * math.max(1, design.textSize * 0.9);
    final timeWidth = math.min(13 * unit, area.width * 0.16);
    final columnWidth = (area.width - timeWidth) / pen.week.length;
    final top = area.top + headerHeight;
    final room = area.bottom - top;

    // Smaller words until every row fits.
    var scale = 1.2 * design.textSize;
    var heights = <double>[];
    var needed = 0.0;
    for (var tries = 0; tries < 10; tries++) {
      heights = [
        for (final slot in slots)
          math.max(
            4 * unit * scale,
            pen.week.fold(
              _time(null, slot, Rect.zero, timeWidth, scale),
              (most, day) => math.max(
                most,
                _cell(null, day, slot, Rect.zero, columnWidth, scale),
              ),
            ),
          ),
      ];
      needed = heights.fold(0.0, (sum, height) => sum + height);
      if (needed <= room) break;
      scale *= math.max(0.6, room / needed) * 0.98;
    }
    final spare = math.max(0.0, room - needed) / slots.length;
    final rows = [
      for (final height in heights)
        height + math.min(spare, math.max(4 * unit, height * 0.7)),
    ];
    final bottom = top + rows.fold(0.0, (sum, height) => sum + height);
    final left = area.left + timeWidth;
    final frame = Rect.fromLTRB(area.left, area.top, area.right, bottom);
    pen.keepOff(frame);

    _paintColumns(
      canvas,
      pen,
      Rect.fromLTRB(left, top, area.right, bottom),
      columnWidth,
    );
    final isPill = design.dayStyle == ScheduleDayStyle.pill;
    _paintDayNames(
      canvas,
      pen,
      isPill
          ? Rect.fromLTRB(left, area.top, area.right, top - 0.6 * unit)
          : design.dayStyle == ScheduleDayStyle.band
          ? Rect.fromLTRB(left, area.top, area.right, top)
          : Rect.fromLTRB(left, area.top, area.right, top),
      columnWidth,
    );
    final color = _lineColor(pen);
    if (design.lines != ScheduleLines.columns) {
      for (var i = 0; i <= pen.week.length; i++) {
        final x = left + i * columnWidth;
        pen.line(canvas, Offset(x, area.top), Offset(x, bottom), color: color);
      }
      for (final (from, to) in [
        (frame.topLeft, frame.topRight),
        (frame.topLeft, frame.bottomLeft),
      ]) {
        pen.line(canvas, from, to, color: color);
      }
    }
    var y = top;
    for (final (i, slot) in slots.indexed) {
      if (design.lines != ScheduleLines.columns) {
        pen.line(
          canvas,
          Offset(area.left, y),
          Offset(area.right, y),
          color: color,
        );
      }
      final row = Rect.fromLTWH(area.left, y, area.width, rows[i]);
      _time(canvas, slot, row, timeWidth, scale);
      for (final day in pen.week) {
        _cell(
          canvas,
          day,
          slot,
          Rect.fromLTWH(
            left + day.index * columnWidth,
            y,
            columnWidth,
            rows[i],
          ),
          columnWidth,
          scale,
        );
      }
      y += rows[i];
    }
    if (design.lines != ScheduleLines.columns) {
      pen.line(
        canvas,
        Offset(area.left, bottom),
        Offset(area.right, bottom),
        color: color,
      );
    }
  }

  /// Draws a row's time, or only measures it without a [canvas]; returns
  /// the height it needs.
  double _time(
    Canvas? canvas,
    (int, int) slot,
    Rect row,
    double width,
    double scale,
  ) {
    final painter = pen.words(
      pen.timeRange(
        ClassMeeting(weekdays: const {1}, start: slot.$1, end: slot.$2),
      ),
      size: 1.75 * unit * scale,
      color: pen.groundMuted,
      width: width - 1.2 * unit,
      bold: true,
      lines: 2,
      align: TextAlign.center,
      halo: pen.needsHalo,
    );
    final height = painter.height + 1.4 * unit * scale;
    if (canvas == null) {
      painter.dispose();
    } else {
      pen.put(
        canvas,
        painter,
        Offset(row.left + 0.6 * unit, row.center.dy - painter.height / 2),
      );
    }
    return height;
  }

  /// Draws [day]'s classes at [slot] in [cell], or only measures them
  /// without a [canvas]; returns the height they need.
  double _cell(
    Canvas? canvas,
    ScheduleDay day,
    (int, int) slot,
    Rect cell,
    double width,
    double scale,
  ) {
    final here = [
      for (final (each, meeting) in day.classes)
        if ((meeting.start, meeting.end) == slot) (each, meeting),
    ];
    if (here.isEmpty) return 0;
    final inset = 0.4 * unit;
    final align = design.centered ? TextAlign.center : TextAlign.left;
    var needed = 0.0;
    for (final (i, (each, meeting)) in here.indexed) {
      final skin = pen.classSkin(
        pen.colorOf(each, day),
        other: pen.isOther(each),
        on: _under(pen, _shadeOf(pen, day)),
      );
      final halo = pen.needsHaloIn(skin);
      final bar = skin.bar == null ? 0.0 : 0.6 * unit;
      // Clear of round corners, mostly at the sides if there's room.
      final round = design.corners * 4 * unit;
      final (across, down) = width > 20 * unit ? (0.53, 0.12) : (0.3, 0.3);
      final least = 0.7 * unit * scale;
      final padX = math.max(least, pen.insideOf(skin, round, share: across));
      final padY = math.max(least, pen.insideOf(skin, round, share: down));
      final textWidth = width - 2 * inset - 2 * padX;
      final painters = [
        pen.words(
          pen.namesOf(each).$1,
          size: 1.95 * unit * scale,
          color: pen.inkOn(skin),
          width: textWidth - bar,
          bold: true,
          lines: 4,
          align: align,
          halo: halo,
        ),
        for (final detail in pen.detailsOf(each, meeting))
          pen.words(
            detail,
            size: 1.6 * unit * scale,
            color: pen.mutedOn(skin),
            width: textWidth - bar,
            align: align,
            halo: halo,
          ),
      ];
      final words = painters.fold(0.0, (sum, each) => sum + each.height);
      needed = math.max(needed, words + 2 * padY + 2 * inset);
      if (canvas == null) {
        for (final painter in painters) {
          painter.dispose();
        }
        continue;
      }
      final box = Rect.fromLTWH(
        cell.left,
        cell.top + i * cell.height / here.length,
        cell.width,
        cell.height / here.length,
      ).deflate(inset);
      pen.box(canvas, box, skin, radius: pen.radiusOf(box, most: 4));
      var y = math.max(box.top + padY * 0.6, box.center.dy - words / 2);
      for (final painter in painters) {
        final height = painter.height;
        pen.put(canvas, painter, Offset(box.left + padX + bar, y));
        y += height;
      }
    }
    return needed * here.length;
  }
}
