import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../domain/models/class_schedule.dart';
import '../../../domain/models/schedule_font.dart';
import '../../core/readable_color.dart';
import 'schedule_pen.dart';

/// Draws the picture's title, and the line under it, at the top of [area];
/// returns their height, 0 if there's nothing to say.
double paintHeader(Canvas canvas, SchedulePen pen, Rect area) {
  final design = pen.design;
  if (design.header == ScheduleHeader.none) return 0;
  final heading = pen.heading;
  final subtitle = pen.subtitle;
  if (heading.isEmpty && subtitle.isEmpty) return 0;
  final title = _Title(canvas, pen, area);
  if (heading.isEmpty) {
    return title.under(subtitle, area.top, _alignOf(design.header));
  }
  return switch (design.header) {
    ScheduleHeader.none => 0,
    ScheduleHeader.center => title.plain(heading, subtitle, TextAlign.center),
    ScheduleHeader.underline => title.plain(
      heading,
      subtitle,
      TextAlign.center,
      line: true,
    ),
    ScheduleHeader.left => title.plain(heading, subtitle, TextAlign.left),
    ScheduleHeader.split => title.split(heading, subtitle),
    ScheduleHeader.twoColors => title.twoColors(heading, subtitle),
    ScheduleHeader.badge => title.badge(heading, subtitle),
    ScheduleHeader.wide => title.wide(heading, subtitle),
    ScheduleHeader.band => title.band(heading, subtitle),
  };
}

TextAlign _alignOf(ScheduleHeader header) =>
    header == ScheduleHeader.left ? TextAlign.left : TextAlign.center;

/// [heading]'s last word, and what's before it.
(String, String) _parts(String heading) {
  final at = heading.lastIndexOf(' ');
  return at < 0
      ? ('', heading)
      : (heading.substring(0, at), heading.substring(at + 1));
}

class _Title {
  _Title(this.canvas, this.pen, this.area)
    : design = pen.design,
      unit = pen.unit;

  final Canvas canvas;
  final SchedulePen pen;
  final Rect area;
  final ScheduleDesign design;
  final double unit;

  /// The title's letters' size. A picture that's wide has less room above
  /// the classes.
  late final double size =
      (pen.size.width > pen.size.height * 1.1 ? 6 : 6.6) *
      unit *
      design.titleSize;

  /// Joined-up letters have no capitals to write a title in.
  late final bool _isCapitals =
      design.capitals && !ScheduleFont.of(design.titleFont).isScript;

  String _heading(String text) =>
      _isCapitals ? pen.inCapitals(text, design.titleFont) : text;

  /// The space between a title's capitals.
  double _spacing(double size) => _isCapitals ? size * 0.05 : 0;

  TextPainter _words(
    String text, {
    double? size,
    Color? color,
    double? width,
    int lines = 2,
    TextAlign align = TextAlign.center,
  }) => pen.words(
    _heading(text),
    font: design.titleFont,
    size: size ?? this.size,
    color: color ?? pen.groundInk,
    width: width ?? area.width,
    bold: true,
    lines: lines,
    smallest: 0.5,
    align: align,
    spacing: _spacing(size ?? this.size),
    halo: pen.needsHalo,
    even: true,
  );

  /// Draws the line under the title at [top]; returns its height.
  double under(String text, double top, TextAlign align, {Color? color}) {
    if (text.isEmpty) return 0;
    final painter = pen.words(
      text,
      size: 2.5 * unit * design.textSize,
      color: color ?? pen.groundMuted,
      width: area.width,
      align: align,
      lines: 2,
      spacing: 0.06 * unit,
      halo: pen.needsHalo && color == null,
      even: true,
    );
    final height = painter.height;
    pen.put(canvas, painter, Offset(area.left, top));
    return height;
  }

