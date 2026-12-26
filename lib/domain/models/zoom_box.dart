import 'dart:math' as math;
import 'dart:ui';

import 'notebook_page.dart';

/// How the zoom box is set up: a box under the pages that shows a small part
/// of one bigger, to write in.
class ZoomBoxSettings {
  const ZoomBoxSettings({
    this.zoom = defaultZoom,
    this.height,
    this.movesOn = true,
    this.pause = defaultPause,
    this.lineMm = defaultLineMm,
    this.isKnown = false,
  });

  /// Reads saved settings. Anything missing or out of reach falls back to
  /// the default.
  factory ZoomBoxSettings.fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const ZoomBoxSettings();
    double? within(Object? value, double least, double most) =>
        value is num && value.isFinite
        ? value.toDouble().clamp(least, most)
        : null;
    final pause = within(
      json['pause'],
      minPause.inMilliseconds.toDouble(),
      maxPause.inMilliseconds.toDouble(),
    );
    return ZoomBoxSettings(
      zoom: within(json['zoom'], minZoom, maxZoom) ?? defaultZoom,
      height: within(json['height'], minHeight, maxHeight),
      movesOn: json['movesOn'] != false,
      pause: pause == null
          ? defaultPause
          : Duration(milliseconds: pause.round()),
      lineMm: within(json['lineMm'], minLineMm, maxLineMm) ?? defaultLineMm,
      isKnown: json['isKnown'] == true,
    );
  }

  /// On most screens, about one and a half times as big as on real paper.
  static const defaultZoom = 3.6;
  static const minZoom = 1.5;
  static const maxZoom = 9.0;

  static const minHeight = 0.15;
  static const maxHeight = 0.8;

  static const defaultPause = Duration(milliseconds: 700);
  static const minPause = Duration(milliseconds: 300);
  static const maxPause = Duration(milliseconds: 2000);

  static const defaultLineMm = 9.0;
  static const minLineMm = 4.0;
  static const maxLineMm = 25.0;

  /// How many logical pixels a point takes in the box, on a page as wide as
  /// A4. So writing is as big on any screen, and a wider one shows more of
  /// the line.
  final double zoom;

  /// How much of the room for the pages the box takes, from 0 to 1; null
  /// until the user picks, for what suits the screen.
  final double? height;

  /// Whether the box moves along by itself once the user writes near its
  /// end.
  final bool movesOn;

  /// How long after writing there it does.
  final Duration pause;

  /// How far down the next line is on paper without lines, in millimeters.
  final double lineMm;

  /// Whether the user has written in the box, so it needs no words on what
  /// it does.
  final bool isKnown;

  ZoomBoxSettings copyWith({
    double? zoom,
    double? height,
    bool? movesOn,
    Duration? pause,
    double? lineMm,
    bool? isKnown,
  }) => ZoomBoxSettings(
    zoom: (zoom ?? this.zoom).clamp(minZoom, maxZoom),
    height: (height ?? this.height)?.clamp(minHeight, maxHeight),
    movesOn: movesOn ?? this.movesOn,
    pause: pause ?? this.pause,
    lineMm: (lineMm ?? this.lineMm).clamp(minLineMm, maxLineMm),
    isKnown: isKnown ?? this.isKnown,
  );

  Map<String, Object?> toJson() => {
    'zoom': zoom,
    'height': ?height,
    'movesOn': movesOn,
    'pause': pause.inMilliseconds,
    'lineMm': lineMm,
    'isKnown': isKnown,
  };

  @override
  bool operator ==(Object other) =>
      other is ZoomBoxSettings &&
      other.zoom == zoom &&
      other.height == height &&
      other.movesOn == movesOn &&
      other.pause == pause &&
      other.lineMm == lineMm &&
      other.isKnown == isKnown;

  @override
  int get hashCode =>
      Object.hash(zoom, height, movesOn, pause, lineMm, isKnown);
}

/// The part of a page that the zoom box shows, in points, and where it goes
/// from there.
class ZoomFrame {
  const ZoomFrame({
    required this.page,
    required this.size,
    this.at = Offset.zero,
    this.lineStart = 0,
  });

  /// The page's size.
  final Size page;

  /// How much of it the box shows.
  final Size size;

  /// The top-left corner of that part.
  final Offset at;

  /// How far from the page's left the lines being written start.
  final double lineStart;

  /// The part of the box at its right end where writing moves it on.
  static const zone = 0.25;

  /// That part at the end of a line, where there's still room for a word.
  static const lastZone = 0.12;

  /// How much of what it shows is still in view after a step: the last
  /// words, to go on from.
  static const kept = 0.35;

  /// How far down in the box the line to write on is.
  static const line = 0.65;

  /// How much of a page of [page] a box of [box] shows at [zoom]: never
  /// more than its whole width.
  static Size sizeIn(Size box, Size page, double zoom) =>
      box / math.max(zoom * NotebookPage.a4Width, box.width) * page.width;

  Rect get rect => at & size;

  /// The same as shares of the page's width and height.
  Rect get share => Rect.fromLTWH(
    at.dx / page.width,
    at.dy / page.height,
    size.width / page.width,
    size.height / page.height,
  );

  /// How far it can go. A page lower than the box stays at its top.
  double get _right => math.max(0, page.width - size.width);
  double get _bottom => math.max(0, page.height - size.height);

  bool get isAtLeft => at.dx <= 0.5;
  bool get isAtRight => at.dx >= _right - 0.5;
  bool get isAtTop => at.dy <= 0.5;
  bool get isAtBottom => at.dy >= _bottom - 0.5;

  /// The same part at [at], inside the page.
  ZoomFrame moveTo(Offset at, {double? lineStart}) => ZoomFrame(
    page: page,
    size: size,
    at: Offset(at.dx.clamp(0, _right), at.dy.clamp(0, _bottom)),
    lineStart: (lineStart ?? this.lineStart).clamp(0, _right),
  );

  /// Showing [size] of the page instead, with the spot at [anchor] in the
  /// box staying there: at first, where its line starts.
  ZoomFrame resize(Size size, {Offset anchor = const Offset(0, line)}) =>
      ZoomFrame(page: page, size: size, lineStart: lineStart).moveTo(
        at +
            Offset(
              (this.size.width - size.width) * anchor.dx,
              (this.size.height - size.height) * anchor.dy,
            ),
      );

  double get _step => size.width * (1 - kept);

  /// A step to the right; at the end of the line, the start of the next,
  /// [line] points down.
  ZoomFrame right(double line) =>
      isAtRight ? nextLine(line) : moveTo(at.translate(_step, 0));

  /// A step to the left; at the page's edge, the end of the line above.
  ZoomFrame left(double line) => !isAtLeft
      ? moveTo(at.translate(-_step, 0))
      : isAtTop
      ? this
      : moveTo(Offset(_right, at.dy - line));

  /// Where the line below starts, [line] points down.
  ZoomFrame nextLine(double line) => moveTo(Offset(lineStart, at.dy + line));

  /// How much of the box, at its right end, moves it on when written in.
  double get zoneNow => isAtRight ? lastZone : zone;

  /// Whether writing that reaches [x], in points across the page, moves it
  /// on.
  bool movesOnAt(double x) => x > at.dx + size.width * (1 - zoneNow);
}
