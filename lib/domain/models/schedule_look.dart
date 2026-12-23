import 'package:flutter/foundation.dart';

import 'clean_text.dart';
import 'outside_values.dart';
import 'schedule_designs.dart';
import 'schedule_font.dart';

/// How a schedule's picture is laid out: a week of columns, or its days one
/// after another in different shapes.
enum ScheduleLayout {
  grid('Week'),
  table('Table'),
  list('By day'),
  cards('Day cards'),
  tabs('Day tabs'),
  timeline('Timeline'),
  lined('Lined list'),
  tiles('Squares');

  const ScheduleLayout(this.label);

  final String label;
}

/// A schedule picture's size, in pixels.
enum ScheduleSize {
  phone('Phone wallpaper', 1080, 2400),
  tablet('Tablet wallpaper', 2560, 1600),
  square('Square', 1440, 1440),
  paper('Paper (A4)', 3508, 2480);

  const ScheduleSize(this.label, this.width, this.height);

  final String label;
  final int width;
  final int height;
}

/// What's behind everything on the picture.
enum ScheduleBackdrop {
  plain('Plain'),
  blend('Blend'),
  glow('Glow'),
  squares('Squares'),
  notebook('Notebook page'),
  lines('Lined page'),
  dots('Dots'),
  stripes('Stripes'),
  checks('Checks'),
  waves('Waves'),
  rays('Rays'),
  confetti('Confetti'),
  hearts('Hearts'),
  petals('Petals'),
  stars('Stars'),
  clouds('Clouds'),
  leaves('Leaves'),
  photo('Your photo');

  const ScheduleBackdrop(this.label);

  final String label;
}

/// A sheet between the background and the classes.
enum SchedulePanel {
  none('None'),
  paper('Paper'),
  receipt('Receipt'),
  glass('Glass');

  const SchedulePanel(this.label);

  final String label;
}

/// How the title is set.
enum ScheduleHeader {
  center('Middle'),
  underline('With a line'),
  left('Left'),
  split('Two kinds of letters'),
  twoColors('Two colors'),
  badge('With a badge'),
  wide('As wide as it goes'),
  band('On a band'),
  none('No title');

  const ScheduleHeader(this.label);

  final String label;
}

/// How boxes are filled.
enum ScheduleFill {
  solid('Full'),
  tint('Soft'),
  side('Side line'),
  outline('Outline'),
  glass('See-through'),
  none('No box');

  const ScheduleFill(this.label);

  final String label;
}

enum ScheduleBorder {
  none('None'),
  thin('Thin'),
  thick('Thick');

  const ScheduleBorder(this.label);

  final String label;
}

enum ScheduleShadow {
  none('None'),
  soft('Soft'),
  hard('Hard');

  const ScheduleShadow(this.label);

  final String label;
}

/// The lines between hours, days and rows.
enum ScheduleLines {
  none('None'),
  thin('Thin'),
  dotted('Dotted'),
  drawn('Hand-drawn'),
  columns('Shaded columns');

  const ScheduleLines(this.label);

  final String label;
}

enum ScheduleDayNames {
  long('Monday'),
  short('Mon'),
  letter('M');

  const ScheduleDayNames(this.label);

  final String label;
}

/// What a day's name stands on.
enum ScheduleDayStyle {
  plain('Plain'),
  band('Band'),
  pill('Pill');

  const ScheduleDayStyle(this.label);

  final String label;
}

/// Where classes' colors come from.
enum ScheduleClassColors {
  own('Their own'),
  set("The design's"),
  one('One for all');

  const ScheduleClassColors(this.label);

  final String label;
}

/// What a class is called on the picture.
enum ScheduleNames {
  name('Name'),
  code('Code'),
  nameAndCode('Name, then code'),
  codeAndName('Code, then name');

  const ScheduleNames(this.label);

  final String label;
}

/// Small drawings around the classes.
enum ScheduleDoodles {
  none('None'),
  school('School'),
  flowers('Flowers'),
  sky('Sky'),
  hearts('Hearts'),
  cats('Cats'),
  cafe('Café'),
  leaves('Plants'),
  fruit('Fruit'),
  sparkles('Sparkles');