  double plain(
    String heading,
    String subtitle,
    TextAlign align, {
    bool line = false,
  }) {
    final painter = _words(heading, align: align);
    var y = area.top + painter.height;
    pen.put(canvas, painter, area.topLeft);
    if (line) {
      y += 0.9 * unit;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(
            center: Offset(area.center.dx, y),
            width: 13 * unit,
            height: 0.32 * unit,
          ),
          Radius.circular(unit),
        ),
        Paint()..color = pen.groundAccent,
      );
      y += 1.3 * unit;
    }
    if (subtitle.isNotEmpty) y += 0.3 * unit;
    y += under(subtitle, y, align);
    return y - area.top;
  }

  /// The last word in the other letters, in spaced capitals under the rest.
  double split(String heading, String subtitle) {
    final (first, last) = _parts(heading);
    if (first.isEmpty) return plain(heading, subtitle, TextAlign.center);
    final big = _words(first, size: size * 1.3, lines: 1);
    final small = pen.words(
      pen.inCapitals(last, design.textFont),
      font: design.textFont,
      size: size * 0.5,
      color: pen.groundAccentText,
      width: area.width,
      bold: true,
      smallest: 0.5,
      align: TextAlign.center,
      spacing: size * 0.16,
      halo: pen.needsHalo,
    );
    var y = area.top;
    final bigHeight = big.height;
    final smallHeight = small.height;
    pen.put(canvas, big, Offset(area.left, y));
    y += bigHeight - size * 0.12;
    pen.put(canvas, small, Offset(area.left, y));
    y += smallHeight + 0.4 * unit;
    y += under(subtitle, y, TextAlign.center);
    return y - area.top;
  }

  /// The last word in the accent's color, beside the rest if both fit.
  double twoColors(String heading, String subtitle) {
    final (first, last) = _parts(heading);
    if (first.isEmpty) return plain(heading, subtitle, TextAlign.center);
    double wide(String text, double size) => pen.widthOf(
      _heading(text),
      design.titleFont,
      size,
      bold: true,
      spacing: _spacing(size),
    );
    final gap = size * 0.28;
    final total = wide(first, size) + gap + wide(last, size);
    final scale = area.width / total;
    var y = area.top;
    if (scale >= 0.62) {
      final fitted = scale < 1 ? size * scale * 0.98 : size;
      final firstWidth = wide(first, fitted) + 1;
      final lastWidth = wide(last, fitted) + 1;
      final space = gap * fitted / size;
      final left = area.center.dx - (firstWidth + space + lastWidth) / 2;
      final one = _words(
        first,
        size: fitted,
        width: firstWidth,
        lines: 1,
        align: TextAlign.left,
      );
      final two = _words(
        last,
        size: fitted,
        width: lastWidth,
        lines: 1,
        color: pen.groundAccentText,
        align: TextAlign.left,
      );
      y += one.height;
      pen
        ..put(canvas, one, Offset(left, area.top))
        ..put(canvas, two, Offset(left + firstWidth + space, area.top));
    } else {
      for (final (text, color) in [
        (first, pen.groundInk),
        (last, pen.groundAccentText),
      ]) {
        final painter = _words(text, color: color);
        final height = painter.height;
        pen.put(canvas, painter, Offset(area.left, y));
        y += height * 0.92;
      }
    }
    y += under(subtitle, y, TextAlign.center);
    return y - area.top;
  }

  /// On a badge in the accent's color.
  double badge(String heading, String subtitle) {
    final accent = pen.accent;
    final fitted = size * 0.82;
    final padX = fitted * 0.75;
    final padY = fitted * 0.24;
    final painter = _words(
      heading,
      size: fitted,
      color: pen.inkOnFill([accent]),
      width: area.width - 2 * padX,
    );
    final lines = painter.computeLineMetrics();
    final wide = lines.fold(0.0, (most, line) => math.max(most, line.width));
    final rect = Rect.fromCenter(
      center: Offset(area.center.dx, area.top + padY + painter.height / 2),
      width: wide + 2 * padX,
      height: painter.height + 2 * padY,
    );
    pen
      ..box(
        canvas,
        rect,
        BoxSkin(fill: accent, stands: [accent], border: pen.edgeOn([accent])),
        radius: math.min(rect.height / 2, (0.6 + design.corners * 9) * unit),
      )
      ..put(canvas, painter, Offset(area.left + padX, area.top + padY));
    var y = rect.bottom + 0.9 * unit;
    y += under(subtitle, y, TextAlign.center);
    return y - area.top;
  }

  /// As big as fits from side to side, or less if the user wants it smaller.
  double wide(String heading, String subtitle) {
    final text = _heading(heading);
    final isWide = pen.size.width > pen.size.height * 1.1;
    final most = (isWide ? 10 : 15) * unit * math.max(1, design.titleSize);
    final share = math.min(1.0, design.titleSize);
    double wide(String text, double size) => pen.widthOf(
      text,
      design.titleFont,
      size,
      bold: true,
      spacing: _spacing(size),
    );
    double sizeFor(String text) =>
        math.min(most, 10 * unit * area.width / wide(text, 10 * unit) * 0.985);
    var rows = [text];
    if (!isWide && sizeFor(text) < 9 * unit) {
      // On two lines, which makes the letters much bigger.
      rows = SchedulePen.halvesOf(text.split(' '), (text) => wide(text, size));
    }
    // A short word on its own isn't much bigger than the rest.
    final smaller = rows.map(sizeFor).reduce(math.min);
    var y = area.top;
    for (final row in rows) {
      final big = math.min(sizeFor(row), 1.7 * smaller) * share;
      final painter = pen.words(
        row,
        font: design.titleFont,
        size: big,
        color: pen.groundInk,
        width: area.width,
        bold: true,
        align: TextAlign.center,
        spacing: _spacing(big),
        halo: pen.needsHalo,
      );
      // Big letters have big gaps above, and capitals below too.
      final trim = big * (ScheduleFont.of(design.titleFont).height - 1) * 0.5;
      final height = painter.height;
      pen.put(canvas, painter, Offset(area.left, y - trim));
      y += height - (_isCapitals ? 2 : 1) * trim;
    }
    if (subtitle.isNotEmpty) y += 0.5 * unit;
    y += under(subtitle, y, TextAlign.center);
    return y - area.top;
  }

  /// On a band across the picture, or the sheet the classes are on.
  double band(String heading, String subtitle) {
    final accent = pen.accent;
    final ink = pen.inkOnFill([accent]);
    final painter = _words(heading, color: ink);
    final subtitleHeight = subtitle.isEmpty ? 0.0 : 3.3 * unit;
    final corners = design.corners;
    // From side to side, and up to the top if nothing's above it.
    final (side, above, round) = switch (design.panel) {
      SchedulePanel.none => (
        area.left,
        area.top < 5 * unit ? area.top : unit,
        0.0,
      ),
      SchedulePanel.paper => (
        SchedulePen.panelInset * unit,
        SchedulePen.panelInset * unit,
        corners * 4 * unit,
      ),
      SchedulePanel.glass => (
        SchedulePen.panelInset * unit,
        SchedulePen.panelInset * unit,
        (1.5 + corners * 5) * unit,
      ),
      // Under the torn edge.
      SchedulePanel.receipt => (SchedulePen.panelInset * unit, 2 * unit, 0.0),
    };
    final top = area.top + 0.3 * unit;
    final rect = Rect.fromLTRB(
      area.left - side,
      area.top - above,
      area.right + side,
      top + painter.height + subtitleHeight + 1.3 * unit,
    );
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        rect,
        topLeft: Radius.circular(round),
        topRight: Radius.circular(round),
      ),
      Paint()..color = accent,
    );
    pen
      ..keepOff(rect)
      ..put(canvas, painter, Offset(area.left, top));
    if (subtitle.isNotEmpty) {
      under(
        subtitle,
        rect.bottom - subtitleHeight - 1.1 * unit,
        TextAlign.center,
        color: legible(Color.lerp(ink, accent, 0.15)!, [accent]),
      );
    }
    return rect.bottom - area.top;
  }
}
