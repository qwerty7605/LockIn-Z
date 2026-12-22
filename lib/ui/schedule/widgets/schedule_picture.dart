import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../../../domain/models/class_schedule.dart';
import '../../core/readable_color.dart';

/// [schedule]'s picture, as big as fits, in the shape of its size.
class SchedulePreview extends StatelessWidget {
  const SchedulePreview({super.key, required this.schedule});

  final ClassSchedule schedule;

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
          child: FittedBox(
            child: SizedBox(
              width: size.width.toDouble(),
              height: size.height.toDouble(),
              child: CustomPaint(painter: SchedulePainter(schedule)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Draws a schedule's picture, at the size of its look in pixels.
class SchedulePainter extends CustomPainter {
  const SchedulePainter(this.schedule);

  final ClassSchedule schedule;

  @override
  void paint(Canvas canvas, Size size) =>
      _ScheduleDrawing(schedule, size).paint(canvas);

  @override
  bool shouldRepaint(SchedulePainter oldDelegate) =>
      oldDelegate.schedule != schedule;
}

/// [schedule]'s picture as a PNG, at its look's size.
Future<Uint8List> schedulePng(ClassSchedule schedule) async {
  final size = schedule.look.size;
  final recorder = ui.PictureRecorder();
  final bounds = Rect.fromLTWH(
    0,
    0,
    size.width.toDouble(),
    size.height.toDouble(),
  );
  _ScheduleDrawing(schedule, bounds.size).paint(Canvas(recorder, bounds));
  final picture = recorder.endRecording();
  final image = await picture.toImage(size.width, size.height);
  try {
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    return data!.buffer.asUint8List();
  } finally {
    image.dispose();
    picture.dispose();
  }
}

/// The colors and shapes of a [ScheduleStyle].
class _Palette {
  const _Palette({
    required this.background,
    required this.ink,
    required this.muted,
    required this.line,
    required this.fill,
    this.bar = false,
    this.radius = 1.2,
    this.paper = false,
    this.headerFill,
  });

  factory _Palette.of(ScheduleStyle style) => switch (style) {
    ScheduleStyle.clean => _Palette(
      background: Colors.white,
      ink: const Color(0xFF1F2937),
      muted: const Color(0xFF6B7280),
      line: const Color(0xFFE5E7EB),
      fill: (color) => Color.lerp(Colors.white, color, 0.16)!,
      bar: true,
    ),
    ScheduleStyle.soft => _Palette(
      background: const Color(0xFFFFF7F0),
      ink: const Color(0xFF3B3440),
      muted: const Color(0xFF6E6474),
      line: const Color(0xFFF1E4D8),
      fill: (color) => Color.lerp(Colors.white, color, 0.3)!,
      radius: 2.6,
      headerFill: const Color(0xFFF7E8DA),
    ),
    ScheduleStyle.bold => _Palette(
      background: const Color(0xFFF3F4F6),
      ink: const Color(0xFF111827),
      muted: const Color(0xFF4B5563),
      line: const Color(0xFFD1D5DB),
      fill: (color) => color,
      radius: 1.6,
      headerFill: const Color(0xFF111827),
    ),
    ScheduleStyle.notebook => _Palette(
      background: const Color(0xFFFFFDF5),
      ink: const Color(0xFF2B2B2B),
      muted: const Color(0xFF5F6B76),
      line: const Color(0xFFB9CFE3),
      fill: (color) => Color.lerp(const Color(0xFFFFFDF5), color, 0.3)!,
      radius: 0.4,
      paper: true,
    ),
    ScheduleStyle.night => _Palette(
      background: const Color(0xFF0F172A),
      ink: const Color(0xFFF1F5F9),
      muted: const Color(0xFF94A3B8),
      line: const Color(0xFF1E293B),
      fill: (color) => Color.lerp(const Color(0xFF0F172A), color, 0.5)!,
      radius: 1.6,
      headerFill: const Color(0xFF1E293B),
    ),
  };

  final Color background;
  final Color ink;
  final Color muted;
  final Color line;
  final Color Function(Color) fill;

  /// Whether classes have a bar of their color down their left side.
  final bool bar;

  /// Corners' roundness, in hundredths of the picture's shorter side.
  final double radius;

  /// Whether the background is squared paper.
  final bool paper;
  final Color? headerFill;

  Color headerInk() => headerFill == null ? ink : textOn(headerFill!);
}

/// A day's classes in the list.
typedef _ListDay = ({int day, List<(ScheduleClass, ClassMeeting)> classes});

const _dayNames = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', //
  'Sunday',
];

/// One drawing of a schedule's picture on a canvas of [size].
class _ScheduleDrawing {
  _ScheduleDrawing(this.schedule, this.size)
    : look = schedule.look,
      palette = _Palette.of(schedule.look.style),
      unit = math.min(size.width, size.height) / 100;

  final ClassSchedule schedule;
  final Size size;
  final ScheduleLook look;
  final _Palette palette;

  /// A hundredth of the shorter side: sizes are in these.
  final double unit;

  void paint(Canvas canvas) {
    canvas.drawRect(Offset.zero & size, Paint()..color = palette.background);
    if (palette.paper) _paper(canvas);

    final margin = 4 * unit;
    var top = margin;
    // The lock screen's clock covers the top of a phone wallpaper.
    if (look.size == ScheduleSize.phone && look.clockSpace) {
      top = size.height * 0.27;
    }
    final title = schedule.title.trim();
    if (title.isNotEmpty) {
      final painter = _fitted(
        title,
        size: 4.4 * unit,
        color: palette.ink,
        weight: FontWeight.w800,
        width: size.width - 2 * margin,
        lines: 2,
        align: TextAlign.center,
      );
      painter.paint(canvas, Offset(margin, top));
      top += painter.height + 2.5 * unit;
      painter.dispose();
    }
    var bottom = size.height - margin;
    if (look.showCredit) {
      final credit = _text(
        'LockIn Z',
        size: 1.9 * unit,
        color: palette.muted,
        weight: FontWeight.w600,
        width: size.width - 2 * margin,
        align: TextAlign.right,
      );
      credit.paint(canvas, Offset(margin, bottom - credit.height));
      bottom -= credit.height + 1.2 * unit;
      credit.dispose();
    }
    final area = Rect.fromLTRB(margin, top, size.width - margin, bottom);
    if (schedule.meetings.isEmpty) {
      _empty(canvas, area);
    } else if (look.layout == ScheduleLayout.grid) {
      _grid(canvas, area);
    } else {
      _list(canvas, area);
    }
  }

  void _paper(Canvas canvas) {
    final step = 3 * unit;
    final paint = Paint()
      ..color = const Color(0xFFDCE8F3)
      ..strokeWidth = math.max(1, unit * 0.12);
    for (var x = step; x < size.width; x += step) {
      canvas.drawLine(Offset(x, 0), Offset(x, size.height), paint);
    }
    for (var y = step; y < size.height; y += step) {
      canvas.drawLine(Offset(0, y), Offset(size.width, y), paint);
    }
    // The red line down a notebook page.
    canvas.drawLine(
      Offset(2.2 * unit, 0),
      Offset(2.2 * unit, size.height),
      Paint()
        ..color = const Color(0xFFE57373)
        ..strokeWidth = math.max(1, unit * 0.25),
    );
  }

  void _empty(Canvas canvas, Rect area) {
    final painter = _text(
      'Add classes to see them here',
      size: 3 * unit,
      color: palette.muted,
      width: area.width,
      align: TextAlign.center,
    );
    painter.paint(
      canvas,
      Offset(area.left, area.center.dy - painter.height / 2),
    );
    painter.dispose();
  }

  // The week, a column a day ---------------------------------------------

  void _grid(Canvas canvas, Rect area) {
    final days = schedule.days;
    final (firstHour, lastHour) = schedule.hours;
    final hours = lastHour - firstHour;
    final labelWidth = (look.twentyFourHour ? 8.5 : 9.5) * unit;
    final headerHeight = 6 * unit;
    final columnWidth = (area.width - labelWidth) / days.length;
    final hourHeight = (area.height - headerHeight) / hours;
    final gridTop = area.top + headerHeight;
    final left = area.left + labelWidth;
    final lineWidth = math.max(1.0, 0.12 * unit);

    // Days across the top, short when a whole name doesn't fit.
    if (palette.headerFill case final fill?) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTRB(left, area.top, area.right, gridTop - 0.8 * unit),
          Radius.circular(palette.radius * unit),
        ),
        Paint()..color = fill,
      );
    }
    final spacing = 0.15 * unit;
    final whole = days.every(
      (day) =>
          _widthOf(
            _dayNames[day - 1].toUpperCase(),
            2.3 * unit,
            FontWeight.w800,
            spacing,
          ) <=
          columnWidth - 1.2 * unit,
    );
    for (var i = 0; i < days.length; i++) {
      final name = _dayNames[days[i] - 1];
      final painter = _fitted(
        (whole ? name : name.substring(0, 3)).toUpperCase(),
        size: (whole ? 2.3 : 2.5) * unit,
        color: palette.headerInk(),
        weight: FontWeight.w800,
        width: columnWidth - 0.6 * unit,
        align: TextAlign.center,
        spacing: spacing,
      );
      painter.paint(
        canvas,
        Offset(
          left + i * columnWidth + 0.3 * unit,
          area.top + (headerHeight - 0.8 * unit - painter.height) / 2,
        ),
      );
      painter.dispose();
    }

    // Hours down the side, with a line across at each.
    final line = Paint()
      ..color = palette.line
      ..strokeWidth = lineWidth;
    for (var h = 0; h <= hours; h++) {
      final y = gridTop + h * hourHeight;
      canvas.drawLine(Offset(left, y), Offset(area.right, y), line);
      if (h == hours) break;
      final painter = _text(
        _hourLabel(firstHour + h),
        size: 1.9 * unit,
        color: palette.muted,
        weight: FontWeight.w600,
        width: labelWidth - 1.2 * unit,
        align: TextAlign.right,
      );
      painter.paint(canvas, Offset(area.left, y + 0.4 * unit));
      painter.dispose();
    }
    for (var i = 0; i <= days.length; i++) {
      final x = left + i * columnWidth;
      canvas.drawLine(Offset(x, gridTop), Offset(x, area.bottom), line);
    }

    // Each day's classes, side by side where they overlap.
    for (var i = 0; i < days.length; i++) {
      for (final (:item, :lane, :lanes) in _lanes(_meetingsOn(days[i]))) {
        final (each, meeting) = item;
        final width = columnWidth / lanes;
        final rect = Rect.fromLTRB(
          left + i * columnWidth + lane * width,
          gridTop + (meeting.start - firstHour * 60) / 60 * hourHeight,
          left + i * columnWidth + (lane + 1) * width,
          gridTop + (meeting.end - firstHour * 60) / 60 * hourHeight,
        ).deflate(0.35 * unit);
        _block(canvas, rect, each, meeting);
      }
    }
  }

