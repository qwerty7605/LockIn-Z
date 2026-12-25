import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/class_schedule.dart';
import '../../../domain/models/schedule_font.dart';
import '../../core/readable_color.dart';

/// The parts of a phone wallpaper the lock screen's clock and buttons
/// cover, as shares of its height.
const _clockShare = 0.27;
const buttonsShare = 0.12;

/// How much of a phone wallpaper of [size] the lock screen's clock covers,
/// from the top. A short phone's clock is as large as a tall one's, so it
/// takes more of its height; a tablet's is small.
double clockHeightOn(Size size) {
  final share = size.height * _clockShare;
  final isTablet = size.height < 1.7 * size.width;
  return isTablet ? share : math.max(share, 0.6 * size.width);
}

/// The user's photo, opened to be drawn, with its colors in small: a grid
/// [across] wide, from the top left. They say how words on it can be read.
class OpenedPhoto {
  const OpenedPhoto(this.image, this.tones, this.across);

  final ui.Image image;
  final List<Color> tones;
  final int across;

  /// Looks [image]'s colors up.
  static Future<OpenedPhoto> of(ui.Image image) async {
    const across = 20;
    final down = (across * image.height / image.width).round().clamp(4, 80);
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawImageRect(
      image,
      Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
      Rect.fromLTWH(0, 0, across.toDouble(), down.toDouble()),
      Paint()..filterQuality = FilterQuality.medium,
    );
    final picture = recorder.endRecording();
    final small = await picture.toImage(across, down);
    picture.dispose();
    final bytes = (await small.toByteData())!.buffer.asUint8List();
    small.dispose();
    return OpenedPhoto(image, [
      for (var i = 0; i < across * down * 4; i += 4)
        Color.fromARGB(255, bytes[i], bytes[i + 1], bytes[i + 2]),
    ], across);
  }

  /// The color at [x] and [y], shares of its width and height.
  Color toneAt(double x, double y) {
    final down = tones.length ~/ across;
    final column = (x * across).floor().clamp(0, across - 1);
    return tones[(y * down).floor().clamp(0, down - 1) * across + column];
  }
}

/// A day on a picture, the [index]th there, with its classes, earliest
/// first.
typedef ScheduleDay = ({
  int weekday,
  int index,
  List<(ScheduleClass, ClassMeeting)> classes,
});

/// How a box is drawn: its fill, what words on it stand on, the line around
/// it and the bar down its side.
class BoxSkin {
  const BoxSkin({required this.stands, this.fill, this.border, this.bar});

  final Color? fill;
  final List<Color> stands;
  final Color? border;
  final Color? bar;

  /// Whether there's no box to see, only words.
  bool get isBare => fill == null && border == null;
}

const _longDays = [
  'Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', //
  'Sunday',
];
const _dayLetters = ['M', 'T', 'W', 'Th', 'F', 'S', 'Su'];

/// What a schedule's picture is drawn with: its colors, letters, boxes and
/// lines, as its design says, and its classes in words.
class SchedulePen {
  SchedulePen(this.schedule, this.size, {this.photo, this.onPhoto})
    : unit = math.min(size.width, size.height) / 100,
      _widths = {};

  /// [first] again, now that it has drawn the picture and it's known where
  /// words stand on the photo.
  SchedulePen.again(SchedulePen first)
    : schedule = first.schedule,
      size = first.size,
      photo = first.photo,
      unit = first.unit,
      onPhoto = first.bare,
      _widths = first._widths;

  final ClassSchedule schedule;
  final Size size;
  final OpenedPhoto? photo;

  /// Where words stand on the photo; null if that isn't known yet, and they
  /// may be anywhere on the [sheet].
  final List<Rect>? onPhoto;

  /// A hundredth of the shorter side: everything is measured in these.
  final double unit;

  ScheduleLook get look => schedule.look;
  ScheduleDesign get design => look.design;
  ScheduleColors get colors => design.colors;

  late final Color paper = Color(colors.paper);
  late final Color paper2 = Color(colors.paper2);
  late final Color ink = Color(colors.ink);
  late final Color accent = Color(colors.accent);
  late final Color card = Color(colors.card);

  /// Where the title and the classes are, clear of a lock screen's clock
  /// and buttons if the user wants room for them.
  late final Rect sheet = () {
    final margin = 4 * unit;
    final isPhone = look.size == ScheduleSize.phone;
    return Rect.fromLTRB(
      margin,
      isPhone && look.clockSpace ? clockHeightOn(size) : margin,
      size.width - margin,
      isPhone && look.buttonSpace
          ? size.height * (1 - buttonsShare)
          : size.height - margin,
    );
  }();

