import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// Offers to paste what was copied from a page, floating over the pages
/// where the selection bar shows while something is selected.
class PasteBar extends StatelessWidget {
  const PasteBar({super.key, required this.onPaste, required this.onClose});

  final VoidCallback onPaste;

  /// Puts what was copied away.
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Material(
      elevation: 3,
      color: colors.surfaceContainer,
      borderRadius: BorderRadius.circular(28),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextButton.icon(
              onPressed: onPaste,
              style: TextButton.styleFrom(foregroundColor: colors.onSurface),
              icon: const Icon(LucideIcons.clipboardPaste),
              label: const Text('Paste'),
            ),
            IconButton(
              tooltip: "Don't paste",
              icon: const Icon(LucideIcons.x),
              onPressed: onClose,
            ),
          ],
        ),
      ),
    );
  }
}