  /// The classes on [day], earliest first.
  List<(ScheduleClass, ClassMeeting)> _meetingsOn(int day) => [
    for (final (each, meeting) in schedule.meetings)
      if (meeting.weekdays.contains(day)) (each, meeting),
  ]..sort((a, b) => a.$2.start.compareTo(b.$2.start));

  /// [meetings] each with a lane, and how many lanes its group of
  /// overlapping meetings needs.
  List<({(ScheduleClass, ClassMeeting) item, int lane, int lanes})> _lanes(
    List<(ScheduleClass, ClassMeeting)> meetings,
  ) {
    final placed =
        <({(ScheduleClass, ClassMeeting) item, int lane, int lanes})>[];
    var group = <({(ScheduleClass, ClassMeeting) item, int lane})>[];
    var groupEnd = -1;
    void closeGroup() {
      final lanes = group.fold(
        0,
        (most, each) => math.max(most, each.lane + 1),
      );
      for (final each in group) {
        placed.add((item: each.item, lane: each.lane, lanes: lanes));
      }
      group = [];
    }

    final laneEnds = <int>[];
    for (final item in meetings) {
      final meeting = item.$2;
      if (meeting.start >= groupEnd && group.isNotEmpty) {
        closeGroup();
        laneEnds.clear();
      }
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
    if (group.isNotEmpty) closeGroup();
    return placed;
  }

  void _block(
    Canvas canvas,
    Rect rect,
    ScheduleClass each,
    ClassMeeting meeting,
  ) {
    final color = Color(each.color);
    final fill = palette.fill(color);
    final radius = Radius.circular(
      math.min(palette.radius * unit, rect.shortestSide / 3),
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, radius),
      Paint()..color = fill,
    );
    var textLeft = rect.left + 0.9 * unit;
    if (palette.bar) {
      canvas.save();
      canvas.clipRRect(RRect.fromRectAndRadius(rect, radius));
      canvas.drawRect(
        Rect.fromLTWH(rect.left, rect.top, 0.7 * unit, rect.height),
        Paint()..color = color,
      );
      canvas.restore();
      textLeft += 0.5 * unit;
    }
    final ink = textOn(fill);
    final width = rect.right - 0.7 * unit - textLeft;
    if (width < 2 * unit || rect.height < 2.2 * unit) return;
    final scale = (width / (12 * unit)).clamp(0.75, 1.15);
    var y = rect.top + 0.6 * unit;
    final bottom = rect.bottom - 0.5 * unit;

    final details = [
      _timeRange(meeting),
      if (look.showRoom && meeting.room.isNotEmpty) meeting.room,
      if (look.showCode && each.code.isNotEmpty && each.name.isNotEmpty)
        each.code,
      if (look.showTeacher && each.teacher.isNotEmpty) each.teacher,
    ];
    final detailSize = 1.75 * unit * scale;
    final detailLines = math.max(
      0,
      math.min(
        details.length,
        ((bottom - y) / (detailSize * 1.25) - 1.4).floor(),
      ),
    );
    final nameSize = 2.15 * unit * scale;
    final nameRoom = bottom - y - detailLines * detailSize * 1.25;
    final name = _fitted(
      each.title.isEmpty ? 'Class' : each.title,
      size: nameSize,
      color: ink,
      weight: FontWeight.w800,
      width: width,
      lines: math.max(1, (nameRoom / (nameSize * 1.2)).floor()),
    );
    canvas.save();
    canvas.clipRect(rect);
    name.paint(canvas, Offset(textLeft, y));
    y += name.height + 0.2 * unit;
    name.dispose();
    for (final detail in details.take(detailLines)) {
      final painter = _fitted(
        detail,
        size: detailSize,
        color: ink.withValues(alpha: 0.86),
        weight: FontWeight.w500,
        width: width,
      );
      if (y + painter.height > bottom + 0.3 * unit) {
        painter.dispose();
        break;
      }
      painter.paint(canvas, Offset(textLeft, y));
      y += painter.height;
      painter.dispose();
    }
    canvas.restore();
  }