  /// Whether the design is a dark one, with light words on it.
  late final bool isDark = () {
    if (!hasPhoto) return _luminance(backdrop) < 0.2;
    // On a photo, as the design has it, or the other way around if that
    // spoils much less of the photo. A darker one still looks good, a paler
    // one as if there's fog.
    double spoiled(bool dark) =>
        _coverFor(dark: dark, ratio: _photoRatio) * (dark ? 1 : 1.6);
    final isLightInk = ink.computeLuminance() > 0.4;
    return spoiled(isLightInk) < spoiled(!isLightInk) + 0.15
        ? isLightInk
        : !isLightInk;
  }();

  /// How much words straight on a photo stand out from it at least. Outside
  /// of boxes they have an edge as well; those in boxes don't.
  double get _photoRatio => switch (design.fill) {
    ScheduleFill.outline || ScheduleFill.none => 4.5,
    _ => 3.5,
  };

  static double _luminance(List<Color> colors) =>
      colors.fold(0.0, (sum, color) => sum + color.computeLuminance()) /
      colors.length;

  /// How well [color] reads on the worst of [fills].
  static double _worst(Color color, List<Color> fills) =>
      fills.map((fill) => contrastOf(color, fill)).reduce(math.min);

  /// Whether the user's photo is behind everything.
  late final bool hasPhoto =
      design.backdrop == ScheduleBackdrop.photo && photo != null;

  /// The part of the photo that shows, in its own measures.
  late final Rect photoPart = () {
    final image = photo!.image;
    final whole = Size(image.width.toDouble(), image.height.toDouble());
    return Alignment(look.photo?.x ?? 0, look.photo?.y ?? 0).inscribe(
      applyBoxFit(BoxFit.cover, whole, size).source,
      Offset.zero & whole,
    );
  }();

  /// The darkest, the middle and the lightest color of the photo behind the
  /// words on it.
  late final List<Color> _behind = () {
    final tones = _byLight([
      for (final area in onPhoto ?? const <Rect>[]) ..._photoIn(area),
    ]);
    if (tones.isEmpty) return _photoIn(sheet);
    return [tones.first, tones[tones.length ~/ 2], tones.last];
  }();

  /// The darkest, the middle and the lightest color of the photo in [area],
  /// covered as the design says. Small spots don't count.
  List<Color> _photoIn(Rect area) {
    final photo = this.photo!;
    final (wide, high) = (photo.image.width, photo.image.height);
    int stepsIn(double length) => (length / (4 * unit)).ceil().clamp(2, 14);
    final (across, down) = (stepsIn(area.width), stepsIn(area.height));
    final tones = _byLight([
      for (var i = 0; i < across; i++)
        for (var j = 0; j < down; j++)
          photo.toneAt(
            (photoPart.left +
                    (area.left + area.width * (i + 0.5) / across) /
                        size.width *
                        photoPart.width) /
                wide,
            (photoPart.top +
                    (area.top + area.height * (j + 0.5) / down) /
                        size.height *
                        photoPart.height) /
                high,
          ),
    ]);
    return [
      for (final share in const [0.04, 0.5, 0.96])
        Color.lerp(
          tones[((tones.length - 1) * share).round()],
          paper,
          design.dim,
        )!,
    ];
  }

  /// [colors] from the darkest to the lightest.
  static List<Color> _byLight(List<Color> colors) => [
    for (final (_, color) in [
      for (final color in colors) (color.computeLuminance(), color),
    ]..sort((a, b) => a.$1.compareTo(b.$1)))
      color,
  ];

  /// How much of the photo black, or white if not [dark], must cover for
  /// words in the opposite to stand out from it by [ratio].
  double _coverFor({required bool dark, required double ratio}) {
    final words = dark ? Colors.white : textInk;
    for (var alpha = 0.0; alpha < 1; alpha += 0.05) {
      final cover = _coverOf(dark, alpha);
      if (_worst(words, [
            for (final each in _behind) Color.alphaBlend(cover, each),
          ]) >=
          ratio) {
        return alpha;
      }
    }
    return 1;
  }

  static Color _coverOf(bool dark, double alpha) =>
      (dark ? Colors.black : Colors.white).withValues(alpha: alpha);

  /// What covers the photo besides, if words on it couldn't be read
  /// without: only as much as it takes.
  late final Color? veil = () {
    if (!hasPhoto || design.panel != SchedulePanel.none) return null;
    // Nobody reads anything on it.
    if (onPhoto != null && onPhoto!.isEmpty) return null;
    final alpha = _coverFor(dark: isDark, ratio: _photoRatio);
    return alpha == 0 ? null : _coverOf(isDark, alpha);
  }();

  /// What the background's pattern is drawn in: the second color, or where
  /// words stand on it, so much of it that they read on both.
  late final Color pattern = () {
    const least = 0.3;
    var share = switch (design.backdrop) {
      ScheduleBackdrop.checks || ScheduleBackdrop.stripes => 0.7,
      _ => 1.0,
    };
    Color mixed() => Color.lerp(paper, paper2, share)!;
    bool reads() {
      final fills = [paper, mixed()];
      return _worst(legible(ink, fills), fills) >= 4.5;
    }

    if (design.panel == SchedulePanel.none ||
        design.panel == SchedulePanel.glass) {
      while (share > least && !reads()) {
        share = math.max(least, share - 0.1);
      }
    }
    return mixed();
  }();