  const ScheduleDoodles(this.label);

  final String label;
}

/// The colors of a design, as 32-bit ARGB.
@immutable
class ScheduleColors {
  const ScheduleColors({
    required this.paper,
    required this.paper2,
    required this.ink,
    required this.accent,
    required this.card,
    this.card2,
    this.classes = const [],
  });

  /// The background, and what it blends into or its pattern is drawn in.
  final int paper;
  final int paper2;

  /// The words'. Where they'd be hard to read, a lighter or darker shade
  /// takes its place.
  final int ink;

  /// The title's second color, bands, tabs and lines.
  final int accent;

  /// Days' cards, and every other one if there's a [card2].
  final int card;
  final int? card2;

  /// Given to classes in turn, or to days.
  final List<int> classes;

  static const maxClasses = 12;

  ScheduleColors copyWith({
    int? paper,
    int? paper2,
    int? ink,
    int? accent,
    int? card,
    int? card2,
    List<int>? classes,
  }) => ScheduleColors(
    paper: paper ?? this.paper,
    paper2: paper2 ?? this.paper2,
    ink: ink ?? this.ink,
    accent: accent ?? this.accent,
    card: card ?? this.card,
    card2: card2 ?? this.card2,
    classes: classes ?? this.classes,
  );

  Map<String, Object?> toJson() => {
    'paper': paper,
    'paper2': paper2,
    'ink': ink,
    'accent': accent,
    'card': card,
    'card2': ?card2,
    'classes': classes,
  };

  /// The colors in [json], with those of [base] for any that are missing or
  /// damaged.
  static ScheduleColors fromJson(Object? json, ScheduleColors base) {
    if (json is! Map<String, Object?>) return base;
    int color(String key, int fallback) => _color(json[key]) ?? fallback;
    return ScheduleColors(
      paper: color('paper', base.paper),
      paper2: color('paper2', base.paper2),
      ink: color('ink', base.ink),
      accent: color('accent', base.accent),
      card: color('card', base.card),
      card2: _color(json['card2']),
      classes: switch (json['classes']) {
        final List<Object?> classes => [
          for (final each in classes.take(maxClasses)) ?_color(each),
        ],
        _ => base.classes,
      },
    );
  }

  /// [json] as a color you can't see through; null if it isn't one.
  static int? _color(Object? json) =>
      json is int ? 0xFF000000 | (json & 0xFFFFFF) : null;

  @override
  bool operator ==(Object other) =>
      other is ScheduleColors &&
      other.paper == paper &&
      other.paper2 == paper2 &&
      other.ink == ink &&
      other.accent == accent &&
      other.card == card &&
      other.card2 == card2 &&
      listEquals(other.classes, classes);

  @override
  int get hashCode => Object.hash(
    paper,
    paper2,
    ink,
    accent,
    card,
    card2,
    Object.hashAll(classes),
  );
}

/// How a schedule's picture is drawn: what one of the app's designs sets,
/// each part of which the user can change.
@immutable
class ScheduleDesign {
  const ScheduleDesign({
    required this.id,
    required this.colors,
    this.layout = ScheduleLayout.grid,
    this.classColors = ScheduleClassColors.set,
    this.colorDays = false,
    this.backdrop = ScheduleBackdrop.plain,
    this.dim = 0,
    this.blur = 0,
    this.panel = SchedulePanel.none,
    this.tilt = 0,
    this.header = ScheduleHeader.center,
    this.heading = 'Class Schedule',
    this.note = '',
    this.freeDay = 'No classes',
    this.titleFont = ScheduleFont.plain,
    this.titleSize = 1,
    this.textFont = ScheduleFont.plain,
    this.textSize = 1,
    this.capitals = false,
    this.titleDays = true,
    this.dayCapitals = true,
    this.dayNames = ScheduleDayNames.long,
    this.dayStyle = ScheduleDayStyle.plain,
    this.fill = ScheduleFill.tint,
    this.alternate = false,
    this.corners = 0.4,
    this.border = ScheduleBorder.none,
    this.shadow = ScheduleShadow.none,
    this.lines = ScheduleLines.thin,
    this.centered = false,
    this.freePeriods = false,
    this.freeDays = false,
    this.doodles = ScheduleDoodles.none,
    this.doodleAmount = 0.5,
    this.doodleLines = false,
  });