  // A list of each day's classes -------------------------------------------

  void _list(Canvas canvas, Rect area) {
    final byDay = <_ListDay>[
      for (final day in schedule.days)
        if (_meetingsOn(day) case final classes when classes.isNotEmpty)
          (day: day, classes: classes),
    ];
    if (byDay.isEmpty) {
      _empty(canvas, area);
      return;
    }
    // One column reads best; more, side by side, only when one would make
    // the words too small. A day stays in one column.
    final gap = 3 * unit;
    ({double scale, List<List<_ListDay>> columns, double width})? best;
    for (var count = 1; count <= math.min(3, byDay.length); count++) {
      final width = (area.width - gap * (count - 1)) / count;
      if (count > 1 && width < 40 * unit) break;
      final (:scale, :columns) = _listPlan(byDay, count, width, area.height);
      if (best == null || scale > best.scale) {
        best = (scale: scale, columns: columns, width: width);
      }
      if (scale >= 0.95) break;
    }
    final (:scale, :columns, :width) = best!;
    for (final (i, column) in columns.indexed) {
      final left = area.left + i * (width + gap);
      var y = area.top;
      for (final day in column) {
        y += _listDay(canvas, day, left, y, width, scale) + _dayGap(scale);
      }
    }
  }

  /// Whether a list column [width] wide has each class's time inside its
  /// box, above its name, rather than beside it.
  bool _stacked(double width) => width < 60 * unit;