  /// The colors words straight on the background stand on.
  late final List<Color> backdrop = switch (design.backdrop) {
    ScheduleBackdrop.plain => [paper],
    ScheduleBackdrop.blend => [paper, paper2],
    ScheduleBackdrop.photo when photo != null => _veiled(_behind),
    ScheduleBackdrop.photo => [paper, paper2],
    ScheduleBackdrop.glow => [paper, Color.lerp(paper, paper2, 0.8)!],
    // These keep clear of words.
    ScheduleBackdrop.hearts ||
    ScheduleBackdrop.petals ||
    ScheduleBackdrop.confetti ||
    ScheduleBackdrop.stars => [paper],
    _ => [paper, pattern],
  };

  List<Color> _veiled(List<Color> colors) => switch (veil) {
    final veil? => [for (final each in colors) Color.alphaBlend(veil, each)],
    null => colors,
  };

  /// The colors behind [area], which is outside of the panel and boxes.
  List<Color> backdropIn(Rect area) {
    if (hasPhoto) return _veiled(_photoIn(area));
    return switch (design.backdrop) {
      ScheduleBackdrop.blend || ScheduleBackdrop.photo => [
        for (final at in [area.topLeft, area.bottomRight])
          Color.lerp(paper, paper2, blendAt(at))!,
      ],
      // The nearest wave covers the bottom.
      ScheduleBackdrop.waves when area.top > size.height - 6.6 * unit => [
        pattern,
      ],
      _ => backdrop,
    };
  }

  /// Where two colors that blend start and end.
  static const blendFrom = Alignment(-0.6, -1);
  static const blendTo = Alignment(0.6, 1);

  /// How far one color has blended into the other at [at], from 0 to 1.
  double blendAt(Offset at) {
    final from = blendFrom.alongSize(size);
    final way = blendTo.alongSize(size) - from;
    final share = (at.dx - from.dx) * way.dx + (at.dy - from.dy) * way.dy;
    return (share / way.distanceSquared).clamp(0, 1);
  }

  /// The space between a panel's edge and what's on it, in units.
  static const panelInset = 3.6;

  /// The panel's own fill, if there's a panel.
  late final Color? panel = switch (design.panel) {
    SchedulePanel.none => null,
    SchedulePanel.paper || SchedulePanel.receipt => card,
    SchedulePanel.glass => () {
      final words = isDark ? Colors.white : textInk;
      bool reads(Color fill) =>
          _worst(words, [
            for (final under in backdrop) Color.alphaBlend(fill, under),
          ]) >=
          5;
      final clear = Colors.white.withValues(alpha: isDark ? 0.13 : 0.55);
      if (!hasPhoto || reads(clear)) return clear;
      // Darker or lighter glass, where it takes that to read.
      final tint = !isDark
          ? Colors.white
          : paper.computeLuminance() < 0.05
          ? paper
          : Colors.black;
      for (var alpha = 0.2; alpha < 0.95; alpha += 0.05) {
        final fill = tint.withValues(alpha: alpha);
        if (reads(fill)) return fill;
      }
      return tint;
    }(),
  };

  /// The colors words outside of boxes stand on: the panel's or the
  /// background's.
  late final List<Color> ground = switch (panel) {
    final fill? => [
      for (final under in backdrop) Color.alphaBlend(fill, under),
    ],
    null => backdrop,
  };

  /// Main words outside of boxes, and less important ones.
  late final Color groundInk = legible(ink, ground);
  late final Color groundMuted = legible(
    Color.lerp(groundInk, ground.first, _isLight ? 0.12 : 0.3)!,
    ground,
    ratio: _isLight ? 7 : 4.5,
  );

  /// The accent as thin lines on the ground, and as words there.
  late final Color groundAccent = legible(accent, ground, ratio: 2.2);
  late final Color groundAccentText = legible(accent, ground);

  /// Where words and boxes are, for the drawings around them to keep clear.
  final placed = <Rect>[];
  final boxes = <Rect>[];

  /// Where words stand straight on the background, or in a box that lets it
  /// through.
  final bare = <Rect>[];

  /// The words drawn, where, in which color, and whether some of them are
  /// missing, for tests.
  final said = <({String text, Rect area, Color color, bool isCut})>[];

  /// Set while what's drawn is turned, as with the panel.
  Matrix4? turned;

  /// Has [draw] draw in [rect] as if it lay on its side: from its bottom to
  /// its top.
  void sideways(Canvas canvas, Rect rect, void Function(Rect rect) draw) {
    final before = turned;
    final turn = Matrix4.translationValues(rect.left, rect.bottom, 0)
      ..rotateZ(-math.pi / 2);
    turned = before == null ? turn : before.multiplied(turn);
    canvas
      ..save()
      ..transform(turn.storage);
    draw(Offset.zero & Size(rect.height, rect.width));
    canvas.restore();
    turned = before;
  }

