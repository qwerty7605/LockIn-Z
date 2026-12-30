import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/app_look.dart';
import '../readable_color.dart';

/// The app's look: white with dark gray words, or in the dark look dark
/// gray with white ones. The grays have no tint, and there's one accent, the
/// purple of Soft Lilac unless the user picks another color. It's for what
/// to tap and what's picked: buttons, switches, the day picked, icons. Words
/// are never in it, and read at 4.5:1 or better on everything. Green marks
/// what's right or done, red what went wrong. Soft Lilac and Blush Petal
/// fill the covers of notebooks.
abstract final class AppTheme {
  /// Soft Lilac, #C8B0D4.
  static const lilac = Color(0xFFC8B0D4);

  /// Blush Petal, #F8CBDC.
  static const blush = Color(0xFFF8CBDC);

  /// The app's own accent, a deeper shade of the lilac.
  static const accent = Color(0xFF6E4F80);

  static final ThemeData light = of(const AppLook(), Brightness.light);

  /// The app's look as [look] has it, light or dark as [brightness] says.
  static ThemeData of(AppLook look, Brightness brightness) {
    final color = look.color == null ? null : Color(look.color!);
    final isDark = brightness == Brightness.dark;
    return _theme(
      isDark ? _dark(color) : _light(color),
      color == null
          ? (isDark ? CoverColors.dark : CoverColors.lilacAndBlush)
          : CoverColors.from(color, brightness),
    );
  }

  static const _darkGray = Color(0xFF121212);

  /// The accent of the dark look, from [color], or the app's own: bright
  /// enough to stand out from the grays, and dark enough for white words on
  /// it.
  static Color darkAccent(Color? color) =>
      color == null ? const Color(0xFF8E63AB) : shadeOf(color, 0.176);

  static ColorScheme _light(Color? color) {
    // The color itself when white words read on it, or a deeper shade.
    final main = color == null
        ? accent
        : contrastOf(color, Colors.white) >= 4.5
        ? color
        : shadeOf(color, 0.18);
    final soft = color == null
        ? const Color(0xFFE6D9EE)
        : softFill(color, Colors.white, 0.76);
    return ColorScheme(
      brightness: Brightness.light,
      primary: main,
      onPrimary: Colors.white,
      primaryContainer: soft,
      onPrimaryContainer: textInk,
      secondary: main,
      onSecondary: Colors.white,
      secondaryContainer: soft,
      onSecondaryContainer: textInk,
      tertiary: const Color(0xFF2F6B55),
      onTertiary: Colors.white,
      tertiaryContainer: const Color(0xFFD3EFE2),
      onTertiaryContainer: textInk,
      error: const Color(0xFFB3261E),
      onError: Colors.white,
      errorContainer: const Color(0xFFF9DEDC),
      onErrorContainer: textInk,
      surface: Colors.white,
      onSurface: textInk,
      onSurfaceVariant: const Color(0xFF545454),
      surfaceDim: const Color(0xFFDEDEDE),
      surfaceBright: Colors.white,
      surfaceContainerLowest: Colors.white,
      surfaceContainerLow: const Color(0xFFFAFAFA),
      surfaceContainer: const Color(0xFFF5F5F5),
      surfaceContainerHigh: const Color(0xFFF0F0F0),
      surfaceContainerHighest: const Color(0xFFE8E8E8),
      outline: const Color(0xFF767676),
      outlineVariant: const Color(0xFFDEDEDE),
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: const Color(0xFF303030),
      onInverseSurface: const Color(0xFFF5F5F5),
      inversePrimary: lilac,
      surfaceTint: Colors.transparent,
    );
  }

  /// Dark gray rather than black, and lighter the nearer something is:
  /// cards and sheets over the screen, dialogs over those.
  static ColorScheme _dark(Color? color) {
    final main = darkAccent(color);
    final soft = color == null
        ? const Color(0xFF4A3A56)
        : softFill(main, _darkGray, 0.047);
    return ColorScheme(
      brightness: Brightness.dark,
      primary: main,
      onPrimary: Colors.white,
      primaryContainer: soft,
      onPrimaryContainer: textWhite,
      secondary: main,
      onSecondary: Colors.white,
      secondaryContainer: soft,
      onSecondaryContainer: textWhite,
      tertiary: const Color(0xFF4F9B7D),
      onTertiary: textInk,
      tertiaryContainer: const Color(0xFF1F4536),
      onTertiaryContainer: textWhite,
      error: const Color(0xFFFF7A70),
      onError: textInk,
      errorContainer: const Color(0xFF5C211C),
      onErrorContainer: textWhite,
      surface: _darkGray,
      onSurface: textWhite,
      onSurfaceVariant: const Color(0xFFB8B8B8),
      surfaceDim: const Color(0xFF0C0C0C),
      surfaceBright: const Color(0xFF3D3D3D),
      surfaceContainerLowest: const Color(0xFF0C0C0C),
      surfaceContainerLow: const Color(0xFF1C1C1C),
      surfaceContainer: const Color(0xFF212121),
      surfaceContainerHigh: const Color(0xFF2A2A2A),
      surfaceContainerHighest: const Color(0xFF353535),
      outline: const Color(0xFF8C8C8C),
      outlineVariant: const Color(0xFF3D3D3D),
      shadow: Colors.black,
      scrim: Colors.black,
      inverseSurface: const Color(0xFF3D3D3D),
      onInverseSurface: textWhite,
      inversePrimary: lilac,
      surfaceTint: Colors.transparent,
    );
  }

