import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

/// What a menu item shows: its icon before its name, and a check at the end
/// of the line while [checked]. Leave [checked] out for items that aren't
/// switches.
class MenuLabel extends StatelessWidget {
  const MenuLabel(this.icon, this.text, {super.key, this.checked});

  final IconData icon;
  final String text;
  final bool? checked;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      checked: checked,
      child: Row(
        children: [
          Icon(icon, size: 22),
          const SizedBox(width: 16),
          Expanded(child: Text(text)),
          if (checked ?? false) ...[
            const SizedBox(width: 12),
            const Icon(LucideIcons.check, size: 20),
          ],
        ],
      ),
    );
  }
}