  double _dayGap(double scale) => 1.6 * unit * scale;

  /// [days] in [count] columns [width] wide, and how big they can be drawn
  /// to fit in [height].
  ({double scale, List<List<_ListDay>> columns}) _listPlan(
    List<_ListDay> days,
    int count,
    double width,
    double height,
  ) {
    var scale = 1.3;
    var columns = <List<_ListDay>>[];
    // Smaller words wrap less, so it measures again until everything fits.
    for (var tries = 0; tries < 6; tries++) {
      final heights = [
        for (final day in days) _listDay(null, day, 0, 0, width, scale),
      ];
      final (:runs, :tallest) = _balanced(heights, count, _dayGap(scale));
      columns = [for (final (start, end) in runs) days.sublist(start, end)];
      if (tallest <= height) break;
      scale *= height / tallest * 0.99;
    }
    return (scale: scale, columns: columns);
  }

  /// Where to cut [heights] into [count] runs, [gap] apart in each, so that
  /// the tallest run is as short as it can be.
  ({List<(int, int)> runs, double tallest}) _balanced(
    List<double> heights,
    int count,
    double gap,
  ) {
    double heightOf((int, int) run) {
      final (start, end) = run;
      return heights.sublist(start, end).fold(0.0, (sum, h) => sum + h) +
          gap * (end - start - 1);
    }

    final whole = (0, heights.length);
    var best = (runs: [whole], tallest: heightOf(whole));
    void cut(int start, List<(int, int)> runs) {
      if (runs.length == count - 1) {
        final all = [...runs, (start, heights.length)];
        final tallest = all.map(heightOf).reduce(math.max);
        if (tallest < best.tallest) best = (runs: all, tallest: tallest);
        return;
      }
      for (var end = start + 1; end < heights.length; end++) {
        cut(end, [...runs, (start, end)]);
      }
    }

    if (count > 1) cut(0, []);
    return best;
  }

