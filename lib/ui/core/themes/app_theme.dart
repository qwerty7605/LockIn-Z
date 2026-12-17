import 'package:material_ui/material_ui.dart';

/// The app's look: Soft Lilac with Blush Petal beside it, both soft
/// pastels. The pastels themselves fill large, calm areas (containers,
/// covers, the picked tool); deeper shades of the same hues carry text and
/// buttons, so everything stays easy to read. Light and dark Material 3
/// themes share the shapes.
abstract final class AppTheme {
  /// Soft Lilac, #C8B0D4.
  static const lilac = Color(0xFFC8B0D4);

  /// Blush Petal, #F8CBDC.
  static const blush = Color(0xFFF8CBDC);

  static const _lightScheme = ColorScheme(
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
    tertiary: Color(0xFF6B5C7E),
    onTertiary: Color(0xFFFFFFFF),
    tertiaryContainer: Color(0xFFEEDDF9),
    onTertiaryContainer: Color(0xFF261A38),
    error: Color(0xFFB3261E),
    onError: Color(0xFFFFFFFF),
    errorContainer: Color(0xFFF9DEDC),
    onErrorContainer: Color(0xFF410E0B),
    surface: Color(0xFFFFF8FB),
    onSurface: Color(0xFF1F1A22),
    onSurfaceVariant: Color(0xFF4D4452),
    surfaceDim: Color(0xFFE3D8E1),
    surfaceBright: Color(0xFFFFF8FB),
    surfaceContainerLowest: Color(0xFFFFFFFF),
    surfaceContainerLow: Color(0xFFFCF1F7),
    surfaceContainer: Color(0xFFF7EBF3),
    surfaceContainerHigh: Color(0xFFF1E5EE),
    surfaceContainerHighest: Color(0xFFEBDFE9),
    outline: Color(0xFF7F7384),
    outlineVariant: Color(0xFFD2C3D6),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: Color(0xFF352E37),
    onInverseSurface: Color(0xFFF9EEF6),
    inversePrimary: lilac,
    surfaceTint: Color(0xFF6E4F80),
  );

  static const _darkScheme = ColorScheme(
    brightness: Brightness.dark,
    primary: lilac,
    onPrimary: Color(0xFF3A2249),
    primaryContainer: Color(0xFF553C66),
    onPrimaryContainer: Color(0xFFEEDCF7),
    primaryFixed: Color(0xFFEEDCF7),
    primaryFixedDim: lilac,
    onPrimaryFixed: Color(0xFF29123A),
    onPrimaryFixedVariant: Color(0xFF563C67),
    secondary: blush,
    onSecondary: Color(0xFF4A1E30),
    secondaryContainer: Color(0xFF6B3149),
    onSecondaryContainer: Color(0xFFFFD9E4),
    secondaryFixed: Color(0xFFFFD9E4),
    secondaryFixedDim: blush,
    onSecondaryFixed: Color(0xFF3A0B1F),
    onSecondaryFixedVariant: Color(0xFF71334B),
    tertiary: Color(0xFFD7C2EA),
    onTertiary: Color(0xFF3B2C4E),
    tertiaryContainer: Color(0xFF524366),
    onTertiaryContainer: Color(0xFFEEDDF9),
    error: Color(0xFFF2B8B5),
    onError: Color(0xFF601410),
    errorContainer: Color(0xFF8C1D18),
    onErrorContainer: Color(0xFFF9DEDC),
    surface: Color(0xFF17121A),
    onSurface: Color(0xFFEBDFEA),
    onSurfaceVariant: Color(0xFFD2C3D6),
    surfaceDim: Color(0xFF17121A),
    surfaceBright: Color(0xFF3E3741),
    surfaceContainerLowest: Color(0xFF120D14),
    surfaceContainerLow: Color(0xFF1F1A22),
    surfaceContainer: Color(0xFF241E26),
    surfaceContainerHigh: Color(0xFF2E2831),
    surfaceContainerHighest: Color(0xFF39333C),
    outline: Color(0xFF9B8DA0),
    outlineVariant: Color(0xFF4D4452),
    shadow: Color(0xFF000000),
    scrim: Color(0xFF000000),
    inverseSurface: Color(0xFFEBDFEA),
    onInverseSurface: Color(0xFF352E37),
    inversePrimary: Color(0xFF6E4F80),
    surfaceTint: lilac,
  );

  static final ThemeData light = _theme(_lightScheme);
  static final ThemeData dark = _theme(_darkScheme);

  static ThemeData _theme(ColorScheme colors) {
    const rounded = RoundedRectangleBorder(
      borderRadius: BorderRadius.all(Radius.circular(20)),
    );
    return ThemeData(
      colorScheme: colors,
      scaffoldBackgroundColor: colors.surface,
      appBarTheme: AppBarTheme(
        backgroundColor: colors.surface,
        surfaceTintColor: Colors.transparent,
        scrolledUnderElevation: 2,
        centerTitle: false,
        titleTextStyle: TextStyle(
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
