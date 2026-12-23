import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../domain/models/class_schedule.dart';
import '../../core/readable_color.dart';
import 'schedule_options.dart';
import 'schedule_pen.dart';

/// Draws the days in [area] one after another, in the shape the design has
/// for them, in as many columns as let the words be biggest.
void paintDays(Canvas canvas, SchedulePen pen, Rect area) {
  final shape = switch (pen.design.layout) {
    ScheduleLayout.cards => _Cards(pen),
    ScheduleLayout.tabs => _Tabs(pen),
    ScheduleLayout.timeline => _Timeline(pen),
    ScheduleLayout.lined => _Lined(pen),
    ScheduleLayout.tiles => _Tiles(pen),
    _ => _ByDay(pen),
  };
  shape.paint(canvas, area);
}

/// A day's place in the picture's columns.
typedef _Plan = ({double scale, double width, List<List<ScheduleDay>> columns});

/// How a layout draws a day, and shares the days out over columns.
abstract class _DayShape {
  _DayShape(this.pen) : design = pen.design, unit = pen.unit;

  final SchedulePen pen;
  final ScheduleDesign design;
  final double unit;

  /// Draws [day] with its top left corner at [at], [width] wide, or only
  /// measures it without a [canvas]. Its words are [scale] of their usual
  /// size. It's as high as it needs to be, or [height]. Returns its height.
  double draw(
    Canvas? canvas,
    ScheduleDay day,
    Offset at,
    double width,
    double scale, {
    double? height,
  });

  /// The biggest words' scale, and the narrowest column.
  double get biggest => 1.35;
  double get narrowest => 36 * unit;

  /// The space between a column's days, and between columns.
  double gap(double scale) => 1.7 * unit * scale;
  double get between => 3 * unit;

  /// How round days' cards are: not at all where none can be seen.
  double get cardCorners =>
      design.fill == ScheduleFill.none && !design.alternate
      ? 0
      : design.corners;

  /// How much higher than it needs a day can be drawn where there's room.
  double get growth => 0;

  void paint(Canvas canvas, Rect area) {
    final (:scale, :width, :columns) = _plan(area);
    for (final (i, column) in columns.indexed) {
      final left = area.left + i * (width + between);
      final heights = [
        for (final day in column) draw(null, day, Offset.zero, width, scale),
      ];
      final used =
          heights.fold(0.0, (sum, height) => sum + height) +
          gap(scale) * (column.length - 1);
      var spare = math.max(0.0, area.height - used);
      final grow = math.min(spare / column.length, growth * scale);
      spare -= grow * column.length;
      final open = column.length < 2
          ? 0.0
          : math.min(spare / column.length, 1.6 * gap(scale));
      var y = area.top;
      for (final (j, day) in column.indexed) {
        y +=
            draw(
              canvas,
              day,
              Offset(left, y),
              width,
              scale,
              height: heights[j] + grow,
            ) +
            gap(scale) +
            open;
      }
    }
  }

  /// How many columns, and how big the words are in them. One column reads
  /// best; more, side by side, only when one makes the words too small.
  _Plan _plan(Rect area) {
    _Plan? best;
    final most = math.min(pen.days.length, 7);
    for (var count = 1; count <= most; count++) {
      final width = (area.width - between * (count - 1)) / count;
      if (count > 1 && width < narrowest) break;
      final (:scale, :columns) = _fitted(count, width, area.height);
      // Longer lines than these are hard to follow.
      final fit = scale * (width > 110 * unit ? 0.8 : 1);
      if (best == null || fit > best.scale * 1.04) {
        best = (scale: scale, width: width, columns: columns);
      }
      if (fit >= 1) break;
    }
    return best!;
  }