  /// Has the drawings around the classes stay off [rect].
  void keepOff(Rect rect) => boxes.add(_onPicture(rect));

  Rect _onPicture(Rect rect) => switch (turned) {
    final turned? => MatrixUtils.transformRect(turned, rect),
    null => rect,
  };

  // Colors -----------------------------------------------------------------

  /// The color of [each], a class of the schedule, on [day].
  Color colorOf(ScheduleClass each, [ScheduleDay? day]) {
    if (day != null && design.colorDays) return dayColor(day);
    final index = schedule.classes.indexOf(each);
    return switch (design.classColors) {
      ScheduleClassColors.own => Color(each.color),
      ScheduleClassColors.set when colors.classes.isNotEmpty => Color(
        colors.classes[math.max(0, index) % colors.classes.length],
      ),
      _ => accent,
    };
  }

  /// Whether [each] looks different, as every other class does in some
  /// designs.
  bool isOther(ScheduleClass each) =>
      design.alternate && schedule.classes.indexOf(each).isOdd;

  /// [day]'s own color, in designs where days have one.
  Color dayColor(ScheduleDay day) => colors.classes.isEmpty
      ? accent
      : Color(colors.classes[day.index % colors.classes.length]);

  /// The color behind [day]'s name on its card: its own if the card has none.
  Color labelColor(ScheduleDay day) =>
      design.colorDays && design.fill == ScheduleFill.none
      ? dayColor(day)
      : accent;

  /// The color of [day]'s card.
  Color _cardOf(ScheduleDay day, {required bool isOther}) {
    if (design.colorDays) return dayColor(day);
    final other = colors.card2;
    if (isOther && other != null) return Color(other);
    if (panel == null) return card;
    return other == null ? Color.lerp(card, ink, 0.08)! : Color(other);
  }

  /// A class's box in [color].
  BoxSkin classSkin(Color color, {bool other = false, List<Color>? on}) {
    final under = on ?? ground;
    final fill = switch (design.fill) {
      ScheduleFill.solid when other => ScheduleFill.outline,
      ScheduleFill.outline when other => ScheduleFill.solid,
      ScheduleFill.tint ||
      ScheduleFill.side ||
      ScheduleFill.glass when other => ScheduleFill.outline,
      ScheduleFill.none when other => ScheduleFill.tint,
      final fill => fill,
    };
    final first = under.first;
    final dark = first.computeLuminance() < 0.2;
    final base = dark ? first : Color.lerp(first, Colors.white, 0.6)!;
    switch (fill) {
      case ScheduleFill.solid:
        return BoxSkin(fill: color, stands: [color], border: edgeOn([color]));
      case ScheduleFill.tint:
        final soft = Color.lerp(base, color, dark ? 0.5 : 0.32)!;
        return BoxSkin(fill: soft, stands: [soft], border: edgeOn([soft]));
      case ScheduleFill.side:
        final soft = Color.lerp(base, color, dark ? 0.32 : 0.16)!;
        return BoxSkin(
          fill: soft,
          stands: [soft],
          border: edgeOn([soft]),
          bar: color,
        );
      case ScheduleFill.outline:
        return BoxSkin(
          stands: under,
          border: legible(color, under, ratio: 2.2),
        );
      case ScheduleFill.glass:
        return _glass(
          Color.lerp(Colors.white, color, 0.45)!,
          under,
          alpha: dark ? 0.24 : 0.5,
          edge: dark ? 0.35 : 0.8,
        );
      case ScheduleFill.none:
        return BoxSkin(stands: under);
    }
  }

  /// A day's card. Every other one looks different if the design says so
  /// and [alternates].
  BoxSkin cardSkin(ScheduleDay day, {bool alternates = true}) {
    final isOther = alternates && design.alternate && day.index.isOdd;
    final color = _cardOf(day, isOther: isOther);
    if (design.colorDays) return classSkin(color, other: isOther);
    switch (design.fill) {
      case ScheduleFill.outline when !isOther:
        return BoxSkin(stands: ground, border: groundInk);
      case ScheduleFill.none when !isOther:
        return BoxSkin(stands: ground);
      // Without a second color of their own, the others are only outlines.
      // On a sheet, that one's the cards'.
      case ScheduleFill.none:
      case != ScheduleFill.outline
          when isOther && (colors.card2 == null || panel != null):
        return BoxSkin(
          stands: ground,
          border: Color.lerp(groundInk, ground.first, 0.45),
        );
      case ScheduleFill.glass:
        return _glass(color, ground, alpha: 0.5, edge: isDark ? 0.28 : 0.8);
      case ScheduleFill.side:
        return BoxSkin(
          fill: color,
          stands: [color],
          border: edgeOn([color]),
          bar: accent,
        );
      case _:
        return BoxSkin(fill: color, stands: [color], border: edgeOn([color]));
    }
  }