  /// The one of the app's designs it started as, by ID.
  final String id;
  final ScheduleColors colors;
  final ScheduleLayout layout;
  final ScheduleClassColors classColors;

  /// Whether each day has a color of its own.
  final bool colorDays;
  final ScheduleBackdrop backdrop;

  /// How much a photo is darkened and blurred, from 0 to 1.
  final double dim;
  final double blur;
  final SchedulePanel panel;

  /// How far the panel is turned, in degrees.
  final double tilt;
  final ScheduleHeader header;

  /// The big words at the top. Without them the schedule's name takes their
  /// place; with them it's the line under them.
  final String heading;

  /// A few kind words at the bottom.
  final String note;

  /// What a day without classes says.
  final String freeDay;

  /// The title's letters and the rest's: a [ScheduleFont]'s key, or one of
  /// the user's own fonts.
  final String titleFont;
  final double titleSize;
  final String textFont;
  final double textSize;

  /// Whether the title is in capitals.
  final bool capitals;

  /// Whether days' names are in the title's letters, and in capitals.
  final bool titleDays;
  final bool dayCapitals;
  final ScheduleDayNames dayNames;
  final ScheduleDayStyle dayStyle;
  final ScheduleFill fill;

  /// Whether every other day's card, or class, looks different.
  final bool alternate;

  /// How round boxes are, from 0 to 1.
  final double corners;
  final ScheduleBorder border;
  final ScheduleShadow shadow;
  final ScheduleLines lines;

  /// Whether words are in the middle of their box.
  final bool centered;

  /// Whether the time between classes shows as free, in the week.
  final bool freePeriods;

  /// Whether weekdays without classes show too.
  final bool freeDays;
  final ScheduleDoodles doodles;

  /// How many drawings there are, from 0 to 1.
  final double doodleAmount;

  /// Whether they're only lines, as drawn with a pen, not colored in.
  final bool doodleLines;

  static const maxWordsLength = 60;
  static const maxTilt = 6.0;
  static const minTextSize = 0.7;
  static const maxTextSize = 1.4;