  ({double scale, List<List<ScheduleDay>> columns}) _fitted(
    int count,
    double width,
    double room,
  ) {
    var scale = biggest * design.textSize;
    var columns = <List<ScheduleDay>>[];
    // Smaller words wrap less, so it measures again until everything fits.
    for (var tries = 0; tries < 12; tries++) {
      final heights = [
        for (final day in pen.days) draw(null, day, Offset.zero, width, scale),
      ];
      final (:runs, :tallest) = _balanced(heights, count, gap(scale));
      columns = [for (final (start, end) in runs) pen.days.sublist(start, end)];
      if (tallest <= room) break;
      scale *= math.max(0.6, room / tallest) * 0.985;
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

  // Pieces the shapes share -------------------------------------------------

  /// The space between boxes under each other, with room for a hard shadow,
  /// which doesn't get smaller with the words.
  double betweenBoxes(double scale) => math.max(
    0.9 * unit * scale,
    design.usesShadow ? pen.hardShadow + 0.4 * unit * scale : 0,
  );

  /// A day's name.
  TextPainter heading(
    ScheduleDay day, {
    required double size,
    required Color color,
    required double width,
    TextAlign align = TextAlign.left,
    ScheduleDayNames? names,
    bool halo = false,
  }) {
    final spacing = design.dayCapitals && names != ScheduleDayNames.letter
        ? size * 0.06
        : 0.0;
    double wide(ScheduleDay day) => pen.widthOf(
      pen.dayName(day.weekday, names),
      pen.dayFont,
      size * 0.75,
      bold: true,
      spacing: spacing,
    );
    // All of them short, if one is too long.
    final isLong = (names ?? design.dayNames) == ScheduleDayNames.long;
    final shown = isLong && pen.days.any((day) => wide(day) > width)
        ? ScheduleDayNames.short
        : names;
    return pen.words(
      pen.dayName(day.weekday, shown),
      font: pen.dayFont,
      size: size,
      color: color,
      width: width,
      bold: true,
      align: align,
      spacing: spacing,
      halo: halo,
    );
  }

  /// Draws a day's name on what the design has under it, or only measures
  /// it; returns its height.
  double dayTitle(
    Canvas? canvas,
    ScheduleDay day,
    Offset at,
    double width,
    double scale, {
    double size = 2.7,
  }) {
    final style = design.dayStyle;
    final fill = design.colorDays ? pen.dayColor(day) : pen.accent;
    final padX = style == ScheduleDayStyle.plain ? 0.0 : 1.5 * unit * scale;
    final padY = style == ScheduleDayStyle.plain ? 0.2 : 0.7;
    final painter = heading(
      day,
      size: size * unit * scale,
      color: style == ScheduleDayStyle.plain
          ? pen.groundInk
          : pen.inkOnFill([fill]),
      width: width - 2 * padX,
      align: design.centered ? TextAlign.center : TextAlign.left,
      halo: style == ScheduleDayStyle.plain && pen.needsHalo,
    );
    final height = painter.height + 2 * padY * unit * scale;
    if (canvas == null) {
      painter.dispose();
      return height;
    }
    var left = at.dx + padX;
    if (style != ScheduleDayStyle.plain) {
      var box = Rect.fromLTWH(at.dx, at.dy, width, height);
      if (style == ScheduleDayStyle.pill) {
        final wide = painter.computeLineMetrics().first.width + 2 * padX;
        box = Rect.fromLTWH(
          design.centered ? at.dx + (width - wide) / 2 : at.dx,
          at.dy,
          wide,
          height,
        );
        left = at.dx + padX;
      }
      pen.box(
        canvas,
        box,
        BoxSkin(fill: fill, stands: [fill]),
        radius: math.min(
          box.height / 2,
          (0.3 + design.corners * (style == ScheduleDayStyle.pill ? 8 : 4)) *
              unit,
        ),
        shadow: false,
      );
    }
    pen.put(canvas, painter, Offset(left, at.dy + padY * unit * scale));
    return height;
  }

  /// Draws a class in words at [at], [width] wide, or only measures it;
  /// returns its height. [ink] and [muted] are its words' colors, and [dot]
  /// that of a dot before its name. Its time is on the left where it's wide
  /// enough and [beside] says so, or else under its name.
  double entry(
    Canvas? canvas,
    (ScheduleClass, ClassMeeting) item,
    Offset at,
    double width,
    double scale, {
    required Color ink,
    required Color muted,
    Color? dot,
    bool beside = false,
    bool timeLast = false,
    bool icons = false,
    bool halo = false,
    TextAlign align = TextAlign.left,
  }) {
    final (each, meeting) = item;
    final time = pen.timeRange(meeting);
    final details = pen.detailsOf(each, meeting);
    final nameSize = 2.35 * unit * scale;
    final smallSize = 1.85 * unit * scale;
    final timeWidth = pen.timesWidth(smallSize) + 1.8 * unit * scale;
    final inline = beside && width >= timeWidth + 20 * unit * scale;
    final dotRoom = dot == null ? 0.0 : 1.9 * unit * scale;
    final wordsWidth = width - dotRoom - (inline ? timeWidth : 0);
    final name = pen.words(
      pen.namesOf(each).$1,
      size: nameSize,
      color: ink,
      width: wordsWidth,
      bold: true,
      lines: 3,
      align: align,
      halo: halo,
    );
    final below = pen.joined(
      [if (!inline && !icons) time, if (!icons) ...details],
      size: smallSize,
      width: wordsWidth,
    );
    final small = below.isEmpty
        ? null
        : pen.words(
            below,
            size: smallSize,
            color: muted,
            width: wordsWidth,
            lines: 2,
            smallest: 0.85,
            align: align,
            halo: halo,
          );
    final rows = !icons
        ? const <(IconData, String)>[]
        : [
            (SchedulePen.clockIcon, time),
            if (details.isNotEmpty)
              (SchedulePen.placeIcon, details.join('  ·  ')),
          ];
    final rowHeight = smallSize * 1.4;
    final nameHeight = name.height;
    final height = nameHeight + (small?.height ?? 0) + rows.length * rowHeight;
    if (canvas == null) {
      name.dispose();
      small?.dispose();
      return height;
    }
    final left = at.dx + dotRoom + (inline && !timeLast ? timeWidth : 0);
    if (dot != null) {
      canvas.drawCircle(
        Offset(
          at.dx + (inline && !timeLast ? timeWidth : 0) + 0.65 * unit * scale,
          at.dy + nameSize * 0.6,
        ),
        0.62 * unit * scale,
        Paint()..color = dot,
      );
    }
    if (inline) {
      final painter = pen.words(
        time,
        size: smallSize,
        color: muted,
        width: timeWidth - 1.2 * unit * scale,
        bold: true,
        align: timeLast ? TextAlign.right : TextAlign.left,
        halo: halo,
      );
      pen.put(
        canvas,
        painter,
        Offset(
          timeLast ? at.dx + width - timeWidth + 1.2 * unit * scale : at.dx,
          at.dy + (nameSize - smallSize) * 0.62,
        ),
      );
    }
    pen.put(canvas, name, Offset(left, at.dy));
    if (small != null) {
      pen.put(canvas, small, Offset(left, at.dy + nameHeight));
    }
    for (final (i, (icon, text)) in rows.indexed) {
      final y = at.dy + nameHeight + i * rowHeight;
      final painter = pen.words(
        text,
        size: smallSize,
        color: muted,
        width: wordsWidth - 2.6 * unit * scale,
        smallest: 0.85,
        halo: halo,
      );
      pen
        ..icon(
          canvas,
          icon,
          Offset(left + 0.95 * unit * scale, y + painter.height / 2),
          1.75 * unit * scale,
          muted,
        )
        ..put(canvas, painter, Offset(left + 2.6 * unit * scale, y));
    }
    return height;
  }

  /// Draws a day's classes one under another, or that it's free, as
  /// [entry] does; returns their height.
  double entries(
    Canvas? canvas,
    ScheduleDay day,
    Offset at,
    double width,
    double scale, {
    required Color ink,
    required Color muted,
    required List<Color> on,
    bool dots = true,
    bool beside = false,
    bool timeLast = false,
    bool icons = false,
    double apart = 0.9,
    bool halo = false,
    TextAlign align = TextAlign.left,
  }) {
    if (day.classes.isEmpty) {
      return free(canvas, at, width, scale, muted, align: align, halo: halo);
    }
    // The day's own color is that of its card, if it has one.
    final hasDots =
        dots &&
        align == TextAlign.left &&
        (design.colorDays
            ? design.fill == ScheduleFill.none
            : design.classColors != ScheduleClassColors.one);
    var y = at.dy;
    for (final (i, item) in day.classes.indexed) {
      if (i > 0) y += apart * unit * scale;
      y += entry(
        canvas,
        item,
        Offset(at.dx, y),
        width,
        scale,
        ink: ink,
        muted: muted,
        dot: hasDots
            ? legible(pen.colorOf(item.$1, day), on, ratio: 1.6)
            : null,
        beside: beside,
        timeLast: timeLast,
        icons: icons,
        halo: halo,
        align: align,
      );
    }
    return y - at.dy;
  }

  /// Says that a day has no classes.
  double free(
    Canvas? canvas,
    Offset at,
    double width,
    double scale,
    Color color, {
    TextAlign align = TextAlign.left,
    bool halo = false,
  }) {
    final painter = pen.words(
      pen.freeDay,
      size: 2.2 * unit * scale,
      color: color,
      width: width,
      align: align,
      lines: 2,
      halo: halo,
    );
    final height = painter.height;
    if (canvas == null) {
      painter.dispose();
    } else {
      pen.put(canvas, painter, at);
    }
    return height;
  }
}

/// Each day's name, with a box for each class under it.
class _ByDay extends _DayShape {
  _ByDay(super.pen);

  @override
  double draw(
    Canvas? canvas,
    ScheduleDay day,
    Offset at,
    double width,
    double scale, {
    double? height,
  }) {
    // The time is beside the box, or in it where it's narrow.
    final stacked = width < 60 * unit;
    var y =
        at.dy + dayTitle(canvas, day, at, width, scale) + 0.8 * unit * scale;
    if (day.classes.isEmpty) {
      y += free(
        canvas,
        Offset(at.dx, y),
        width,
        scale,
        pen.groundMuted,
        align: design.centered ? TextAlign.center : TextAlign.left,
        halo: pen.needsHalo,
      );
    }
    for (final (i, item) in day.classes.indexed) {
      if (i > 0) y += betweenBoxes(scale);
      y += _row(canvas, day, item, Offset(at.dx, y), width, scale, stacked);
    }
    return y - at.dy;
  }

  double _row(
    Canvas? canvas,
    ScheduleDay day,
    (ScheduleClass, ClassMeeting) item,
    Offset at,
    double width,
    double scale,
    bool stacked,
  ) {
    final (each, meeting) = item;
    final skin = pen.classSkin(
      pen.colorOf(each, day),
      other: pen.isOther(each),
    );
    final timeWidth = stacked
        ? 0.0
        : pen.timesWidth(2 * unit * scale) + 1.8 * unit * scale;
    final isBare = design.fill == ScheduleFill.none && !pen.isOther(each);
    final line = pen.insideOf(skin, 0);
    final padX = isBare
        ? 0.0
        : line + (skin.bar == null ? 1.6 : 2.1) * unit * scale;
    final padY = isBare ? 0.2 * unit * scale : line + 0.85 * unit * scale;
    final left = at.dx + timeWidth;
    final wide =
        width - timeWidth - padX - (isBare ? 0 : line + 1.4 * unit * scale);
    final ink = isBare ? pen.groundInk : pen.inkOn(skin);
    final muted = isBare ? pen.groundMuted : pen.mutedOn(skin);
    double words(Canvas? canvas, Offset at) => stacked
        ? entry(
            canvas,
            item,
            at,
            wide,
            scale,
            ink: ink,
            muted: muted,
            align: design.centered ? TextAlign.center : TextAlign.left,
            halo: isBare && pen.needsHalo,
          )
        : _nameAndPlace(canvas, item, at, wide, scale, ink, muted, isBare);
    final height = words(null, Offset.zero) + 2 * padY;
    if (canvas == null) return height;
    final box = Rect.fromLTRB(left, at.dy, at.dx + width, at.dy + height);
    if (!isBare) {
      pen.box(canvas, box, skin, radius: pen.radiusOf(box, most: 5));
    }
    if (!stacked) {
      final painter = pen.words(
        pen.timeRange(meeting),
        size: 2 * unit * scale,
        color: pen.groundMuted,
        width: timeWidth - 1.2 * unit * scale,
        bold: true,
        halo: pen.needsHalo,
      );
      pen.put(
        canvas,
        painter,
        Offset(at.dx, at.dy + padY + 0.2 * unit * scale),
      );
    }
    words(canvas, Offset(left + padX, at.dy + padY));
    return height;
  }

  /// A class's name and details, whose time is beside its box.
  double _nameAndPlace(
    Canvas? canvas,
    (ScheduleClass, ClassMeeting) item,
    Offset at,
    double width,
    double scale,
    Color ink,
    Color muted,
    bool isBare,
  ) {
    final (each, meeting) = item;
    final details = pen.detailsOf(each, meeting).join('  ·  ');
    final align = design.centered ? TextAlign.center : TextAlign.left;
    final painters = [
      pen.words(
        pen.namesOf(each).$1,
        size: 2.4 * unit * scale,
        color: ink,
        width: width,
        bold: true,
        lines: 3,
        align: align,
        halo: isBare && pen.needsHalo,
      ),
      if (details.isNotEmpty)
        pen.words(
          details,
          size: 1.9 * unit * scale,
          color: muted,
          width: width,
          align: align,
          halo: isBare && pen.needsHalo,
        ),
    ];
    var y = at.dy;
    for (final painter in painters) {
      final height = painter.height;
      canvas == null
          ? painter.dispose()
          : pen.put(canvas, painter, Offset(at.dx, y));
      y += height;
    }
    return y - at.dy;
  }
}

/// A card for each day, its name on top or its letter in a circle.
class _Cards extends _DayShape {
  _Cards(super.pen);

  @override
  double get growth => 3.2 * unit;

  bool get _hasLetter => design.dayNames == ScheduleDayNames.letter;

  @override
  double draw(
    Canvas? canvas,
    ScheduleDay day,
    Offset at,
    double width,
    double scale, {
    double? height,
  }) {
    final skin = pen.cardSkin(day);
    final ink = pen.inkOn(skin);
    final muted = pen.mutedOn(skin);
    final least = pen.insideOf(skin, cardCorners * 6 * unit);
    final pad = math.max(1.7 * unit * scale, least);
    final padX = math.max(
      1.7 * unit * scale * (1.15 + cardCorners * 0.5),
      least,
    );
    final circle = _hasLetter ? 7.6 * unit * scale : 0.0;
    final left = padX + (_hasLetter ? circle + 1.8 * unit * scale : 0);
    final wordsWidth = width - left - padX;
    final align = design.centered && !_hasLetter
        ? TextAlign.center
        : TextAlign.left;
    TextPainter? title() => _hasLetter
        ? null
        : heading(
            day,
            size: 2.75 * unit * scale,
            color: ink,
            width: wordsWidth,
            align: align,
            halo: pen.needsHaloIn(skin),
          );
    double words(Canvas? canvas, Offset at) => entries(
      canvas,
      day,
      at,
      wordsWidth,
      scale,
      ink: ink,
      muted: muted,
      on: skin.stands,
      beside: align == TextAlign.left,
      halo: pen.needsHaloIn(skin),
      align: align,
    );
    final name = title();
    final nameHeight = name == null ? 0.0 : name.height + 0.7 * unit * scale;
    final inside = math.max(circle, nameHeight + words(null, Offset.zero));
    final needed = inside + 2 * pad;
    if (canvas == null) {
      name?.dispose();
      return needed;
    }
    final box = Rect.fromLTWH(at.dx, at.dy, width, height ?? needed);
    pen.box(canvas, box, skin, radius: pen.radiusOf(box, most: 6));
    var y = box.center.dy - inside / 2;
    if (name != null) {
      pen.put(canvas, name, Offset(at.dx + left, y));
      y += nameHeight;
    } else {
      _circle(
        canvas,
        day,
        skin,
        Offset(at.dx + padX + circle / 2, box.center.dy),
        circle,
      );
      y = box.center.dy - words(null, Offset.zero) / 2;
    }
    words(canvas, Offset(at.dx + left, y));
    return box.height;
  }

  /// The day's letter in a circle.
  void _circle(
    Canvas canvas,
    ScheduleDay day,
    BoxSkin card,
    Offset center,
    double size,
  ) {
    final own = pen.labelColor(day);
    // On a card of the same color, the words' color.
    final fill = card.stands.every((under) => contrastOf(own, under) > 1.3)
        ? own
        : pen.inkOn(card);
    canvas.drawCircle(center, size / 2, Paint()..color = fill);
    final painter = heading(
      day,
      size: size * 0.44,
      color: pen.inkOnFill([fill]),
      width: size,
      align: TextAlign.center,
    );
    pen.put(canvas, painter, center - Offset(size / 2, painter.height / 2));
  }
}

/// A card for each day, with its name on a tab that sticks out on top.
class _Tabs extends _DayShape {
  _Tabs(super.pen);

  @override
  double get growth => 2.4 * unit;

  @override
  double draw(
    Canvas? canvas,
    ScheduleDay day,
    Offset at,
    double width,
    double scale, {
    double? height,
  }) {
    // Only the tabs alternate, from side to side.
    final skin = pen.cardSkin(day, alternates: false);
    final pad = math.max(
      1.6 * unit * scale,
      pen.insideOf(skin, cardCorners * 4 * unit),
    );
    final tabFill = pen.labelColor(day);
    final name = heading(
      day,
      size: 2.3 * unit * scale,
      color: pen.inkOnFill([tabFill]),
      width: width * 0.6,
    );
    final nameWidth = name.computeLineMetrics().first.width;
    final tabHeight = name.height + 1.1 * unit * scale;
    double words(Canvas? canvas, Offset at) => entries(
      canvas,
      day,
      at,
      width - 2 * pad - 0.4 * unit,
      scale,
      ink: pen.inkOn(skin),
      muted: pen.mutedOn(skin),
      on: skin.stands,
      icons: true,
      halo: pen.needsHaloIn(skin),
      apart: 1.1,
    );
    final inside = words(null, Offset.zero);
    final needed = tabHeight + inside + 2 * pad;
    if (canvas == null) {
      name.dispose();
      return needed;
    }
    final card = Rect.fromLTWH(
      at.dx,
      at.dy + tabHeight,
      width,
      (height ?? needed) - tabHeight,
    );
    final tabWidth = nameWidth + 3.4 * unit * scale;
    final inset = pen.radiusOf(card, most: 4) + 0.4 * unit;
    final isRight = design.alternate && day.index.isOdd;
    final tab = Rect.fromLTWH(
      isRight ? card.right - inset - tabWidth : card.left + inset,
      at.dy,
      tabWidth,
      tabHeight + 0.4 * unit,
    );
    final round = Radius.circular((0.4 + design.corners * 2.6) * unit);
    canvas.drawRRect(
      RRect.fromRectAndCorners(tab, topLeft: round, topRight: round),
      Paint()..color = tabFill,
    );
    pen.keepOff(tab);
    pen
      ..box(canvas, card, skin, radius: pen.radiusOf(card, most: 4))
      ..put(
        canvas,
        name,
        Offset(tab.left + 1.7 * unit * scale, at.dy + 0.55 * unit * scale),
      );
    words(
      canvas,
      Offset(card.left + pad + 0.2 * unit, card.center.dy - inside / 2),
    );
    return height ?? needed;
  }
}

/// A line down the side, with a dot for each day and each class.
class _Timeline extends _DayShape {
  _Timeline(super.pen);

  @override
  double gap(double scale) => 1.2 * unit * scale;

  @override
  double draw(
    Canvas? canvas,
    ScheduleDay day,
    Offset at,
    double width,
    double scale, {
    double? height,
  }) {
    // The times are left of the line where there's room for them.
    final wide = width >= 62 * unit;
    final timeWidth = wide
        ? pen.timesWidth(1.95 * unit * scale) + 1.2 * unit * scale
        : 0.0;
    final x = at.dx + timeWidth + 1.4 * unit * scale;
    final left = x + 2.8 * unit * scale;
    final wordsWidth = at.dx + width - left;
    final isBare = design.fill == ScheduleFill.none;
    final name = heading(
      day,
      size: 2.9 * unit * scale,
      color: pen.groundInk,
      width: wordsWidth,
      halo: pen.needsHalo,
    );
    final nameHeight = name.height;
    final lineColor = Color.lerp(pen.ground.first, pen.groundInk, 0.3)!;

    double item(Canvas? canvas, (ScheduleClass, ClassMeeting) each, double y) {
      final skin = pen.classSkin(
        pen.colorOf(each.$1, day),
        other: pen.isOther(each.$1),
      );
      final line = pen.insideOf(skin, 0);
      final padY = isBare ? 0.0 : line + 0.8 * unit * scale;
      final padX = isBare ? 0.0 : line + 1.4 * unit * scale;
      final ink = isBare ? pen.groundInk : pen.inkOn(skin);
      final muted = isBare ? pen.groundMuted : pen.mutedOn(skin);
      final inner = wordsWidth - padX * (skin.bar == null || isBare ? 2 : 2.5);
      double words(Canvas? canvas, Offset at) => wide
          ? _withoutTime(canvas, each, at, inner, scale, ink, muted, isBare)
          : entry(
              canvas,
              each,
              at,
              inner,
              scale,
              ink: ink,
              muted: muted,
              halo: isBare && pen.needsHalo,
            );
      final height = words(null, Offset.zero) + 2 * padY;
      if (canvas == null) return height;
      final box = Rect.fromLTWH(left, y, wordsWidth, height);
      if (!isBare) {
        pen.box(canvas, box, skin, radius: pen.radiusOf(box, most: 5));
      }
      words(
        canvas,
        Offset(left + padX * (skin.bar == null || isBare ? 1 : 1.5), y + padY),
      );
      final middle = y + padY + 1.35 * unit * scale;
      if (wide) {
        final time = pen.words(
          pen.timeRange(each.$2),
          size: 1.95 * unit * scale,
          color: pen.groundMuted,
          width: timeWidth - 0.8 * unit * scale,
          bold: true,
          align: TextAlign.right,
          halo: pen.needsHalo,
        );
        pen.put(canvas, time, Offset(at.dx, middle - time.height / 2));
      }
      canvas
        ..drawCircle(
          Offset(x, middle),
          0.95 * unit * scale,
          Paint()..color = pen.ground.first,
        )
        ..drawCircle(
          Offset(x, middle),
          0.7 * unit * scale,
          Paint()
            ..color = legible(
              pen.colorOf(each.$1, day),
              pen.ground,
              ratio: 1.6,
            ),
        );
      return height;
    }

    final apart = isBare ? 1.1 * unit * scale : betweenBoxes(scale);
    double all(Canvas? canvas) {
      var y = at.dy + nameHeight + 0.6 * unit * scale;
      if (day.classes.isEmpty) {
        return y +
            free(
              canvas,
              Offset(left, y),
              wordsWidth,
              scale,
              pen.groundMuted,
              halo: pen.needsHalo,
            );
      }
      for (final (i, each) in day.classes.indexed) {
        if (i > 0) y += apart;
        y += item(canvas, each, y);
      }
      return y;
    }

    final needed = all(null) - at.dy;
    if (canvas == null) {
      name.dispose();
      return needed;
    }
    final middle = at.dy + nameHeight * 0.52;
    canvas
      ..drawLine(
        Offset(x, middle),
        Offset(x, at.dy + needed),
        Paint()
          ..color = lineColor
          ..strokeWidth = 0.32 * unit
          ..strokeCap = StrokeCap.round,
      )
      ..drawCircle(
        Offset(x, middle),
        1.35 * unit * scale,
        Paint()..color = pen.ground.first,
      )
      ..drawCircle(
        Offset(x, middle),
        1.1 * unit * scale,
        Paint()
          ..color = design.colorDays
              ? legible(pen.dayColor(day), pen.ground, ratio: 1.6)
              : pen.groundAccent,
      );
    pen.keepOff(
      Rect.fromLTRB(
        x - 1.2 * unit * scale,
        at.dy,
        x + 1.2 * unit * scale,
        at.dy + needed,
      ),
    );
    pen.put(canvas, name, Offset(left, at.dy));
    all(canvas);
    return height ?? needed;
  }

  double _withoutTime(
    Canvas? canvas,
    (ScheduleClass, ClassMeeting) item,
    Offset at,
    double width,
    double scale,
    Color ink,
    Color muted,
    bool isBare,
  ) {
    final details = pen.detailsOf(item.$1, item.$2).join('  ·  ');
    var y = at.dy;
    for (final painter in [
      pen.words(
        pen.namesOf(item.$1).$1,
        size: 2.35 * unit * scale,
        color: ink,
        width: width,
        bold: true,
        lines: 3,
        halo: isBare && pen.needsHalo,
      ),
      if (details.isNotEmpty)
        pen.words(
          details,
          size: 1.85 * unit * scale,
          color: muted,
          width: width,
          halo: isBare && pen.needsHalo,
        ),
    ]) {
      final height = painter.height;
      canvas == null
          ? painter.dispose()
          : pen.put(canvas, painter, Offset(at.dx, y));
      y += height;
    }
    return y - at.dy;
  }
}

/// Rows with a line under each, as on a receipt: names on the left, times
/// on the right.
class _Lined extends _DayShape {
  _Lined(super.pen);

  @override
  double get narrowest => 34 * unit;

  @override
  double gap(double scale) => 1.5 * unit * scale;

  @override
  double draw(
    Canvas? canvas,
    ScheduleDay day,
    Offset at,
    double width,
    double scale, {
    double? height,
  }) {
    var y = at.dy + dayTitle(canvas, day, at, width, scale, size: 2.55);
    final isDark = pen.ground.first.computeLuminance() < 0.2;
    final color = Color.lerp(
      pen.ground.first,
      pen.groundInk,
      isDark ? 0.35 : 0.28,
    )!;
    final pad = 0.65 * unit * scale;
    void line(double y, {double thick = 0.2}) {
      if (canvas == null) return;
      pen.line(
        canvas,
        Offset(at.dx, y),
        Offset(at.dx + width, y),
        color: color,
        width: thick * unit,
      );
    }

    y += 0.35 * unit * scale;
    line(y, thick: 0.34);
    if (day.classes.isEmpty) {
      y += pad;
      y +=
          free(
            canvas,
            Offset(at.dx, y),
            width,
            scale,
            pen.groundMuted,
            halo: pen.needsHalo,
          ) +
          pad;
      line(y);
      return y - at.dy;
    }
    for (final item in day.classes) {
      y += pad;
      y +=
          entry(
            canvas,
            item,
            Offset(at.dx, y),
            width,
            scale,
            ink: pen.groundInk,
            muted: pen.groundMuted,
            dot:
                design.classColors == ScheduleClassColors.one &&
                    !design.colorDays
                ? null
                : legible(pen.colorOf(item.$1, day), pen.ground, ratio: 1.6),
            beside: true,
            timeLast: true,
            halo: pen.needsHalo,
          ) +
          pad;
      line(y);
    }
    if (canvas != null) {
      pen.keepOff(Rect.fromLTRB(at.dx, at.dy, at.dx + width, y));
    }
    return y - at.dy;
  }
}

/// A big square for each day, all as high as the highest, in columns that
/// don't line up.
class _Tiles extends _DayShape {
  _Tiles(super.pen);

  @override
  double get between => 2.6 * unit;

  @override
  double draw(
    Canvas? canvas,
    ScheduleDay day,
    Offset at,
    double width,
    double scale, {
    double? height,
  }) {
    final skin = pen.cardSkin(day);
    final ink = pen.inkOn(skin);
    final pad = math.max(
      1.8 * unit * scale + cardCorners * 1.2 * unit,
      pen.insideOf(skin, cardCorners * 7 * unit),
    );
    final align = design.centered ? TextAlign.center : TextAlign.left;
    final inner = width - 2 * pad;
    final name = heading(
      day,
      size: 3 * unit * scale,
      color: ink,
      width: inner,
      align: align,
      halo: pen.needsHaloIn(skin),
    );
    final nameHeight = name.height + 0.6 * unit * scale;
    double words(Canvas? canvas, Offset at) => entries(
      canvas,
      day,
      at,
      inner,
      scale,
      ink: ink,
      muted: pen.mutedOn(skin),
      on: skin.stands,
      halo: pen.needsHaloIn(skin),
      align: align,
    );
    final inside = nameHeight + words(null, Offset.zero);
    final needed = inside + 1.7 * pad;
    if (canvas == null) {
      name.dispose();
      return needed;
    }
    final box = Rect.fromLTWH(at.dx, at.dy, width, height ?? needed);
    pen.box(canvas, box, skin, radius: pen.radiusOf(box, most: 7));
    final top = design.centered
        ? box.center.dy - inside / 2
        : box.top + pad * 0.85;
    pen.put(canvas, name, Offset(at.dx + pad, top));
    words(canvas, Offset(at.dx + pad, top + nameHeight));
    return box.height;
  }

  @override
  void paint(Canvas canvas, Rect area) {
    final days = pen.days;
    final isWide = area.width > area.height;
    // Rows and columns, and how far every other column is moved down.
    ({int count, double scale, double width, double high})? best;
    final drop = isWide || days.length < 3 ? 0.0 : 5 * unit;
    for (var count = 1; count <= math.min(7, days.length); count++) {
      if (count == 1 && days.length > 1) continue;
      final width = (area.width - between * (count - 1)) / count;
      if (count > 2 && width < 28.5 * unit) break;
      final rows = (days.length / count).ceil();
      final room = (area.height - drop - between * (rows - 1)) / rows;
      var scale = biggest * design.textSize;
      var high = 0.0;
      for (var tries = 0; tries < 12; tries++) {
        high = days.fold(
          0,
          (most, day) =>
              math.max(most, draw(null, day, Offset.zero, width, scale)),
        );
        if (high <= room) break;
        scale *= math.max(0.6, room / high) * 0.985;
      }
      high = math.min(room, math.max(high, math.min(width * 1.02, high * 1.6)));
      if (best == null || scale > best.scale * 1.05) {
        best = (count: count, scale: scale, width: width, high: high);
      }
    }
    final (:count, :scale, :width, :high) = best!;
    for (final day in days) {
      final column = day.index % count;
      final row = day.index ~/ count;
      // The last row's in the middle if it isn't full.
      final left = row == (days.length - 1) ~/ count && isWide
          ? (count - (days.length - row * count)) * (width + between) / 2
          : 0.0;
      draw(
        canvas,
        day,
        Offset(
          area.left + left + column * (width + between),
          area.top + row * (high + between) + (column.isOdd ? drop : 0),
        ),
        width,
        scale,
        height: high,
      );
    }
  }
}
