import 'package:material_ui/material_ui.dart';

import '../../../domain/models/class_schedule.dart';
import '../../../domain/models/schedule_font.dart';

/// Which parts of a design its picture uses, so that the user is only
/// offered choices that change something.
extension ScheduleDesignOptions on ScheduleDesign {
  /// Whether days are columns beside each other.
  bool get isWeek =>
      layout == ScheduleLayout.grid || layout == ScheduleLayout.table;

  /// Whether each day has a card, rather than each class a box.
  bool get hasDayCards =>
      layout == ScheduleLayout.cards ||
      layout == ScheduleLayout.tabs ||
      layout == ScheduleLayout.tiles;

  bool get _hasBadge => header == ScheduleHeader.badge;

  bool get usesFill => layout != ScheduleLayout.lined;

  bool get usesAlternate => switch (layout) {
    ScheduleLayout.lined => false,
    ScheduleLayout.timeline => fill != ScheduleFill.none,
    _ => true,
  };

  /// Whether every other box looks different. In tabs, only the tabs do.
  bool get _hasOthers =>
      usesAlternate && alternate && layout != ScheduleLayout.tabs;

  /// Whether there are boxes, if only every other one has an edge.
  bool get _hasBoxes => usesFill && (fill != ScheduleFill.none || _hasOthers);

  /// Whether boxes always have a line around them, thick or thin.
  bool get isAlwaysBordered =>
      usesFill && (fill == ScheduleFill.outline || fill == ScheduleFill.glass);

  bool get usesBorder => _hasBoxes || _hasBadge;

  bool get usesShadow =>
      _hasBadge ||
      usesFill &&
          switch (fill) {
            ScheduleFill.outline => _hasOthers,
            // The others are only outlines on cards without a color.
            ScheduleFill.none => _hasOthers && (!hasDayCards || colorDays),
            _ => true,
          };

  bool get usesCorners =>
      _hasBoxes ||
      _hasBadge ||
      layout == ScheduleLayout.tabs ||
      panel == SchedulePanel.paper ||
      panel == SchedulePanel.glass ||
      isWeek && lines == ScheduleLines.columns ||
      usesFreePeriods && freePeriods ||
      usesDayStyle && dayStyle != ScheduleDayStyle.plain;

  bool get usesLines => isWeek || layout == ScheduleLayout.lined;

  bool get usesCentered => switch (layout) {
    ScheduleLayout.timeline || ScheduleLayout.tabs => false,
    ScheduleLayout.cards => dayNames != ScheduleDayNames.letter,
    _ => true,
  };

  bool get usesDayStyle =>
      isWeek || layout == ScheduleLayout.list || layout == ScheduleLayout.lined;

  bool get usesFreePeriods => layout == ScheduleLayout.grid;

  bool get usesFreeDays => !isWeek;

  /// Whether cards have a dot before each class.
  bool get _hasDots => switch (layout) {
    ScheduleLayout.tabs => true,
    ScheduleLayout.cards => !centered || !usesCentered,
    ScheduleLayout.tiles => !centered,
    _ => false,
  };

  /// Whether classes' own colors, the design's or one for all make a
  /// difference: in boxes, or in dots before their names.
  bool get usesClassColors =>
      !colorDays &&
      switch (layout) {
        ScheduleLayout.grid ||
        ScheduleLayout.table ||
        ScheduleLayout.list => _hasBoxes,
        ScheduleLayout.timeline || ScheduleLayout.lined => true,
        _ => _hasDots,
      };

  bool get usesColorDays => switch (layout) {
    ScheduleLayout.timeline || ScheduleLayout.lined => true,
    ScheduleLayout.grid || ScheduleLayout.table =>
      _hasBoxes ||
          dayStyle == ScheduleDayStyle.pill ||
          lines == ScheduleLines.columns,
    ScheduleLayout.list => _hasBoxes || dayStyle != ScheduleDayStyle.plain,
    _ => _hasBoxes || _hasDots,
  };

  /// Whether the design's own set of colors shows on days, on classes, or
  /// only on what's around them.
  bool get usesSetOnDays => colorDays && usesColorDays;

  bool get usesSetOnClasses =>
      usesClassColors && classColors == ScheduleClassColors.set;

  bool get usesSet =>
      usesSetOnDays ||
      usesSetOnClasses ||
      _hasColoredDoodles ||
      backdrop == ScheduleBackdrop.confetti;

  /// Whether the background's color shows. Over the user's photo it's what
  /// fades it.
  bool usesPaper({required bool hasPhoto}) =>
      backdrop != ScheduleBackdrop.photo || !hasPhoto || dim > 0;

  bool usesPaper2({required bool hasPhoto}) =>
      backdrop != ScheduleBackdrop.plain &&
      (backdrop != ScheduleBackdrop.photo || !hasPhoto);

  bool get _hasSheet =>
      panel == SchedulePanel.paper || panel == SchedulePanel.receipt;

