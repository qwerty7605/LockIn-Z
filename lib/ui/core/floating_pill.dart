import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// A small rounded label that floats over the pages, such as the page number.
class FloatingPill extends StatelessWidget {
  const FloatingPill({
    super.key,
    this.icon,
    required this.text,
    required this.spoken,
    this.opensMenu = false,
    this.standsOut = false,
  });

  /// Around one that can be tapped, which is as high as a finger needs then.
  static const touchArea = EdgeInsets.only(left: 8, top: 12, bottom: 12);

  /// Before [text], about as tall as it.
  final Widget? icon;
  final String text;

  /// What a screen reader says.
  final String spoken;

  /// Whether a tap on it opens a menu, which an arrow after [text] shows.
  final bool opensMenu;

  /// Whether it's dark in the light look and the other way around, to be read
  /// at a glance over what's on a page.
  final bool standsOut;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final ThemeData(colorScheme: colors) = theme;
    return Semantics(
      container: true,
      label: spoken,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: standsOut
              ? colors.inverseSurface
              : colors.surfaceContainerHigh.withValues(alpha: 0.9),
          shape: const StadiumBorder(),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon case final icon?) ...[icon, const SizedBox(width: 6)],
              Text(
                text,
                style: theme.textTheme.labelMedium?.copyWith(
                  color: standsOut ? colors.onInverseSurface : null,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
              if (opensMenu) ...[
                const SizedBox(width: 4),
                Icon(
                  LucideIcons.chevronDown,
                  size: 14,
                  color: colors.onSurfaceVariant,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
