import 'dart:io';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/library.dart';
import '../../../domain/models/notebook.dart';
import '../../core/menu_label.dart';
import '../../core/placed_picture.dart';
import '../../core/readable_color.dart';
import '../../core/themes/app_theme.dart';
import 'label_widgets.dart';
import 'select_mark.dart';

/// One notebook in the grid: a cover, the name, and when it was last edited.
class NotebookCard extends StatelessWidget {
  const NotebookCard({
    super.key,
    required this.notebook,
    required this.onShare,
    required this.onRename,
    required this.onDelete,
    this.onMove,
    this.onPin,
    this.pinned = false,
    this.onOpen,
    this.onLabels,
    this.onCover,
    this.labels = const [],
    this.cover = const CoverLook(),
    this.coverPicturePath,
    this.onSelect,
    this.canDrag = false,
    this.selecting = false,
    this.selected = false,
  });

  /// Picks it, to act on it with others; or lets it go while picking.
  final VoidCallback? onSelect;

  /// Whether holding it drags it, rather than only picking it.
  final bool canDrag;

  /// Whether cards are being picked: a tap then picks this one or lets it
  /// go, as [onOpen] is told to, and its menu is off.
  final bool selecting;
  final bool selected;

  /// Opens the labels to pick from.
  final VoidCallback? onLabels;

  /// Opens the cover's colors and picture.
  final VoidCallback? onCover;
  final List<NotebookLabel> labels;
  final CoverLook cover;

  /// Where the cover's picture is kept, once known.
  final String? coverPicturePath;

  final Notebook notebook;

  /// Shares the notebook as a file. Gets where the card is, for the share
  /// sheet to point at on tablets.
  final ValueChanged<Rect> onShare;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  /// Moves it to another folder.
  final VoidCallback? onMove;

  /// Pins it to the top of its folder, or unpins it.
  final VoidCallback? onPin;
  final bool pinned;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final edited = _editedText(context, notebook.updatedAt.toLocal());