  /// Whether days' cards are filled, not counting every other one.
  bool get _hasFilledCards =>
      hasDayCards &&
      !colorDays &&
      fill != ScheduleFill.none &&
      fill != ScheduleFill.outline;

  bool get _hasOtherCards =>
      hasDayCards && !colorDays && _hasOthers && fill != ScheduleFill.none;

  /// Whether the cards' color shows, or that of the sheet they're on.
  bool get usesCard =>
      _hasSheet ||
      (colors.card2 == null
          ? _hasFilledCards || _hasOtherCards
          : _hasFilledCards && panel == SchedulePanel.none);

  /// Whether the second color shows: every other card's, or the cards' if
  /// they're on a sheet.
  bool get usesCard2 => panel == SchedulePanel.none
      ? _hasOtherCards
      : _hasFilledCards || _hasOtherCards && fill == ScheduleFill.outline;

  bool get usesDoodles => doodles != ScheduleDoodles.none;

  /// Whether the small drawings have the design's colors. Leaves are always
  /// green, and fruit has its own.
  bool get _hasColoredDoodles =>
      usesDoodles &&
      doodles != ScheduleDoodles.leaves &&
      doodles != ScheduleDoodles.fruit &&
      doodleAmount > 0 &&
      !doodleLines;

  bool get usesAccent {
    final onTitle = switch (header) {
      ScheduleHeader.underline ||
      ScheduleHeader.split ||
      ScheduleHeader.twoColors ||
      ScheduleHeader.badge ||
      ScheduleHeader.band => true,
      _ => false,
    };
    final onDays = switch (dayStyle) {
      ScheduleDayStyle.plain => false,
      ScheduleDayStyle.band when isWeek => true,
      _ => usesDayStyle && !colorDays,
    };
    final onClasses =
        usesClassColors &&
        (classColors == ScheduleClassColors.one ||
            classColors == ScheduleClassColors.set && colors.classes.isEmpty) &&
        !hasDayCards &&
        layout != ScheduleLayout.lined;
    final onLabels =
        (layout == ScheduleLayout.tabs ||
            layout == ScheduleLayout.cards &&
                dayNames == ScheduleDayNames.letter) &&
        !(colorDays && fill == ScheduleFill.none);
    final behind = switch (backdrop) {
      ScheduleBackdrop.glow ||
      ScheduleBackdrop.notebook ||
      ScheduleBackdrop.lines ||
      ScheduleBackdrop.confetti ||
      ScheduleBackdrop.petals => true,
      _ => false,
    };
    return onTitle ||
        onDays ||
        onClasses ||
        onLabels ||
        behind ||
        layout == ScheduleLayout.timeline && !colorDays ||
        hasDayCards && fill == ScheduleFill.side && !colorDays ||
        isWeek && lines == ScheduleLines.columns && !colorDays ||
        panel == SchedulePanel.paper && tilt != 0 ||
        _hasColoredDoodles;
  }

  bool get usesTitleSize => header != ScheduleHeader.none;

  /// Whether the title's letters show: in the title, in days' names, or in
  /// the note, which has them if they join up.
  bool get usesTitleFont => usesTitleSize || titleDays || note.isNotEmpty;

  /// Letters that join up have no capitals to write a title in.
  bool get usesCapitals => usesTitleSize && !_joinsUp(titleFont);

  bool get usesTitleDays => titleFont != textFont;

  bool get usesDayCapitals => !_joinsUp(titleDays ? titleFont : textFont);

  static bool _joinsUp(String font) => ScheduleFont.of(font).isScript;

  /// With classes' colors from [value]. The design's own set is filled if
  /// it has none yet.
  ScheduleDesign withClassColors(ScheduleClassColors value) => copyWith(
    classColors: value,
    colors: value == ScheduleClassColors.set ? _filledColors : null,
  );

  /// With a color for each day, or without.
  ScheduleDesign withColorDays(bool value) =>
      copyWith(colorDays: value, colors: value ? _filledColors : null);

  ScheduleColors get _filledColors => colors.classes.isEmpty
      ? colors.copyWith(classes: colorsLike(Color(colors.accent)))
      : colors;
}

/// Five colors that go with [color], itself first: as light and as strong,
/// from around the color wheel.
List<int> colorsLike(Color color) {
  final own = HSLColor.fromColor(color);
  // Black, white and gray have none to go with.
  final isGray = own.saturation < 0.2;
  final start = isGray
      ? own.withSaturation(0.45).withLightness(own.lightness.clamp(0.45, 0.78))
      : own;
  return [
    for (final turn in const [0, 45, 130, 190, 280])
      turn == 0 && !isGray
          ? color.toARGB32() | 0xFF000000
          : start
                .withHue((start.hue + turn) % 360)
                .withLightness(start.lightness.clamp(0.3, 0.85))
                .toColor()
                .toARGB32(),
  ];
}
