import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/app_look.dart';
import 'package:lockin_z/ui/core/readable_color.dart';
import 'package:lockin_z/ui/core/themes/app_theme.dart';
import 'package:lockin_z/ui/look/widgets/look_screen.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('starts as the app always was: lilac, blush and white', () {
    final theme = AppTheme.of(const AppLook(), Brightness.light);

    expect(theme, same(AppTheme.light));
    expect(theme.colorScheme.primary, const Color(0xFF6E4F80));
    expect(theme.colorScheme.surface, const Color(0xFFFFFFFF));
    expect(theme.extension<CoverColors>(), CoverColors.lilacAndBlush);
  });

  test('every color offered reads well, light and dark', () {
    for (final color in [null, ...lookColors.keys, 0xFFFFEB3B, 0xFF111111]) {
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
        ]) {
          expect(
            contrastOf(text, background),
            greaterThanOrEqualTo(4.5),
            reason: what,
          );
        }
        if (brightness == Brightness.light) {
          expect(colors.surface, const Color(0xFFFFFFFF), reason: what);
        }
        final covers = AppTheme.of(look, brightness).extension<CoverColors>()!;
        for (final (from, to) in covers.pairs) {
          expect(contrastOf(covers.ink, from), greaterThan(4.5), reason: what);
          expect(contrastOf(covers.ink, to), greaterThan(4.5), reason: what);
        }
      }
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
