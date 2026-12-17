import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/notebook.dart';
import '../../core/menu_label.dart';

/// One notebook in the grid: a cover, the name, and when it was last edited.
class NotebookCard extends StatelessWidget {
  const NotebookCard({
    super.key,
    required this.notebook,
    required this.onShare,
    required this.onRename,
    required this.onDelete,
    this.onOpen,
  });

  final Notebook notebook;

  /// Shares the notebook as a file. Gets where the card is, for the share
  /// sheet to point at on tablets.
  final ValueChanged<Rect> onShare;
  final VoidCallback onRename;
  final VoidCallback onDelete;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final edited = MaterialLocalizations.of(context)
        .formatShortDate(notebook.updatedAt.toLocal());

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ColoredBox(
                color: colors.primaryContainer,
                child: Center(
                  child: Icon(
                    LucideIcons.notebook,
                    size: 48,
                    color: colors.onPrimaryContainer,
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 4, 0, 4),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          notebook.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          'Edited $edited',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: colors.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<_CardAction>(
                    tooltip: 'More options',
                    onSelected: (action) {
                      switch (action) {
                        case _CardAction.share:
                          final card = context.findRenderObject()! as RenderBox;
                          onShare(card.localToGlobal(Offset.zero) & card.size);
                        case _CardAction.rename:
                          onRename();
                        case _CardAction.delete:
                          onDelete();
                      }
                    },
                    itemBuilder: (context) => const [
                      PopupMenuItem(
                        value: _CardAction.share,
                        child: MenuLabel(LucideIcons.share2, 'Share'),
                      ),
                      PopupMenuItem(
                        value: _CardAction.rename,
                        child: MenuLabel(LucideIcons.pencil, 'Rename'),
                      ),
                      PopupMenuItem(
                        value: _CardAction.delete,
                        child: MenuLabel(LucideIcons.trash2, 'Delete'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

enum _CardAction { share, rename, delete }