  /// A box of [color] that [under] shows through: as much as [alpha] says,
  /// or less if words on it couldn't be read.
  BoxSkin _glass(
    Color color,
    List<Color> under, {
    required double alpha,
    required double edge,
  }) {
    for (var each = alpha; ; each += 0.05) {
      final glass = color.withValues(alpha: math.min(1, each));
      final stands = [for (final fill in under) Color.alphaBlend(glass, fill)];
      if (each >= 1 || _worst(inkOnFill(stands), stands) >= 4.5) {
        return BoxSkin(
          fill: glass,
          stands: stands,
          border: Colors.white.withValues(alpha: edge),
        );
      }
    }
  }

  /// The line around a filled box, if the design has one.
  Color? edgeOn(List<Color> stands) => switch (design.border) {
    ScheduleBorder.none => null,
    ScheduleBorder.thin => Color.lerp(legible(ink, stands), stands.first, 0.35),
    ScheduleBorder.thick => legible(ink, ground, ratio: 3),
  };

  /// Main words on a box, and less important ones.
  Color inkOn(BoxSkin skin) => inkOnFill(skin.stands);

  Color inkOnFill(List<Color> stands) {
    if (_worst(ink, stands) >= 4.5) return ink;
    // White looks best on strong colors, where it reads.
    if (_worst(Colors.white, stands) >= 4.5) return Colors.white;
    return legible(ink, stands, ratio: 9);
  }

  Color mutedOn(BoxSkin skin) {
    final main = inkOn(skin);
    final soft = Color.lerp(main, skin.stands.first, _isLight ? 0.08 : 0.2)!;
    return _worst(soft, skin.stands) >= 5.5 ? soft : main;
  }

  late final bool _isLight = ScheduleFont.of(design.textFont).isLight;

  // Boxes and lines ---------------------------------------------------------

  double get thinLine => 0.2 * unit;

  double get borderWidth => switch (design.border) {
    ScheduleBorder.thick => 0.6 * unit,
    _ => 0.24 * unit,
  };

  /// How far from its edges what's in a box with [skin] is at least, to
  /// keep clear of the line around it and of corners [radius] round: a
  /// [share] of that from the sides and from the top, or more from one and
  /// less from the other.
  double insideOf(BoxSkin skin, double radius, {double share = 0.3}) {
    if (skin.isBare) return 0;
    final line = skin.border == null ? 0.0 : borderWidth;
    return line + share * math.max(0, radius - line);
  }

  /// How round a box of [rect] is.
  double radiusOf(Rect rect, {double most = 5}) =>
      math.min(design.corners * most * unit, rect.shortestSide / 2);

  /// Draws a box in [rect].
  void box(
    Canvas canvas,
    Rect rect,
    BoxSkin skin, {
    double? radius,
    bool shadow = true,
  }) {
    final shape = RRect.fromRectAndRadius(
      rect,
      Radius.circular(radius ?? radiusOf(rect)),
    );
    if (skin.fill case final fill?) {
      if (shadow) this.shadow(canvas, shape, isHidden: fill.a == 1);
      canvas.drawRRect(shape, Paint()..color = fill);
    }
    if (skin.bar case final bar?) {
      canvas
        ..save()
        ..clipRRect(shape)
        ..drawRect(
          Rect.fromLTWH(rect.left, rect.top, 0.8 * unit, rect.height),
          Paint()..color = bar,
        )
        ..restore();
    }
    if (skin.border case final border?) {
      canvas.drawRRect(
        shape.deflate(borderWidth / 2),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = borderWidth
          ..color = border,
      );
    }
    if (!skin.isBare && (skin.fill?.a ?? 0) < 1) bare.add(_onPicture(rect));
    keepOff(rect);
  }

  /// How far a hard shadow sticks out below its box, and to the right.
  double get hardShadow =>
      design.shadow == ScheduleShadow.hard ? 0.7 * unit : 0;

