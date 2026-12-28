import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/library.dart';
import '../../core/color_labels.dart';
import '../../core/even.dart';
import '../../core/menu_label.dart';
import '../../core/readable_color.dart';
import 'select_mark.dart';

/// One folder in the grid: its color, name, and what's in it.
class FolderCard extends StatelessWidget {
  const FolderCard({
    super.key,
    required this.folder,
    required this.notebookCount,
    required this.folderCount,
    required this.onOpen,
    required this.onRename,
    required this.onColor,
    required this.onMove,
    required this.onDelete,
    this.onSelect,
    this.canDrag = false,
    this.isUnderDrag = false,
    this.selecting = false,
    this.selected = false,
  });

  /// Picks it, to act on it with others; or lets it go while picking.
  final VoidCallback? onSelect;

  /// Whether holding it drags it, rather than only picking it.
  final bool canDrag;

  /// Whether cards are being dragged over it, to go in it.
  final bool isUnderDrag;

  /// Whether cards are being picked: a tap then picks this one or lets it
  /// go, as [onOpen] is told to, and its menu is off.
  final bool selecting;
  final bool selected;

  final Folder folder;
  final int notebookCount;
  final int folderCount;
  final VoidCallback onOpen;
  final VoidCallback onRename;
  final VoidCallback onColor;
  final VoidCallback onMove;
  final VoidCallback onDelete;

  /// A folder's icon in its [color]: a deeper shade, or in the dark look the
  /// color itself, so it stands out from the soft fill behind it.
  static Color iconColor(BuildContext context, Color color) =>
      Theme.of(context).brightness == Brightness.dark
      ? color
      : Color.lerp(color, textInk, 0.45)!;