  /// Draws [day]'s name and classes at [left], [top], [width] wide, or only
  /// measures them without a [canvas]; returns their height.
  double _listDay(
    Canvas? canvas,
    _ListDay day,
    double left,
    double top,
    double width,
    double scale,
  ) {
    final stacked = _stacked(width);
    final heading = _fitted(
      _dayNames[day.day - 1].toUpperCase(),
      size: 2.6 * unit * scale,
      color: palette.headerFill == null ? palette.ink : palette.headerInk(),
      weight: FontWeight.w800,
      width: width - 2.4 * unit * scale,
      spacing: 0.2 * unit * scale,
    );
    final headingHeight = heading.height + 1.4 * unit * scale;
    if (canvas != null) {
      if (palette.headerFill case final fill?) {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(left, top, width, headingHeight),
            Radius.circular(palette.radius * unit),
          ),
          Paint()..color = fill,
        );
      }
      heading.paint(
        canvas,
        Offset(left + 1.2 * unit * scale, top + 0.7 * unit * scale),
      );
    }
    heading.dispose();
    var y = top + headingHeight + 0.8 * unit * scale;
    for (final (i, (each, meeting)) in day.classes.indexed) {
      if (i > 0) y += 0.9 * unit * scale;
      y += _listRow(
        canvas,
        left,
        y,
        width,
        scale,
        each,
        meeting,
        stacked: stacked,
      );
    }
    return y - top;
  }

  /// Draws a class in the list at [left], [top], [width] wide, or only
  /// measures it without a [canvas]; returns its height. Its time is
  /// beside its box, or in it above its name if [stacked].
  double _listRow(
    Canvas? canvas,
    double left,
    double top,
    double width,
    double scale,
    ScheduleClass each,
    ClassMeeting meeting, {
    required bool stacked,
  }) {
    final color = Color(each.color);
    final fill = palette.fill(color);
    final ink = textOn(fill);
    final timeWidth = stacked
        ? 0.0
        : (look.twentyFourHour ? 13 : 17) * unit * scale;
    final boxLeft = stacked ? left : left + timeWidth + 1.4 * unit * scale;
    final textLeft = boxLeft + 1.6 * unit * scale;
    final textWidth = left + width - textLeft - 1.5 * unit * scale;
    final pad = 0.8 * unit * scale;
    final time = _fitted(
      _timeRange(meeting),
      size: (stacked ? 1.9 : 2) * unit * scale,
      color: stacked ? ink.withValues(alpha: 0.86) : palette.muted,
      weight: FontWeight.w700,
      width: stacked ? textWidth : timeWidth,
    );
    final name = _fitted(
      each.title.isEmpty ? 'Class' : each.title,
      size: 2.4 * unit * scale,
      color: ink,
      weight: FontWeight.w800,
      width: textWidth,
      lines: 2,
    );
    final detailText = [
      if (look.showRoom && meeting.room.isNotEmpty) meeting.room,
      if (look.showCode && each.code.isNotEmpty && each.name.isNotEmpty)
        each.code,
      if (look.showTeacher && each.teacher.isNotEmpty) each.teacher,
    ].join('  ·  ');
    final details = detailText.isEmpty
        ? null
        : _fitted(
            detailText,
            size: 1.9 * unit * scale,
            color: ink.withValues(alpha: 0.86),
            weight: FontWeight.w500,
            width: textWidth,
          );
    final above = stacked ? time.height : 0.0;
    final height = above + name.height + (details?.height ?? 0) + 2 * pad;
    if (canvas != null) {
      final box = RRect.fromRectAndRadius(
        Rect.fromLTRB(boxLeft, top, left + width, top + height),
        Radius.circular(palette.radius * unit),
      );
      canvas.drawRRect(box, Paint()..color = fill);
      if (palette.bar) {
        canvas.save();
        canvas.clipRRect(box);
        canvas.drawRect(
          Rect.fromLTWH(boxLeft, top, 0.7 * unit, height),
          Paint()..color = color,
        );
        canvas.restore();
      }
      time.paint(canvas, Offset(stacked ? textLeft : left, top + pad));
      name.paint(canvas, Offset(textLeft, top + pad + above));
      details?.paint(canvas, Offset(textLeft, top + pad + above + name.height));
    }
    time.dispose();
    name.dispose();
    details?.dispose();
    return height;
  }

  // Words ----------------------------------------------------------------

  String _hourLabel(int hour) {
    if (look.twentyFourHour) {
      return '${(hour % 24).toString().padLeft(2, '0')}:00';
    }
    final h = hour % 12 == 0 ? 12 : hour % 12;
    return '$h ${hour % 24 < 12 ? 'AM' : 'PM'}';
  }

  /// "7:30" or "9", with AM or PM if [period]; "09:00" on a 24-hour clock.
  String _clock(int minutes, {bool period = true}) {
    final hour = minutes ~/ 60 % 24;
    final minute = (minutes % 60).toString().padLeft(2, '0');
    if (look.twentyFourHour) {
      return '${hour.toString().padLeft(2, '0')}:$minute';
    }
    final h = hour % 12 == 0 ? 12 : hour % 12;
    final time = minute == '00' ? '$h' : '$h:$minute';
    return period ? '$time ${hour < 12 ? 'AM' : 'PM'}' : time;
  }

  /// "7:30–9 AM", or "10:30 AM–12 PM" from morning to afternoon.
  String _timeRange(ClassMeeting meeting) {
    if (look.twentyFourHour) {
      return '${_clock(meeting.start)}–${_clock(meeting.end)}';
    }
    bool morning(int minutes) => minutes % minutesInDay < 12 * 60;
    final samePeriod = morning(meeting.start) == morning(meeting.end);
    return '${_clock(meeting.start, period: !samePeriod)}–'
        '${_clock(meeting.end)}';
  }

  TextStyle _style(
    double size,
    Color color,
    FontWeight weight,
    double spacing,
  ) => TextStyle(
    fontSize: size,
    color: color,
    fontWeight: weight,
    height: 1.18,
    letterSpacing: spacing,
  );

  /// How wide [text] is on one line.
  double _widthOf(String text, double size, FontWeight weight, double spacing) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: _style(size, palette.ink, weight, spacing),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  /// [text] in up to [lines] lines [width] wide, with no word cut in two:
  /// the words get smaller, down to [smallest] of [size], until the longest
  /// one fits (or all of them, on one line), and a word still too long ends
  /// in "…".
  TextPainter _fitted(
    String text, {
    required double size,
    required Color color,
    required double width,
    FontWeight weight = FontWeight.w400,
    int lines = 1,
    double smallest = 0.72,
    TextAlign align = TextAlign.left,
    double spacing = 0,
  }) {
    final words = text.split(' ').where((word) => word.isNotEmpty).toList();
    final widest = lines == 1
        ? _widthOf(text, size, weight, spacing)
        : words.fold(
            0.0,
            (most, word) =>
                math.max(most, _widthOf(word, size, weight, spacing)),
          );
    final fontSize = widest <= width
        ? size
        : math.max(size * smallest, size * width / widest * 0.98);
    return _text(
      lines == 1
          ? text
          : [
              for (final word in words)
                _shortened(word, fontSize, width, weight, spacing),
            ].join(' '),
      size: fontSize,
      color: color,
      width: width,
      weight: weight,
      maxLines: lines,
      align: align,
      spacing: spacing,
    );
  }

  /// [word], or as much of it as fits in [width] and "…".
  String _shortened(
    String word,
    double size,
    double width,
    FontWeight weight,
    double spacing,
  ) {
    if (_widthOf(word, size, weight, spacing) <= width) return word;
    final letters = word.characters.toList();
    var keep = letters.length - 1;
    while (keep > 1 &&
        _widthOf('${letters.take(keep).join()}…', size, weight, spacing) >
            width) {
      keep--;
    }
    return '${letters.take(keep).join()}…';
  }

  TextPainter _text(
    String text, {
    required double size,
    required Color color,
    required double width,
    FontWeight weight = FontWeight.w400,
    int maxLines = 1,
    TextAlign align = TextAlign.left,
    double spacing = 0,
  }) => TextPainter(
    text: TextSpan(text: text, style: _style(size, color, weight, spacing)),
    textAlign: align,
    textDirection: TextDirection.ltr,
    maxLines: maxLines,
    ellipsis: '…',
  )..layout(minWidth: width, maxWidth: width);
}