  /// The design's shadow under [shape]. Unless that hides it, only what's
  /// outside of it is drawn: the rest would show through.
  void shadow(Canvas canvas, RRect shape, {bool isHidden = true}) {
    if (design.shadow == ScheduleShadow.none) return;
    canvas.save();
    if (!isHidden) {
      canvas.clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(shape.outerRect.inflate(6 * unit))
          ..addRRect(shape),
      );
    }
    switch (design.shadow) {
      case ScheduleShadow.none:
        break;
      case ScheduleShadow.soft:
        canvas.drawRRect(
          shape.shift(Offset(0, 0.45 * unit)),
          Paint()
            ..color = Colors.black.withValues(alpha: isDark ? 0.4 : 0.16)
            ..maskFilter = MaskFilter.blur(BlurStyle.normal, 0.9 * unit),
        );
      case ScheduleShadow.hard:
        canvas.drawRRect(
          shape.shift(Offset(hardShadow, hardShadow)),
          Paint()..color = legible(ink, ground, ratio: 2),
        );
    }
    canvas.restore();
  }

  /// A line from [from] to [to] as the design draws them.
  void line(
    Canvas canvas,
    Offset from,
    Offset to, {
    required Color color,
    double? width,
  }) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = width ?? thinLine
      ..strokeCap = StrokeCap.round;
    switch (design.lines) {
      case ScheduleLines.none:
        break;
      case ScheduleLines.thin || ScheduleLines.columns:
        canvas.drawLine(from, to, paint);
      case ScheduleLines.dotted:
        final length = (to - from).distance;
        final step = 1.1 * unit;
        final along = length == 0 ? Offset.zero : (to - from) / length;
        canvas.drawPoints(ui.PointMode.points, [
          for (var at = 0.0; at <= length; at += step) from + along * at,
        ], paint..strokeWidth = (width ?? thinLine) * 1.7);
      case ScheduleLines.drawn:
        canvas.drawPath(
          drawnLine(from, to),
          paint
            ..style = PaintingStyle.stroke
            ..strokeWidth = (width ?? thinLine) * 1.5
            ..strokeJoin = StrokeJoin.round,
        );
    }
  }

  /// A line as drawn by hand: a little off, the same each time.
  Path drawnLine(Offset from, Offset to) {
    final length = (to - from).distance;
    if (length == 0) return Path();
    final along = (to - from) / length;
    final across = Offset(-along.dy, along.dx);
    final random = math.Random((from.dx + 31 * from.dy + 7 * to.dx).round());
    final steps = math.max(2, (length / (9 * unit)).round());
    double off() => (random.nextDouble() - 0.5) * 0.55 * unit;
    var last = from + across * off();
    final path = Path()..moveTo(last.dx, last.dy);
    for (var i = 1; i <= steps; i++) {
      final next = from + along * (length * i / steps) + across * off();
      final middle = Offset.lerp(last, next, 0.5)! + across * off();
      path.quadraticBezierTo(middle.dx, middle.dy, next.dx, next.dy);
      last = next;
    }
    return path;
  }

  // Words ------------------------------------------------------------------

  /// The phone's own letters. Android has them under a name; without it,
  /// some phones use whatever font their theme has.
  static final _plainFamily = defaultTargetPlatform == TargetPlatform.android
      ? 'Roboto'
      : null;

  /// Letters in the font with [key].
  static TextStyle style(
    String key, {
    required double size,
    required Color color,
    bool bold = false,
    double spacing = 0,
    bool halo = false,
  }) {
    final font = ScheduleFont.of(key);
    return TextStyle(
      fontFamily: font.family ?? _plainFamily,
      fontSize: size * font.scale,
      height: font.height,
      color: color,
      fontWeight: !font.isBold
          ? FontWeight.w400
          : bold
          ? (font.family == null ? FontWeight.w800 : FontWeight.w700)
          : FontWeight.w500,
      fontVariations: font.varies
          ? [FontVariation('wght', bold ? 700 : 450)]
          : null,
      letterSpacing: font.isScript ? 0 : spacing,
      wordSpacing: font.wordGap * size,
      shadows: halo ? _halo(color, size) : null,
    );
  }

  /// A soft edge around words that may stand on anything, such as a photo.
  static List<Shadow> _halo(Color color, double size) {
    final behind = color.computeLuminance() > 0.4 ? Colors.black : Colors.white;
    return [
      Shadow(color: behind.withValues(alpha: 0.5), blurRadius: size * 0.12),
      Shadow(color: behind.withValues(alpha: 0.35), blurRadius: size * 0.5),
    ];
  }

  /// Whether words outside of boxes need an edge to read.
  late final bool needsHalo =
      panel == null && (hasPhoto || _worst(groundInk, ground) < 4.5);

  /// The same for words in a box with [skin].
  bool needsHaloIn(BoxSkin skin) => skin.isBare && needsHalo;

  /// How wide words are, once measured: the same ones are looked up again
  /// and again to find how big they can be, and measuring takes long.
  final Map<(String, String, double, bool, double), double> _widths;

  /// How wide [text] is on one line.
  double widthOf(
    String text,
    String font,
    double size, {
    bool bold = false,
    double spacing = 0,
  }) => _widths[(text, font, size, bold, spacing)] ??= _measure(
    text,
    font,
    size,
    bold: bold,
    spacing: spacing,
  );

  double _measure(
    String text,
    String font,
    double size, {
    required bool bold,
    required double spacing,
  }) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: style(
          font,
          size: size,
          color: ink,
          bold: bold,
          spacing: spacing,
        ),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 1,
    )..layout();
    final width = painter.width;
    painter.dispose();
    return width;
  }

  /// How wide the widest of the classes' times is in bold letters [size]
  /// big.
  double timesWidth(double size) => _timesWidth * size;

  late final double _timesWidth = schedule.meetings.fold(
    0.0,
    (most, each) => math.max(
      most,
      widthOf(timeRange(each.$2), design.textFont, 100, bold: true) / 100,
    ),
  );

  /// [parts], such as a time and a room, with dots between. Where they need
  /// two lines [width] wide, no part that fits on one is cut in two.
  String joined(
    List<String> parts, {
    required double size,
    required double width,
  }) => [
    for (final (i, part) in parts.indexed)
      (widthOf(part, design.textFont, size) < width * 0.92
              ? part.replaceAll(' ', noBreak)
              : part) +
          (i < parts.length - 1 ? '$noBreak·' : ''),
  ].join(' ');

  static const noBreak = '\u00A0';

  /// [text] in up to [lines] lines [width] wide, with no word cut in two:
  /// the letters get smaller, down to [smallest] of [size], until all of it
  /// fits. A word still too long ends in "…", and so does too long a text.
  /// Two lines are about as long as each other if they're [even].
  TextPainter words(
    String text, {
    required double size,
    required Color color,
    required double width,
    String? font,
    bool bold = false,
    int lines = 1,
    double smallest = 0.72,
    TextAlign align = TextAlign.left,
    double spacing = 0,
    bool halo = false,
    bool even = false,
  }) {
    final key = font ?? design.textFont;
    final room = math.max(1.0, width);
    double wide(String text, double size) =>
        widthOf(text, key, size, bold: bold, spacing: spacing);
    final each = text.split(' ').where((word) => word.isNotEmpty).toList();
    // The "2" of "Physical Education 2" isn't left alone on a line, if the
    // word before it has room for it in letters a little smaller.
    if (lines > 1 && each.length > 1 && each.last.length <= 2) {
      final pair = '${each[each.length - 2]}$noBreak${each.last}';
      if (wide(pair, size * 0.9) <= room) {
        each.replaceRange(each.length - 2, each.length, [pair]);
      }
    }
    final widest = lines == 1
        ? wide(text, size)
        : each.fold(0.0, (most, word) => math.max(most, wide(word, size)));
    var fontSize = widest <= room
        ? size
        : math.max(size * smallest, size * room / widest * 0.98);
    String shortened(String word) {
      if (wide(word, fontSize) <= room) return word;
      final letters = word.characters.toList();
      var keep = letters.length - 1;
      while (keep > 1 &&
          wide('${letters.take(keep).join()}…', fontSize) > room) {
        keep--;
      }
      return '${letters.take(keep).join()}…';
    }

    String broken(List<String> words) {
      final whole = words.join(' ');
      if (!even || lines != 2 || wide(whole, fontSize) <= room) return whole;
      final halves = halvesOf(words, (text) => wide(text, fontSize));
      return halves.every((half) => wide(half, fontSize) <= room)
          ? halves.join('\n')
          : whole;
    }

    TextPainter painter() => TextPainter(
      text: TextSpan(
        text: lines == 1 ? text : broken(each.map(shortened).toList()),
        style: style(
          key,
          size: fontSize,
          color: color,
          bold: bold,
          spacing: spacing,
          halo: halo,
        ),
      ),
      textAlign: align,
      textDirection: TextDirection.ltr,
      maxLines: lines,
      ellipsis: '…',
    )..layout(minWidth: room, maxWidth: room);
    var fitting = painter();
    while (lines > 1 &&
        fitting.didExceedMaxLines &&
        fontSize > size * smallest) {
      fitting.dispose();
      fontSize = math.max(size * smallest, fontSize * 0.92);
      fitting = painter();
    }
    return fitting;
  }

  /// [words] on two lines, broken where the longer one is shortest, as
  /// [wide] measures them; on one if there's only one word.
  static List<String> halvesOf(
    List<String> words,
    double Function(String text) wide,
  ) {
    var best = [words.join(' ')];
    var shortest = double.infinity;
    for (var at = 1; at < words.length; at++) {
      final halves = [words.take(at).join(' '), words.skip(at).join(' ')];
      final longer = halves.map(wide).reduce(math.max);
      if (longer < shortest) (best, shortest) = (halves, longer);
    }
    return best;
  }

  /// Whether all of [text] shows in [painter], made of it by [words].
  bool isWhole(TextPainter painter, String text) =>
      !painter.didExceedMaxLines &&
      (painter.maxLines != 1 || painter.width >= painter.maxIntrinsicWidth) &&
      !(painter.text!.toPlainText().contains('…') && !text.contains('…'));

  /// Draws [painter]'s words at [at], and lets go of it.
  void put(Canvas canvas, TextPainter painter, Offset at) {
    painter.paint(canvas, at);
    final text = painter.text!
        .toPlainText()
        .replaceAll(noBreak, ' ')
        .replaceAll('\n', ' ');
    final isCut = !isWhole(painter, '');
    if (text.trim().isNotEmpty) {
      Rect? bounds;
      for (final line in painter.computeLineMetrics()) {
        final top = line.baseline - line.ascent;
        final rect = Rect.fromLTWH(line.left, top, line.width, line.height);
        bounds = bounds?.expandToInclude(rect) ?? rect;
      }
      if (bounds != null) {
        final rect = _onPicture(bounds.shift(at));
        placed.add(rect);
        // Words have an edge where there's no box under them.
        if (painter.text!.style!.shadows != null) bare.add(rect);
        said.add((
          text: text,
          area: rect,
          color: painter.text!.style!.color!,
          isCut: isCut,
        ));
      }
    }
    painter.dispose();
  }

  /// Draws [icon] with its middle at [center].
  void icon(
    Canvas canvas,
    IconData icon,
    Offset center,
    double size,
    Color color,
  ) {
    final painter = TextPainter(
      text: TextSpan(
        text: String.fromCharCode(icon.codePoint),
        style: TextStyle(
          fontFamily: icon.fontFamily,
          package: icon.fontPackage,
          fontSize: size,
          color: color,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter
      ..paint(canvas, center - Offset(painter.width / 2, painter.height / 2))
      ..dispose();
  }

  static const clockIcon = LucideIcons.clock;
  static const placeIcon = LucideIcons.mapPin;

  // What's on the picture, in words -----------------------------------------

  /// The big words at the top, and the line under them.
  String get heading {
    final words = look.heading ?? design.heading;
    return words.isEmpty ? schedule.title.trim() : words;
  }

  String get subtitle {
    if (look.subtitle case final own?) return own;
    final words = look.heading ?? design.heading;
    return words.isEmpty ? '' : schedule.title.trim();
  }

  String get note => look.note ?? design.note;

  String get freeDay {
    final words = look.freeDay ?? design.freeDay;
    return words.isEmpty ? 'No classes' : words;
  }

  /// [weekday]'s name, 1 for Monday, as the design has it, or as long as
  /// [names] says.
  String dayName(int weekday, [ScheduleDayNames? names]) {
    final long = _longDays[weekday - 1];
    final name = switch (names ?? design.dayNames) {
      ScheduleDayNames.long => long,
      ScheduleDayNames.short => long.substring(0, 3),
      ScheduleDayNames.letter => _dayLetters[weekday - 1],
    };
    return design.dayCapitals ? inCapitals(name, dayFont) : name;
  }

  /// [text] in capitals, unless [font]'s letters join up.
  String inCapitals(String text, String font) =>
      ScheduleFont.of(font).isScript ? text : text.toUpperCase();

  /// The letters days' names are in.
  String get dayFont => design.titleDays ? design.titleFont : design.textFont;

  /// What [each] is called, and its other name if both show.
  (String, String?) namesOf(ScheduleClass each) {
    final name = each.name;
    final code = each.code;
    if (name.isEmpty && code.isEmpty) return ('Class', null);
    if (name.isEmpty || code.isEmpty) return ('$name$code', null);
    return switch (look.names) {
      ScheduleNames.name => (name, null),
      ScheduleNames.code => (code, null),
      ScheduleNames.nameAndCode => (name, code),
      ScheduleNames.codeAndName => (code, name),
    };
  }

  /// The week's days, with their classes: Monday to Friday, and the
  /// weekend's days that have any.
  late final List<ScheduleDay> week = [
    for (final (index, weekday) in schedule.days.indexed)
      (weekday: weekday, index: index, classes: meetingsOn(weekday)),
  ];

  /// The days shown one after another: those with classes, and the others
  /// too if the design has them.
  late final List<ScheduleDay> days = () {
    final shown = [
      for (final day in week)
        if (design.freeDays || day.classes.isNotEmpty) day,
    ];
    return [
      for (final (index, day) in shown.indexed)
        (weekday: day.weekday, index: index, classes: day.classes),
    ];
  }();

  /// The classes on [weekday], earliest first. No more than there can be
  /// classes: a damaged backup may say each meets many times a day, which
  /// would take seconds to fit.
  List<(ScheduleClass, ClassMeeting)> meetingsOn(int weekday) {
    final all = [
      for (final (each, meeting) in schedule.meetings)
        if (meeting.weekdays.contains(weekday)) (each, meeting),
    ]..sort((a, b) => a.$2.start.compareTo(b.$2.start));
    return all.take(ClassSchedule.maxClasses).toList();
  }

  /// What's said about [each] besides its name and time.
  List<String> detailsOf(ScheduleClass each, ClassMeeting meeting) => [
    ?namesOf(each).$2,
    if (look.showRoom && meeting.room.isNotEmpty) meeting.room,
    if (look.showTeacher && each.teacher.isNotEmpty) each.teacher,
  ];

  String hourLabel(int hour) {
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
  String timeRange(ClassMeeting meeting) {
    if (look.twentyFourHour) {
      return '${_clock(meeting.start)}–${_clock(meeting.end)}';
    }
    bool morning(int minutes) => minutes % minutesInDay < 12 * 60;
    final samePeriod = morning(meeting.start) == morning(meeting.end);
    return '${_clock(meeting.start, period: !samePeriod)}–'
        '${_clock(meeting.end)}';
  }
}
