import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/app_look.dart';
import 'package:lockin_z/ui/core/readable_color.dart';
import 'package:lockin_z/ui/core/themes/app_theme.dart';
import 'package:lockin_z/ui/look/widgets/look_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('starts white, with a purple accent and lilac and blush covers', () {
    final theme = AppTheme.of(const AppLook(), Brightness.light);

    expect(theme.colorScheme.primary, AppTheme.accent);
    expect(theme.colorScheme.surface, const Color(0xFFFFFFFF));
    expect(theme.extension<CoverColors>(), CoverColors.lilacAndBlush);
  });

  /// The colors offered, and some that are hard to get right.
  final mainColors = [
    null,
    ...lookColors.keys,
    0xFFFFEB3B,
    0xFF111111,
    0xFFFFFFFF,
  ];

  test('every color offered reads well, light and dark', () {
    for (final color in mainColors) {
      for (final brightness in Brightness.values) {
        final look = AppLook(color: color);
        final colors = AppTheme.of(look, brightness).colorScheme;
        final what = '$color, $brightness';
        expect(colors.brightness, brightness, reason: what);
        for (final (text, background) in [
          (colors.onSurface, colors.surface),
          (colors.onSurfaceVariant, colors.surface),
          (colors.onPrimary, colors.primary),
          (colors.onSecondaryContainer, colors.secondaryContainer),
          (colors.onPrimaryContainer, colors.primaryContainer),
          (colors.onTertiaryContainer, colors.tertiaryContainer),
          (colors.onErrorContainer, colors.errorContainer),
          (colors.onInverseSurface, colors.inverseSurface),
          for (final fill in [
            colors.surface,
            colors.surfaceContainerLow,
            colors.surfaceContainerHigh,
            colors.surfaceContainerHighest,
          ]) ...[
            (colors.onSurface, fill),
            (colors.onSurfaceVariant, fill),
            (colors.error, fill),
          ],
        ]) {
          expect(
            contrastOf(text, background),
            greaterThanOrEqualTo(4.5),
            reason: what,
          );
        }
        // The accent stands out as an icon, a line or a button.
        for (final fill in [colors.surface, colors.surfaceContainerLow]) {
          expect(
            contrastOf(colors.primary, fill),
            greaterThanOrEqualTo(3),
            reason: what,
          );
        }
        final covers = AppTheme.of(look, brightness).extension<CoverColors>()!;
        for (final (from, to) in covers.pairs) {
          expect(contrastOf(covers.ink, from), greaterThan(4.5), reason: what);
          expect(contrastOf(covers.ink, to), greaterThan(4.5), reason: what);
        }
      }
    }
  });

  test('menus look alike, and show over a sheet in the dark', () {
    for (final brightness in Brightness.values) {
      final theme = AppTheme.of(const AppLook(), brightness);
      final fill = theme.popupMenuTheme.color!;
      final style = theme.menuTheme.style!;
      expect(style.backgroundColor!.resolve({}), fill);
      expect(style.shape!.resolve({}), theme.popupMenuTheme.shape);
      if (brightness == Brightness.dark) {
        expect(
          fill.computeLuminance(),
          greaterThan(
            theme.bottomSheetTheme.backgroundColor!.computeLuminance(),
          ),
        );
      }
    }
  });

  testWidgets('a switch ends where everything else does', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.of(const AppLook(), Brightness.light),
        home: Scaffold(
          body: SwitchListTile(
            title: const Text('Vibrate'),
            value: true,
            onChanged: (_) {},
          ),
        ),
      ),
    );
    final row = tester.getRect(find.byType(SwitchListTile));
    final button = tester.getRect(find.byType(Switch));
    expect(row.right - button.right, 16);
    // As wide as what's seen of it.
    expect(button.width, 52);
  });

  test('grays and words have no color, whatever the main color', () {
    for (final color in mainColors) {
      for (final brightness in Brightness.values) {
        final isDark = brightness == Brightness.dark;
        final theme = AppTheme.of(AppLook(color: color), brightness);
        final colors = theme.colorScheme;
        for (final gray in [
          colors.surface,
          colors.surfaceContainerLowest,
          colors.surfaceContainerLow,
          colors.surfaceContainer,
          colors.surfaceContainerHigh,
          colors.surfaceContainerHighest,
          colors.onSurface,
          colors.onSurfaceVariant,
          colors.outline,
          colors.outlineVariant,
          colors.inverseSurface,
          colors.onInverseSurface,
          colors.onPrimaryContainer,
          colors.onSecondaryContainer,
          for (final style in [
            theme.textButtonTheme.style!,
            theme.outlinedButtonTheme.style!,
          ])
            for (final states in <Set<WidgetState>>[
              {},
              {WidgetState.disabled},
            ])
              style.foregroundColor!.resolve(states)!,
          theme.snackBarTheme.actionTextColor!,
        ]) {
          expect(gray.r, gray.g, reason: '$color, $brightness');
          expect(gray.g, gray.b, reason: '$color, $brightness');
        }
        expect(
          colors.surface,
          isDark ? const Color(0xFF121212) : const Color(0xFFFFFFFF),
        );
        expect(colors.onSurface, isDark ? textWhite : textInk);
        // Lighter the nearer something is in the dark, darker in the light.
        final fills = [
          colors.surface,
          colors.surfaceContainerLow,
          colors.surfaceContainer,
          colors.surfaceContainerHigh,
          colors.surfaceContainerHighest,
        ].map((fill) => fill.computeLuminance()).toList();
        expect(
          fills,
          [...fills]..sort((a, b) => isDark ? a.compareTo(b) : b.compareTo(a)),
        );
      }
    }
  });

  test('a main color is used as picked where white words read on it', () {
    for (final color in [0xFF2F6FD6, 0xFF0E5F57]) {
      final colors = AppTheme.of(
        AppLook(color: color),
        Brightness.light,
      ).colorScheme;
      expect(colors.primary, Color(color));
    }
  });

  test("another color colors the app's covers", () {
    final blue = AppTheme.of(
      AppLook(color: lookColors.keys.first),
      Brightness.light,
    );
    final covers = blue.extension<CoverColors>()!;

    expect(covers.pairs.first.$1, isNot(AppTheme.lilac));
    expect(covers.pairs.first.$1.b, greaterThan(covers.pairs.first.$1.r));
  });
}