  ScheduleDesign copyWith({
    String? id,
    ScheduleColors? colors,
    ScheduleLayout? layout,
    ScheduleClassColors? classColors,
    bool? colorDays,
    ScheduleBackdrop? backdrop,
    double? dim,
    double? blur,
    SchedulePanel? panel,
    double? tilt,
    ScheduleHeader? header,
    String? heading,
    String? note,
    String? freeDay,
    String? titleFont,
    double? titleSize,
    String? textFont,
    double? textSize,
    bool? capitals,
    bool? titleDays,
    bool? dayCapitals,
    ScheduleDayNames? dayNames,
    ScheduleDayStyle? dayStyle,
    ScheduleFill? fill,
    bool? alternate,
    double? corners,
    ScheduleBorder? border,
    ScheduleShadow? shadow,
    ScheduleLines? lines,
    bool? centered,
    bool? freePeriods,
    bool? freeDays,
    ScheduleDoodles? doodles,
    double? doodleAmount,
    bool? doodleLines,
  }) => ScheduleDesign(
    id: id ?? this.id,
    colors: colors ?? this.colors,
    layout: layout ?? this.layout,
    classColors: classColors ?? this.classColors,
    colorDays: colorDays ?? this.colorDays,
    backdrop: backdrop ?? this.backdrop,
    dim: dim ?? this.dim,
    blur: blur ?? this.blur,
    panel: panel ?? this.panel,
    tilt: tilt ?? this.tilt,
    header: header ?? this.header,
    heading: heading ?? this.heading,
    note: note ?? this.note,
    freeDay: freeDay ?? this.freeDay,
    titleFont: titleFont ?? this.titleFont,
    titleSize: titleSize ?? this.titleSize,
    textFont: textFont ?? this.textFont,
    textSize: textSize ?? this.textSize,
    capitals: capitals ?? this.capitals,
    titleDays: titleDays ?? this.titleDays,
    dayCapitals: dayCapitals ?? this.dayCapitals,
    dayNames: dayNames ?? this.dayNames,
    dayStyle: dayStyle ?? this.dayStyle,
    fill: fill ?? this.fill,
    alternate: alternate ?? this.alternate,
    corners: corners ?? this.corners,
    border: border ?? this.border,
    shadow: shadow ?? this.shadow,
    lines: lines ?? this.lines,
    centered: centered ?? this.centered,
    freePeriods: freePeriods ?? this.freePeriods,
    freeDays: freeDays ?? this.freeDays,
    doodles: doodles ?? this.doodles,
    doodleAmount: doodleAmount ?? this.doodleAmount,
    doodleLines: doodleLines ?? this.doodleLines,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'colors': colors.toJson(),
    'layout': layout.name,
    'classColors': classColors.name,
    'colorDays': colorDays,
    'backdrop': backdrop.name,
    'dim': dim,
    'blur': blur,
    'panel': panel.name,
    'tilt': tilt,
    'header': header.name,
    'heading': heading,
    'note': note,
    'freeDay': freeDay,
    'titleFont': titleFont,
    'titleSize': titleSize,
    'textFont': textFont,
    'textSize': textSize,
    'capitals': capitals,
    'titleDays': titleDays,
    'dayCapitals': dayCapitals,
    'dayNames': dayNames.name,
    'dayStyle': dayStyle.name,
    'fill': fill.name,
    'alternate': alternate,
    'corners': corners,
    'border': border.name,
    'shadow': shadow.name,
    'lines': lines.name,
    'centered': centered,
    'freePeriods': freePeriods,
    'freeDays': freeDays,
    'doodles': doodles.name,
    'doodleAmount': doodleAmount,
    'doodleLines': doodleLines,
  };

  /// The design in [json]; null if there's none. What's missing or damaged
  /// is as in the design it started as.
  static ScheduleDesign? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final base = scheduleDesignOf(json['id']) ?? classicDesign;
    T named<T extends Enum>(List<T> values, String key, T fallback) =>
        values.where((value) => value.name == json[key]).firstOrNull ??
        fallback;
    bool flag(String key, bool fallback) =>
        json[key] is bool ? json[key]! as bool : fallback;
    double number(String key, double least, double most, double fallback) =>
        switch (json[key]) {
          final num value when value.isFinite => value.toDouble().clamp(
            least,
            most,
          ),
          _ => fallback,
        };
    String words(String key, String fallback) =>
        json[key] is String ? cleanText(json[key], maxWordsLength) : fallback;
    String font(String key, String fallback) =>
        ScheduleFont.isKey(json[key]) ? json[key]! as String : fallback;
    return ScheduleDesign(
      id: base.id,
      colors: ScheduleColors.fromJson(json['colors'], base.colors),
      layout: named(ScheduleLayout.values, 'layout', base.layout),
      classColors: named(
        ScheduleClassColors.values,
        'classColors',
        base.classColors,
      ),
      colorDays: flag('colorDays', base.colorDays),
      backdrop: named(ScheduleBackdrop.values, 'backdrop', base.backdrop),
      dim: number('dim', 0, 1, base.dim),
      blur: number('blur', 0, 1, base.blur),
      panel: named(SchedulePanel.values, 'panel', base.panel),
      tilt: number('tilt', -maxTilt, maxTilt, base.tilt),
      header: named(ScheduleHeader.values, 'header', base.header),
      heading: words('heading', base.heading),
      note: words('note', base.note),
      freeDay: words('freeDay', base.freeDay),
      titleFont: font('titleFont', base.titleFont),
      titleSize: number('titleSize', minTextSize, maxTextSize, base.titleSize),
      textFont: font('textFont', base.textFont),
      textSize: number('textSize', minTextSize, maxTextSize, base.textSize),
      capitals: flag('capitals', base.capitals),
      titleDays: flag('titleDays', base.titleDays),
      dayCapitals: flag('dayCapitals', base.dayCapitals),
      dayNames: named(ScheduleDayNames.values, 'dayNames', base.dayNames),
      dayStyle: named(ScheduleDayStyle.values, 'dayStyle', base.dayStyle),
      fill: named(ScheduleFill.values, 'fill', base.fill),
      alternate: flag('alternate', base.alternate),
      corners: number('corners', 0, 1, base.corners),
      border: named(ScheduleBorder.values, 'border', base.border),
      shadow: named(ScheduleShadow.values, 'shadow', base.shadow),
      lines: named(ScheduleLines.values, 'lines', base.lines),
      centered: flag('centered', base.centered),
      freePeriods: flag('freePeriods', base.freePeriods),
      freeDays: flag('freeDays', base.freeDays),
      doodles: named(ScheduleDoodles.values, 'doodles', base.doodles),
      doodleAmount: number('doodleAmount', 0, 1, base.doodleAmount),
      doodleLines: flag('doodleLines', base.doodleLines),
    );
  }

  List<Object?> get _all => [...toJson().values.skip(2), id, colors];

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ScheduleDesign && listEquals(other._all, _all);

  @override
  int get hashCode => Object.hashAll(_all);

  @override
  String toString() => 'ScheduleDesign($id)';
}

