import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import 'unsaved_form.dart';

/// The buttons under a form in a sheet, a `FormSheet`: Cancel and Save, and
/// Delete at the other side for what's there already. With big words they take
/// more lines. Cancel closes it as Back does, so an [UnsavedForm] asks first.
class FormButtons extends StatelessWidget {
  const FormButtons({
    super.key,
    required this.onSave,
    this.saveLabel = 'Save',
    this.saveIcon,
    this.onDelete,
  });

  /// Null while it can't be saved.
  final VoidCallback? onSave;
  final String saveLabel;
  final IconData? saveIcon;

  /// Null for something new.
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => OverflowBar(
    alignment: onDelete == null
        ? MainAxisAlignment.end
        : MainAxisAlignment.spaceBetween,
    overflowAlignment: OverflowBarAlignment.end,
    // Save stays the first of them.
    overflowDirection: VerticalDirection.up,
    spacing: 8,
    children: [
      if (onDelete != null)
        Transform.translate(
          // Its icon starts where the fields do: it has no frame, so the room
          // around it isn't seen.
          offset: const Offset(-12, 0),
          child: TextButton.icon(
            onPressed: onDelete,
            icon: const Icon(LucideIcons.trash2),
            label: const Text('Delete'),
          ),
        ),
      OverflowBar(
        overflowAlignment: OverflowBarAlignment.end,
        overflowDirection: VerticalDirection.up,
        spacing: 8,
        children: [
          TextButton(
            onPressed: () => Navigator.maybePop(context),
            child: const Text('Cancel'),
          ),
          FilledButton.icon(
            onPressed: onSave,
            icon: saveIcon == null ? null : Icon(saveIcon),
            label: Text(saveLabel),
          ),
        ],
      ),
    ],
  );
}
