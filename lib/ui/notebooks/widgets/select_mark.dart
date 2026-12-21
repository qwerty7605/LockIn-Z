import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// The round mark on a card while cards are being picked: empty, or ticked
/// when it's picked.
class SelectMark extends StatelessWidget {
  const SelectMark({super.key, required this.selected});

  final bool selected;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      width: 28,
      height: 28,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: selected
            ? colors.primary
            : colors.surface.withValues(alpha: 0.9),
        border: Border.all(
          color: selected ? colors.primary : colors.outline,
          width: 2,
        ),
      ),
      child: selected
          ? Icon(LucideIcons.check, size: 18, color: colors.onPrimary)
          : null,
    );
  }
}

/// The shape of a card, outlined in the theme's color when it's picked.
ShapeBorder? selectedCardShape(BuildContext context, {required bool selected}) {
  if (!selected) return null;
  return RoundedRectangleBorder(
    borderRadius: const BorderRadius.all(Radius.circular(20)),
    side: BorderSide(color: Theme.of(context).colorScheme.primary, width: 3),
  );
}
