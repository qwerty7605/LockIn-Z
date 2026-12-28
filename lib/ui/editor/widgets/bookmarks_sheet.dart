import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../view_models/editor_view_model.dart';

/// Opens the notebook's bookmarks: a button that bookmarks the page being
/// viewed, or takes its bookmark away, and the bookmarked pages, to go to
/// one with a tap, rename it or take its bookmark away.
Future<void> showBookmarksSheet(
  BuildContext context,
  EditorViewModel viewModel, {
  required ValueChanged<int> goTo,
  required VoidCallback onMakeContents,
}) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  // The sheet is outside the editor's provider, so it listens to the view
  // model directly.
  builder: (context) => ListenableBuilder(
    listenable: viewModel,
    builder: (context, _) => _Bookmarks(
      viewModel: viewModel,
      goTo: goTo,
      onMakeContents: onMakeContents,
    ),
  ),
);

/// Asks for a bookmark's name, starting from [name]. Null if cancelled.
Future<String?> askBookmarkName(BuildContext context, String name) =>
    showDialog<String>(
      context: context,
      builder: (context) => _NameDialog(name: name),
    );

class _Bookmarks extends StatelessWidget {
  const _Bookmarks({
    required this.viewModel,
    required this.goTo,
    required this.onMakeContents,
  });

  final EditorViewModel viewModel;
  final ValueChanged<int> goTo;
  final VoidCallback onMakeContents;

  Future<void> _rename(BuildContext context, int index) async {
    final name = await askBookmarkName(
      context,
      viewModel.bookmarkOf(index) ?? '',
    );
    if (name != null) viewModel.setBookmark(index, name);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final current = viewModel.currentPage;
    final marked = viewModel.bookmarkOf(current) != null;
    final bookmarks = viewModel.bookmarks;
    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text('Bookmarks', style: theme.textTheme.titleLarge),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Align(
                alignment: Alignment.centerLeft,
                child: marked
                    ? OutlinedButton.icon(
                        icon: const Icon(LucideIcons.bookmarkMinus),
                        label: Text('Remove bookmark from page ${current + 1}'),
                        onPressed: () => viewModel.setBookmark(current, null),
                      )
                    : FilledButton.icon(
                        icon: const Icon(LucideIcons.bookmarkPlus),
                        label: Text('Bookmark page ${current + 1}'),
                        onPressed: () => viewModel.setBookmark(current, ''),
                      ),
              ),
            ),
            if (bookmarks.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    icon: const Icon(LucideIcons.tableOfContents),
                    label: const Text('List them on a contents page'),
                    onPressed: () {
                      Navigator.of(context).pop();
                      onMakeContents();
                    },
                  ),
                ),
              ),
            const SizedBox(height: 8),
            if (bookmarks.isEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
                child: Text(
                  'No bookmarks yet. Bookmark the pages you go back to, and '
                  'find them here.',
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
              )
            else
              Flexible(
                child: ListView(
                  shrinkWrap: true,
                  padding: const EdgeInsets.only(bottom: 16),
                  children: [
                    for (final (:index, :name) in bookmarks)
                      ListTile(
                        contentPadding: const EdgeInsets.only(
                          left: 24,
                          right: 8,
                        ),
                        leading: Icon(
                          LucideIcons.bookmark,
                          color: theme.colorScheme.primary,
                        ),
                        title: Text(name),
                        subtitle: Text('Page ${index + 1}'),
                        // The page being viewed is marked by a tint, its
                        // words staying dark.
                        selected: index == current,
                        selectedColor: theme.colorScheme.onSurface,
                        selectedTileColor:
                            theme.colorScheme.surfaceContainerHighest,
                        onTap: () {
                          Navigator.of(context).pop();
                          goTo(index);
                        },
                        trailing: PopupMenuButton<bool>(
                          tooltip: 'Bookmark options',
                          onSelected: (rename) => rename
                              ? _rename(context, index)
                              : viewModel.setBookmark(index, null),
                          itemBuilder: (context) => const [
                            PopupMenuItem(value: true, child: Text('Rename')),
                            PopupMenuItem(
                              value: false,
                              child: Text('Remove bookmark'),
                            ),
                          ],
                        ),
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

class _NameDialog extends StatefulWidget {
  const _NameDialog({required this.name});

  final String name;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _name = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Bookmark name'),
    content: TextField(
      controller: _name,
      autofocus: true,
      maxLength: EditorViewModel.maxBookmarkLength,
      decoration: const InputDecoration(
        hintText: 'Like "Chapter 3" or "Exam notes"',
      ),
      onSubmitted: (name) => Navigator.of(context).pop(name),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: () => Navigator.of(context).pop(_name.text),
        child: const Text('Save'),
      ),
    ],
  );
}
