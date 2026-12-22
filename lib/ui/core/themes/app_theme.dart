import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/app_look.dart';

/// The app's look: light unless the user picks dark, mostly white, with
/// Soft Lilac and Blush Petal as its colors unless the user picks another,
/// about 60% white, 30% soft color and 10% strong accent. The pastels fill
/// calm areas (cards, covers, the picked tool); deeper shades of the same
/// hues carry text and buttons, so everything reads at 4.5:1 or better.
/// Running text stays dark gray: color goes on fills, icons and lines, not
/// on words. Sage green, across the color wheel from both, marks what's
/// right or done.
abstract final class AppTheme {
  /// Soft Lilac, #C8B0D4.
  static const lilac = Color(0xFFC8B0D4);

  /// Blush Petal, #F8CBDC.
  static const blush = Color(0xFFF8CBDC);

  static const _scheme = ColorScheme(
    brightness: Brightness.light,
    primary: Color(0xFF6E4F80),
    onPrimary: Color(0xFFFFFFFF),
    primaryContainer: Color(0xFFE6D9EE),
    onPrimaryContainer: Color(0xFF3B2449),
    primaryFixed: Color(0xFFEEDCF7),
    primaryFixedDim: lilac,
    onPrimaryFixed: Color(0xFF29123A),
    onPrimaryFixedVariant: Color(0xFF563C67),
    secondary: Color(0xFF8E4A63),
    onSecondary: Color(0xFFFFFFFF),
    secondaryContainer: blush,
    onSecondaryContainer: Color(0xFF4A1E30),
    secondaryFixed: Color(0xFFFFD9E4),
    secondaryFixedDim: blush,
    onSecondaryFixed: Color(0xFF3A0B1F),
    onSecondaryFixedVariant: Color(0xFF71334B),
    tertiary: Color(0xFF2F6B55),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFD3EFE2),
    onTertiaryContainer: Color(0xFF1E4D3C),
    error: Color(0xFFB3261E),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFF9DEDC),
    onErrorContainer: Color(0xFF410E0B),
    surface: Color(0xFFFFFFFF),
    onSurface: Color(0xFF1F1A22),
    onSurfaceVariant: Color(0xFF4D4452),
    surfaceDim: Color(0xFFE9E1EC),
    surfaceBright: Color(0xFFFFFFFF),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFFCF8FD),
    surfaceContainer: Color(0xFFF7F1F9),
    surfaceContainerHigh: Color(0xFFF2EBF5),
    surfaceContainerHighest: Color(0xFFECE4F0),
    outline: Color(0xFF7F7384),
    outlineVariant: Color(0xFFE3D8E6),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: Color(0xFF3B2E42),
    onInverseSurface: Color(0xFFFAF2FC),
    inversePrimary: lilac,
    surfaceTint: Color(0xFF6E4F80),
  );

  static final ThemeData light = _theme(_scheme, CoverColors.lilacAndBlush);

  /// The app's look as [look] has it, light or dark as [brightness] says:
  /// another main color, or the dark look, makes its colors from that
  /// color, or from the lilac.
  static ThemeData of(AppLook look, Brightness brightness) {
    final color = look.color;
    if (color == null && brightness == Brightness.light) return light;
    var colors = ColorScheme.fromSeed(
      seedColor: color == null ? _scheme.primary : Color(color),
      brightness: brightness,
    );
    if (brightness == Brightness.light) {
      // White, as the app is.
      colors = colors.copyWith(
        surface: Colors.white,
        surfaceBright: Colors.white,
        surfaceContainerLowest: Colors.white,
      );
    }
    return _theme(colors, CoverColors.from(colors));
  }

  static ThemeData _theme(ColorScheme colors, CoverColors covers) {
    const rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(20)),
    );
    // The font of everything else: a style without one gets the phone's own.
    final titleFont = Typography.material2021(platform: defaultTargetPlatform)
        .black
        .titleLarge!;
    return ThemeData(
      colorScheme: colors,
      extensions: [covers],
      scaffoldBackgroundColor: colors.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 2,
        centerTitle: false,
        titleTextStyle: titleFont.copyWith(
          color: colors.onSurface,
          fontSize: 22,
          fontWeight: FontWeight.w600,
          letterSpacing: 0.2,
        ),
      ),
      cardTheme: CardThemeData(
        elevation: 0,
        color: colors.surfaceContainerLow,
        shape: RoundedRectangleBorder(
          borderRadius: const BorderRadius.all(Radius.circular(20)),
          side: BorderSide(color: colors.outlineVariant.withValues(alpha: 0.6)),
        ),
      ),
      floatingActionButtonTheme: FloatingActionButtonThemeData(
        backgroundColor: colors.secondaryContainer,
        foregroundColor: colors.onSecondaryContainer,
        elevation: 2,
        focusElevation: 3,
        hoverElevation: 3,
        highlightElevation: 3,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(18)),
        ),
      ),
      dialogTheme: const DialogThemeData(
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
        color: colors.surfaceContainerLow,
        surfaceTintColor: Colors.transparent,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
      // Tab names stay dark gray; the line under the picked one shows the
      // color.
      tabBarTheme: TabBarThemeData(
        labelColor: colors.onSurface,
        unselectedLabelColor: colors.onSurfaceVariant,
        indicatorColor: colors.primary,
      ),
      chipTheme: ChipThemeData(
        shape: const StadiumBorder(),
        selectedColor: colors.secondaryContainer,
        checkmarkColor: colors.onSecondaryContainer,
        side: BorderSide(color: colors.outlineVariant),
      ),
      filledButtonTheme: const FilledButtonThemeData(
        style: ButtonStyle(shape: WidgetStatePropertyAll(StadiumBorder())),
      ),
      outlinedButtonTheme: const OutlinedButtonThemeData(
        style: ButtonStyle(shape: WidgetStatePropertyAll(StadiumBorder())),
      ),
      textButtonTheme: const TextButtonThemeData(
        style: ButtonStyle(shape: WidgetStatePropertyAll(StadiumBorder())),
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
      ),
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        shape: rounded,
      ),
      listTileTheme: const ListTileThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(16)),
        ),
      ),
      sliderTheme: SliderThemeData(
        activeTrackColor: colors.primary,
        thumbColor: colors.primary,
        inactiveTrackColor: colors.primaryContainer,
      ),
      switchTheme: SwitchThemeData(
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
/// the circles on empty screens, with the dark ink drawn on them. They
/// follow the app's main color, and stay light in the dark look, as paper
/// does.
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

  /// Made from [colors]' light shades, which are the same in light and
  /// dark.
  factory CoverColors.from(ColorScheme colors) => CoverColors(
    pairs: [
      (colors.primaryFixedDim, colors.secondaryFixedDim),
      (colors.secondaryFixedDim, colors.primaryFixedDim),
      (colors.primaryFixed, colors.primaryFixedDim),
      (colors.secondaryFixed, colors.secondaryFixedDim),
    ],
    ink: colors.onPrimaryFixed,
  );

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
