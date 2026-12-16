import 'package:material_ui/material_ui.dart';

/// Light and dark Material 3 themes generated from one brand color.
abstract final class AppTheme {
  static const Color _seed = Color(0xFF3949AB);

  static final ThemeData light = ThemeData(
    colorScheme: ColorScheme.fromSeed(seedColor: _seed),
  );

  static final ThemeData dark = ThemeData(
    colorScheme: ColorScheme.fromSeed(
      seedColor: _seed,
      brightness: Brightness.dark,
    ),
  );
}