  static ThemeData _theme(ColorScheme colors, CoverColors covers) {
    const rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(20)),
    );
    // The font of everything else: a style without one gets the phone's own.
    final titleFont = Typography.material2021(platform: defaultTargetPlatform)
        .black
        .titleLarge!;
    // Words on buttons without a fill are like any others, only bolder.
    final words = WidgetStateProperty.resolveWith(
      (states) => states.contains(WidgetState.disabled)
          ? colors.onSurface.withValues(alpha: 0.38)
          : colors.onSurface,
    );
    final wordButton = ButtonStyle(
      shape: const WidgetStatePropertyAll(StadiumBorder()),
      foregroundColor: words,
      iconColor: words,
      textStyle: WidgetStatePropertyAll(
        titleFont.copyWith(
          fontSize: 14,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.1,
        ),
      ),
    );
    // Menus open over sheets too. In the dark look they're lighter than those,
    // as a shadow doesn't show there.
    final menuFill = colors.brightness == Brightness.dark
        ? colors.surfaceContainerHigh
        : colors.surfaceContainerLow;
    const menuShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(16)),
    );
    return ThemeData(
      colorScheme: colors,
      extensions: [covers],
      scaffoldBackgroundColor: colors.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 2,
        centerTitle: false,
        // The last button's icon is as far from its side as the first one's,
        // 16. It would be 12 otherwise.
        actionsPadding: const EdgeInsetsDirectional.only(end: 4),
        titleTextStyle: titleFont.copyWith(
          color: colors.onSurface,
          fontSize: 22,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        // As wide as what's above and below it.
        margin: EdgeInsets.zero,
        color: colors.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colors.primary,
        foregroundColor: colors.onPrimary,
        elevation: 2,
        focusElevation: 3,
        hoverElevation: 3,
        highlightElevation: 3,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(18)),
        ),
      ),
      dialogTheme: const DialogThemeData(
        // As Material has them: a line of words would run across a tablet's
        // whole screen otherwise.
        constraints: BoxConstraints(minWidth: 280, maxWidth: 560),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(28)),
        ),
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: colors.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
        dragHandleColor: colors.outlineVariant,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        color: menuFill,
        surfaceTintColor: Colors.transparent,
        shape: menuShape,
      ),
      menuTheme: MenuThemeData(
        style: MenuStyle(
          backgroundColor: WidgetStatePropertyAll(menuFill),
          surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
          shape: const WidgetStatePropertyAll(menuShape),
        ),
      ),
      // Tab names have no color; the line under the picked one does.
      tabBarTheme: TabBarThemeData(
        labelColor: colors.onSurface,
        unselectedLabelColor: colors.onSurfaceVariant,
        indicatorColor: colors.primary,
      ),
      // The picked ones have a fill and a darker edge. A check mark would make
      // them wider, and move the ones after them.
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        showCheckmark: false,
        selectedColor: colors.secondaryContainer,
        iconTheme: IconThemeData(color: colors.onSurface, size: 18),
        side: WidgetStateBorderSide.resolveWith(
          (states) => BorderSide(
            color: states.contains(WidgetState.selected)
                ? colors.primary
                : colors.outlineVariant,
          ),
        ),
      ),
      filledButtonTheme: const FilledButtonThemeData(
        style: ButtonStyle(shape: WidgetStatePropertyAll(StadiumBorder())),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(style: wordButton),
      textButtonTheme: TextButtonThemeData(
        style: wordButton.copyWith(
          // Without this there's more at the end of one with an icon, and less
          // with big words, so rows that end in one wouldn't be even.
          padding: const WidgetStatePropertyAll(
            EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: colors.surfaceContainerHighest.withValues(alpha: 0.5),
        border: const OutlineInputBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: const BorderRadius.all(Radius.circular(16)),
          borderSide: BorderSide(color: colors.outlineVariant),
        ),
        // The line around it shows the color while typing, and that
        // something's wrong. Words stay plain.
        labelStyle: TextStyle(color: colors.onSurfaceVariant),
        floatingLabelStyle: TextStyle(color: colors.onSurfaceVariant),
        errorStyle: TextStyle(color: colors.onSurface),
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: rounded,
        actionTextColor: colors.onInverseSurface,
        actionBackgroundColor: colors.onInverseSurface.withValues(alpha: 0.16),
      ),
      tooltipTheme: TooltipThemeData(
        decoration: BoxDecoration(
          color: colors.inverseSurface,
          borderRadius: const BorderRadius.all(Radius.circular(8)),
        ),
        textStyle: TextStyle(color: colors.onInverseSurface, fontSize: 14),
      ),
      listTileTheme: ListTileThemeData(
        // As much at the end as at the start; it has 24 there otherwise.
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        selectedColor: colors.onSurface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
      datePickerTheme: DatePickerThemeData(
        todayForegroundColor: WidgetStateProperty.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? colors.onPrimary
              : words.resolve(states),
        ),
      ),
      timePickerTheme: TimePickerThemeData(
        dayPeriodColor: WidgetStateColor.resolveWith(
          (states) => states.contains(WidgetState.selected)
              ? colors.primaryContainer
              : Colors.transparent,
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: colors.primary,
        thumbColor: colors.primary,
        inactiveTrackColor: colors.primaryContainer,
      ),
      switchTheme: SwitchThemeData(
        // It has 4 around it otherwise, and ended before everything else.
        padding: EdgeInsets.zero,
        trackColor: WidgetStateProperty.resolveWith(
          (states) =>
              states.contains(WidgetState.selected) ? colors.primary : null,
        ),
      ),
      progressIndicatorTheme: ProgressIndicatorThemeData(
        color: colors.primary,
        linearTrackColor: colors.secondaryContainer,
      ),
    );
  }
}