  /// What's behind the icon of a folder in [color], stronger with something
  /// held over it: soft, and nearly plain gray in the dark look.
  static Color fill(BuildContext context, Color color, {bool strong = false}) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return color.withValues(
      alpha: strong ? (isDark ? 0.35 : 0.6) : (isDark ? 0.14 : 0.35),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = Color(folder.shownColor);
    return Card(
      clipBehavior: Clip.antiAlias,
      shape: selectedCardShape(context, selected: selected || isUnderDrag),
      child: InkWell(
        onTap: onOpen,
        onLongPress: canDrag ? null : onSelect,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: ColoredBox(
                color: fill(context, color, strong: isUnderDrag),
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    Center(
                      child: Icon(
                        isUnderDrag
                            ? LucideIcons.folderOpen
                            : LucideIcons.folder,
                        size: 64,
                        color: iconColor(context, color),
                        fill: 1,
                      ),
                    ),
                    if (selecting)
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Semantics(
                          label: selected ? 'Picked' : 'Not picked',
                          child: SelectMark(selected: selected),
                        ),
                      ),
                  ],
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
                          folder.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall,
                        ),
                        Text(
                          _contents(),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PopupMenuButton<_FolderAction>(
                    tooltip: 'Folder options',
                    enabled: !selecting,
                    onSelected: (action) => switch (action) {
                      _FolderAction.select => onSelect?.call(),
                      _FolderAction.rename => onRename(),
                      _FolderAction.color => onColor(),
                      _FolderAction.move => onMove(),
                      _FolderAction.delete => onDelete(),
                    },
                    itemBuilder: (context) => [
                      if (onSelect != null)
                        const PopupMenuItem(
                          value: _FolderAction.select,
                          child: MenuLabel(LucideIcons.circleCheck, 'Select'),
                        ),
                      const PopupMenuItem(
                        value: _FolderAction.rename,
                        child: MenuLabel(LucideIcons.pencil, 'Rename'),
                      ),
                      const PopupMenuItem(
                        value: _FolderAction.color,
                        child: MenuLabel(LucideIcons.palette, 'Color'),
                      ),
                      const PopupMenuItem(
                        value: _FolderAction.move,
                        child: MenuLabel(LucideIcons.folderInput, 'Move to'),
                      ),
                      const PopupMenuItem(
                        value: _FolderAction.delete,
                        child: MenuLabel(LucideIcons.trash2, 'Delete folder'),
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

  String _contents() {
    String count(int n, String one) => n == 1 ? '1 $one' : '$n ${one}s';
    if (notebookCount == 0 && folderCount == 0) return 'Empty';
    return [
      if (notebookCount > 0) count(notebookCount, 'notebook'),
      if (folderCount > 0) count(folderCount, 'folder'),
    ].join(', ');
  }
}

enum _FolderAction { select, rename, color, move, delete }

/// Asks for one of [choices], [Folder.colors] by default. Returns null if
/// the user cancels.
Future<int?> pickFolderColor(
  BuildContext context, {
  required int current,
  String title = 'Folder color',
  List<int> choices = Folder.colors,
}) {
  return showDialog<int>(
    context: context,
    builder: (context) {
      final colors = Theme.of(context).colorScheme;
      return AlertDialog(
        title: Text(title),
        content: EvenWrap(
          spacing: 12,
          runSpacing: 12,
          children: [
            for (final color in choices)
              Semantics(
                button: true,
                selected: color == current,
                label: colorName(color),
                child: InkResponse(
                  onTap: () => Navigator.pop(context, color),
                  child: Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: Color(color),
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: color == current
                            ? colors.primary
                            : colors.outlineVariant,
                        width: color == current ? 3 : 1,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
        ],
      );
    },
  );
}

/// Where something is moved to: a folder, or the home screen.
sealed class MoveTarget {
  const MoveTarget();

  /// Folder [folderId], or the home screen for null.
  static MoveTarget of(String? folderId) =>
      folderId == null ? const MoveHome() : MoveIntoFolder(folderId);

  /// The folder, or null for the home screen.
  String? get folderId => switch (this) {
    MoveHome() => null,
    MoveIntoFolder(:final folderId) => folderId,
  };
}

class MoveHome extends MoveTarget {
  const MoveHome();
}

class MoveIntoFolder extends MoveTarget {
  const MoveIntoFolder(this.folderId);

  @override
  final String folderId;
}

/// Asks where to move what's now in [from], or in different places for
/// null. A folder can't go inside itself, so the folders [moving] and the
/// folders in them are left out. Returns null if the user cancels.
Future<MoveTarget?> pickMoveTarget(
  BuildContext context, {
  required Library library,
  required MoveTarget? from,
  Set<String> moving = const {},
}) {
  final entries = <(Folder, int)>[];
  void addIn(String? parentId, int depth) {
    for (final folder in library.foldersIn(parentId)) {
      if (moving.contains(folder.id)) continue;
      entries.add((folder, depth));
      addIn(folder.id, depth + 1);
    }
  }

  addIn(null, 0);
  return showDialog<MoveTarget>(
    context: context,
    builder: (context) {
      final theme = Theme.of(context);
      return SimpleDialog(
        title: const Text('Move to'),
        children: [
          _MoveOption(
            icon: LucideIcons.house,
            label: 'Home',
            here: from is MoveHome,
            onTap: () => Navigator.pop(context, const MoveHome()),
          ),
          for (final (folder, depth) in entries)
            Padding(
              padding: EdgeInsets.only(left: 20.0 * (depth + 1)),
              child: _MoveOption(
                icon: LucideIcons.folder,
                iconColor: Color(folder.shownColor),
                label: folder.name,
                here: from?.folderId == folder.id,
                onTap: () => Navigator.pop(context, MoveIntoFolder(folder.id)),
              ),
            ),
          if (entries.isEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 8, 24, 8),
              child: Text(
                'Make a folder with the + button first.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ),
        ],
      );
    },
  );
}

class _MoveOption extends StatelessWidget {
  const _MoveOption({
    required this.icon,
    required this.label,
    required this.here,
    required this.onTap,
    this.iconColor,
  });

  final IconData icon;
  final Color? iconColor;
  final String label;

  /// Whether it's where the thing is now, so moving there does nothing.
  final bool here;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon, color: iconColor),
      title: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: here ? const Text("It's here now") : null,
      enabled: !here,
      onTap: onTap,
    );
  }
}

/// Asks before deleting the folder called [name], saying what happens to
/// what's in it. Returns true to delete.
Future<bool> confirmDeleteFolder(
  BuildContext context, {
  required String name,
  required String movesTo,
}) async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Delete folder?'),
      content: Text(
        'The folder "$name" will be deleted. The notebooks and folders in '
        "it won't be: they move to $movesTo.",
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Delete folder'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}

/// Asks before deleting [folders] folders, and [notebooks] notebooks with
/// them, saying what happens to what's in the folders. Returns true to
/// delete.
Future<bool> confirmDeleteFolders(
  BuildContext context, {
  required int folders,
  required int notebooks,
  required String movesTo,
}) async {
  String count(int n, String one) => n == 1 ? '1 $one' : '$n ${one}s';
  final what = [
    count(folders, 'folder'),
    if (notebooks > 0) count(notebooks, 'notebook'),
  ].join(' and ');
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text('Delete $what?'),
      content: Text(
        [
          if (notebooks > 0)
            notebooks == 1
                ? 'The notebook goes to Recently deleted.'
                : 'The notebooks go to Recently deleted.',
          folders == 1
              ? "The folder will be deleted, but what's in it won't be: it "
                    'moves to $movesTo.'
              : "The folders will be deleted, but what's in them won't be: "
                    'it moves to $movesTo.',
        ].join(' '),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Delete'),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