/// The user's photo behind a schedule.
@immutable
class SchedulePhoto {
  const SchedulePhoto(this.id, {this.x = 0, this.y = 0});

  /// Its file's.
  final String id;

  /// The part of it that shows, from -1 (the left or top) to 1 (the right
  /// or bottom), as it seldom has the picture's shape.
  final double x;
  final double y;

  SchedulePhoto movedTo(double x, double y) =>
      SchedulePhoto(id, x: x.clamp(-1, 1), y: y.clamp(-1, 1));

  Map<String, Object?> toJson() => {'id': id, 'x': x, 'y': y};

  static SchedulePhoto? fromJson(Object? json) {
    if (json case {'id': final String id} when isId(id)) {
      double place(Object? value) =>
          value is num && value.isFinite ? value.toDouble().clamp(-1, 1) : 0;
      return SchedulePhoto(id, x: place(json['x']), y: place(json['y']));
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is SchedulePhoto && other.id == id && other.x == x && other.y == y;

  @override
  int get hashCode => Object.hash(id, x, y);
}

/// What a schedule's picture shows, and how. The design can be changed for
/// another; the rest stays as the user has it.
@immutable
class ScheduleLook {
  const ScheduleLook({
    this.design = classicDesign,
    this.size = ScheduleSize.phone,
    this.names = ScheduleNames.name,
    this.showRoom = true,
    this.showTeacher = false,
    this.twentyFourHour = false,
    this.clockSpace = true,
    this.buttonSpace = false,
    this.showCredit = true,
    this.heading,
    this.subtitle,
    this.note,
    this.freeDay,
    this.photo,
  });

  final ScheduleDesign design;
  final ScheduleSize size;
  final ScheduleNames names;
  final bool showRoom;
  final bool showTeacher;
  final bool twentyFourHour;

  /// Whether a phone wallpaper leaves room at the top for the lock screen's
  /// clock, and at the bottom for its buttons.
  final bool clockSpace;
  final bool buttonSpace;

  /// Whether a small "LockIn Z" shows in a corner.
  final bool showCredit;

  /// The user's own words, which stay when the design changes; null for the
  /// design's, or for the schedule's name as the [subtitle].
  final String? heading;
  final String? subtitle;
  final String? note;
  final String? freeDay;

  final SchedulePhoto? photo;

  /// The design with the user's own words in it, as it's kept to use again.
  ScheduleDesign get designWithWords =>
      design.copyWith(heading: heading, note: note, freeDay: freeDay);

  static const _keep = Object();

  ScheduleLook copyWith({
    ScheduleDesign? design,
    ScheduleSize? size,
    ScheduleNames? names,
    bool? showRoom,
    bool? showTeacher,
    bool? twentyFourHour,
    bool? clockSpace,
    bool? buttonSpace,
    bool? showCredit,
    Object? heading = _keep,
    Object? subtitle = _keep,
    Object? note = _keep,
    Object? freeDay = _keep,
    Object? photo = _keep,
  }) => ScheduleLook(
    design: design ?? this.design,
    size: size ?? this.size,
    names: names ?? this.names,
    showRoom: showRoom ?? this.showRoom,
    showTeacher: showTeacher ?? this.showTeacher,
    twentyFourHour: twentyFourHour ?? this.twentyFourHour,
    clockSpace: clockSpace ?? this.clockSpace,
    buttonSpace: buttonSpace ?? this.buttonSpace,
    showCredit: showCredit ?? this.showCredit,
    heading: heading == _keep ? this.heading : heading as String?,
    subtitle: subtitle == _keep ? this.subtitle : subtitle as String?,
    note: note == _keep ? this.note : note as String?,
    freeDay: freeDay == _keep ? this.freeDay : freeDay as String?,
    photo: photo == _keep ? this.photo : photo as SchedulePhoto?,
  );

  Map<String, Object?> toJson() => {
    'design': design.toJson(),
    'size': size.name,
    'names': names.name,
    'room': showRoom,
    'teacher': showTeacher,
    '24h': twentyFourHour,
    'clock': clockSpace,
    'buttons': buttonSpace,
    'credit': showCredit,
    'heading': ?heading,
    'subtitle': ?subtitle,
    'note': ?note,
    'freeDay': ?freeDay,
    'photo': ?photo?.toJson(),
  };

  static ScheduleLook fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const ScheduleLook();
    T named<T extends Enum>(List<T> values, Object? name, T fallback) =>
        values.where((value) => value.name == name).firstOrNull ?? fallback;
    bool flag(String key, bool fallback) =>
        json[key] is bool ? json[key]! as bool : fallback;
    String? words(String key) => json[key] is String
        ? cleanText(json[key], ScheduleDesign.maxWordsLength)
        : null;
    return ScheduleLook(
      // Before designs, a look was one of five styles, in two layouts.
      design:
          ScheduleDesign.fromJson(json['design']) ??
          (scheduleDesignOf(json['style']) ?? classicDesign).copyWith(
            layout: json['layout'] == ScheduleLayout.list.name
                ? ScheduleLayout.list
                : ScheduleLayout.grid,
          ),
      size: named(ScheduleSize.values, json['size'], ScheduleSize.phone),
      names: named(
        ScheduleNames.values,
        json['names'],
        // As it was then too: a switch for codes.
        flag('code', false) ? ScheduleNames.nameAndCode : ScheduleNames.name,
      ),
      showRoom: flag('room', true),
      showTeacher: flag('teacher', false),
      twentyFourHour: flag('24h', false),
      clockSpace: flag('clock', true),
      buttonSpace: flag('buttons', false),
      showCredit: flag('credit', true),
      heading: words('heading'),
      subtitle: words('subtitle'),
      note: words('note'),
      freeDay: words('freeDay'),
      photo: SchedulePhoto.fromJson(json['photo']),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ScheduleLook &&
      other.design == design &&
      other.size == size &&
      other.names == names &&
      other.showRoom == showRoom &&
      other.showTeacher == showTeacher &&
      other.twentyFourHour == twentyFourHour &&
      other.clockSpace == clockSpace &&
      other.buttonSpace == buttonSpace &&
      other.showCredit == showCredit &&
      other.heading == heading &&
      other.subtitle == subtitle &&
      other.note == note &&
      other.freeDay == freeDay &&
      other.photo == photo;

  @override
  int get hashCode => Object.hash(
    design,
    size,
    names,
    showRoom,
    showTeacher,
    twentyFourHour,
    clockSpace,
    buttonSpace,
    showCredit,
    heading,
    subtitle,
    note,
    freeDay,
    photo,
  );
}