/// The soft colors of notebook covers that have none of their own, and of
/// the circles on empty screens, with the ink drawn on them. They follow
/// the app's main color, and are deeper in the dark look, with white ink.
class CoverColors extends ThemeExtension<CoverColors> {
  const CoverColors({required this.pairs, required this.ink});

  /// The app's own: lilac and blush.
  static const lilacAndBlush = CoverColors(
    pairs: [
      (AppTheme.lilac, AppTheme.blush),
      (AppTheme.blush, AppTheme.lilac),
      (Color(0xFFE6D9EE), AppTheme.lilac),
      (Color(0xFFFDE6EE), AppTheme.blush),
    ],
    ink: Color(0xFF3B2449),
  );

  /// The same for the dark look.
  static const dark = CoverColors(
    pairs: [
      (Color(0xFF6B5479), Color(0xFF7E5466)),
      (Color(0xFF7E5466), Color(0xFF6B5479)),
      (Color(0xFF7A6389), Color(0xFF5F4A6D)),
      (Color(0xFF855C6D), Color(0xFF6E4859)),
    ],
    ink: textWhite,
  );

  /// For a main color that's black, white or gray.
  static const grays = CoverColors(
    pairs: [
      (Color(0xFFC9C9C9), Color(0xFFDDDDDD)),
      (Color(0xFFDDDDDD), Color(0xFFC9C9C9)),
      (Color(0xFFE3E3E3), Color(0xFFC9C9C9)),
      (Color(0xFFEBEBEB), Color(0xFFDDDDDD)),
    ],
    ink: textInk,
  );

  /// Shades of [color] and of a grayer one next to it.
  factory CoverColors.from(Color color, Brightness brightness) {
    if (brightness == Brightness.dark) {
      const black = Color(0xFF121212);
      final first = AppTheme.darkAccent(color);
      final second = Color.lerp(first, const Color(0xFF747474), 0.5)!;
      Color shade(Color color, double luminance) =>
          softFill(color, black, luminance);
      return CoverColors(
        pairs: [
          (shade(first, 0.12), shade(second, 0.09)),
          (shade(second, 0.12), shade(first, 0.09)),
          (shade(first, 0.13), shade(first, 0.07)),
          (shade(second, 0.13), shade(second, 0.07)),
        ],
        ink: textWhite,
      );
    }
    // Black, white and grays have no color to make shades of.
    if (HSLColor.fromColor(color).saturation < 0.08) return grays;
    final colors = ColorScheme.fromSeed(seedColor: color);
    final (first, second) = (colors.primaryFixedDim, colors.secondaryFixedDim);
    return CoverColors(
      pairs: [
        (first, second),
        (second, first),
        (colors.primaryFixed, first),
        (colors.secondaryFixed, second),
      ],
      ink: colors.onPrimaryFixed,
    );
  }

  /// Each a top left and bottom right color.
  final List<(Color, Color)> pairs;
  final Color ink;

  /// The theme's, or the app's own.
  static CoverColors of(BuildContext context) =>
      Theme.of(context).extension<CoverColors>() ?? lilacAndBlush;

  @override
  CoverColors copyWith({List<(Color, Color)>? pairs, Color? ink}) =>
      CoverColors(pairs: pairs ?? this.pairs, ink: ink ?? this.ink);

  @override
  CoverColors lerp(CoverColors? other, double t) {
    if (other == null || other.pairs.length != pairs.length) return this;
    return CoverColors(
      pairs: [
        for (final (i, (from, to)) in pairs.indexed)
          (
            Color.lerp(from, other.pairs[i].$1, t)!,
            Color.lerp(to, other.pairs[i].$2, t)!,
          ),
      ],
      ink: Color.lerp(ink, other.ink, t)!,
    );
  }
}