    return Card(
      clipBehavior: Clip.antiAlias,
      shape: selectedCardShape(context, selected: selected),
      child: InkWell(
        onTap: onOpen,
        onLongPress: canDrag ? null : onSelect,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Stack(
                fit: StackFit.expand,
                children: [
                  NotebookCover(
                    notebook: notebook,
                    look: cover,
                    picturePath: coverPicturePath,
                  ),
                  if (labels.isNotEmpty)
                    Positioned(
                      left: 22,
                      right: 8,
                      bottom: 8,
                      child: Wrap(
                        spacing: 4,
                        runSpacing: 4,
                        children: [
                          for (final label in labels.take(3))
                            LabelChip(label: label),
                        ],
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
                  if (pinned)
                    Positioned(
                      top: 8,
                      right: 8,
                      child: Tooltip(
                        message: 'Pinned',
                        child: CircleAvatar(
                          radius: 14,
                          backgroundColor: colors.surface.withValues(
                            alpha: 0.85,
                          ),
                          child: Icon(
                            LucideIcons.pin,
                            size: 16,
                            color: colors.primary,
                          ),
                        ),
                      ),
                    ),
                ],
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
                          edited,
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
                    enabled: !selecting,
                    onSelected: (action) {
                      switch (action) {
                        case _CardAction.select:
                          onSelect?.call();
                        case _CardAction.share:
                          final card = context.findRenderObject()! as RenderBox;
                          onShare(card.localToGlobal(Offset.zero) & card.size);
                        case _CardAction.rename:
                          onRename();
                        case _CardAction.move:
                          onMove?.call();
                        case _CardAction.pin:
                          onPin?.call();
                        case _CardAction.labels:
                          onLabels?.call();
                        case _CardAction.cover:
                          onCover?.call();
                        case _CardAction.delete:
                          onDelete();
                      }
                    },
                    itemBuilder: (context) => [
                      if (onSelect != null)
                        const PopupMenuItem(
                          value: _CardAction.select,
                          child: MenuLabel(LucideIcons.circleCheck, 'Select'),
                        ),
                      const PopupMenuItem(
                        value: _CardAction.share,
                        child: MenuLabel(LucideIcons.share2, 'Share'),
                      ),
                      const PopupMenuItem(
                        value: _CardAction.rename,
                        child: MenuLabel(LucideIcons.pencil, 'Rename'),
                      ),
                      if (onMove != null)
                        const PopupMenuItem(
                          value: _CardAction.move,
                          child: MenuLabel(LucideIcons.folderInput, 'Move to'),
                        ),
                      if (onPin != null)
                        PopupMenuItem(
                          value: _CardAction.pin,
                          child: pinned
                              ? const MenuLabel(LucideIcons.pinOff, 'Unpin')
                              : const MenuLabel(LucideIcons.pin, 'Pin to top'),
                        ),
                      if (onLabels != null)
                        const PopupMenuItem(
                          value: _CardAction.labels,
                          child: MenuLabel(LucideIcons.tag, 'Labels'),
                        ),
                      if (onCover != null)
                        const PopupMenuItem(
                          value: _CardAction.cover,
                          child: MenuLabel(LucideIcons.image, 'Change cover'),
                        ),
                      const PopupMenuItem(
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

/// When a notebook was last edited, short enough for a card on a phone: the
/// year only when it isn't this one.
String _editedText(BuildContext context, DateTime edited) {
  final now = DateTime.now();
  if (DateUtils.isSameDay(edited, now)) return 'Edited today';
  final localizations = MaterialLocalizations.of(context);
  return edited.year == now.year
      ? 'Edited ${localizations.formatShortMonthDay(edited)}'
      : 'Edited ${localizations.formatShortDate(edited)}';
}

enum _CardAction { select, share, rename, move, pin, labels, cover, delete }

/// A notebook's cover: its own color or picture, or a gradient of the app's
/// colors, picked by the notebook so neighbors differ. It has a spine and
/// the title's first letter.
class NotebookCover extends StatelessWidget {
  const NotebookCover({
    super.key,
    required this.notebook,
    this.look = const CoverLook(),
    this.picturePath,
  });

  final Notebook notebook;
  final CoverLook look;

  /// Where [look]'s picture is kept, once known.
  final String? picturePath;

  /// About how wide and high covers are. How many cards fit side by side,
  /// and how big the words under them are, make a small difference.
  static const shape = Size(15, 16);

  @override
  Widget build(BuildContext context) {
    final covers = CoverColors.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final (from, to) = switch (look.color) {
      final color? => (
        Color(color),
        Color.lerp(Color(color), Colors.white, 0.35)!,
      ),
      null =>
        covers.pairs[notebook.id.codeUnits.fold(0, (a, b) => a + b) %
            covers.pairs.length],
    };
    final ink = look.color == null ? covers.ink : textOn(from);
    final picture = look.pictureId == null ? null : picturePath;
    final title = notebook.title.trim();
    final letter = title.isEmpty ? '' : title.characters.first.toUpperCase();
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [from, to],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (picture != null)
            PlacedPicture(image: FileImage(File(picture)), place: look.place),
          // The spine.
          Positioned(
            left: 0,
            top: 0,
            bottom: 0,
            width: 14,
            child: ColoredBox(color: Colors.black.withValues(alpha: 0.1)),
          ),
          Positioned(
            left: 18,
            top: 0,
            bottom: 0,
            width: 2,
            child: ColoredBox(
              color: Colors.white.withValues(alpha: isDark ? 0.2 : 0.5),
            ),
          ),
          if (picture == null)
            Center(
              child: ExcludeSemantics(
                child: Text(
                  letter,
                  style: TextStyle(
                    fontSize: 56,
                    fontWeight: FontWeight.w300,
                    color: ink.withValues(alpha: 0.85),
                  ),
                ),
              ),
            ),
          if (picture == null)
            Positioned(
              right: 12,
              bottom: 10,
              child: Icon(
                LucideIcons.sparkles,
                size: 18,
                color: Colors.white.withValues(alpha: isDark ? 0.5 : 0.8),
              ),
            ),
        ],
      ),
    );
  }
}
