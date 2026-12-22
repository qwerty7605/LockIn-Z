import 'package:material_ui/material_ui.dart';

/// A small rounded label that floats over the pages, such as the page number.
class FloatingPill extends StatelessWidget {
  const FloatingPill({
    super.key,
    this.icon,
    required this.text,
    required this.spoken,
  });

  /// Before [text], about as tall as it.
  final Widget? icon;
  final String text;

  /// What a screen reader says.
  final String spoken;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      container: true,
      label: spoken,
      excludeSemantics: true,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: theme.colorScheme.surfaceContainerHigh.withValues(alpha: 0.9),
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
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
