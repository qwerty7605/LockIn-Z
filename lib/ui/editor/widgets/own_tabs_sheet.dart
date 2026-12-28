import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/page_paper.dart';
import '../../core/even.dart';
import '../../core/layout/window_size.dart';
import '../view_models/editor_view_model.dart';

/// Lists a binder planner's tabs of the user's own, to add, rename,
/// recolor and delete them.
Future<void> showOwnTabsSheet(
  BuildContext context,
  EditorViewModel viewModel,
) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (context) => ListenableBuilder(
    listenable: viewModel,
    builder: (context, _) => _OwnTabs(viewModel: viewModel),
  ),
);

class _OwnTabs extends StatelessWidget {
  const _OwnTabs({required this.viewModel});

  final EditorViewModel viewModel;

  Future<void> _add(BuildContext context) async {
    final picked = await showDialog<({String name, int color})>(
      context: context,
      builder: (context) => const _TabDialog(),
    );
    if (picked != null) viewModel.addPlannerTab(picked.name, picked.color);
  }

  Future<void> _edit(BuildContext context, PlannerTab tab) async {
    final picked = await showDialog<({String name, int color})>(
      context: context,
      builder: (context) => _TabDialog(tab: tab),
    );
    if (picked != null) {
      viewModel.changePlannerTab(
        tab.copyWith(name: picked.name, color: picked.color),
      );
    }
  }

  Future<void> _delete(BuildContext context, PlannerTab tab) async {
    final pages = viewModel.sectionPageCount(tab.id);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete the tab "${tab.name}"?'),
        content: Text(
          pages == 0
              ? 'It has no pages yet.'
              : "Its ${_pages(pages)} and everything on them will be "
                    "deleted. This can't be undone.",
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
    if (confirmed ?? false) viewModel.deletePlannerTab(tab.id);
  }

  static String _pages(int count) => count == 1 ? '1 page' : '$count pages';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tabs = viewModel.plannerOwnTabs;
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 0, 24, 16 + coveredBottom(context)),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Your tabs', style: theme.textTheme.titleLarge),
            const SizedBox(height: 4),
            Text(
              'Tabs of your own, such as Thesis or Org, go after Year, To-do, '
              'Stickers and Notes. Each has pages of its own: tap it, then a '
              'paper. Up to ${PlannerTab.most}.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            if (tabs.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(
                  'No tabs of your own yet.',
                  style: theme.textTheme.bodyMedium,
                ),
              ),
            for (final tab in tabs)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Container(
                  width: 24,
                  height: 24,
                  decoration: BoxDecoration(
                    color: Color(tab.color),
                    shape: BoxShape.circle,
                  ),
                ),
                title: Text(tab.name),
                subtitle: Text(switch (viewModel.sectionPageCount(tab.id)) {
                  0 => 'No pages yet',
                  final count => _pages(count),
                }),
                onTap: () => _edit(context, tab),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'Change ${tab.name}',
                      onPressed: () => _edit(context, tab),
                      icon: const Icon(LucideIcons.pencil),
                    ),
                    IconButton(
                      tooltip: 'Delete ${tab.name}',
                      onPressed: () => _delete(context, tab),
                      icon: const Icon(LucideIcons.trash2),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 12),
            Align(
              alignment: Alignment.centerLeft,
              child: FilledButton.tonalIcon(
                onPressed: tabs.length < PlannerTab.most
                    ? () => _add(context)
                    : null,
                icon: const Icon(LucideIcons.plus),
                label: const Text('Add a tab'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Asks for a tab's name and color: [tab]'s, or a new one's.
class _TabDialog extends StatefulWidget {
  const _TabDialog({this.tab});

  final PlannerTab? tab;

  @override
  State<_TabDialog> createState() => _TabDialogState();
}

class _TabDialogState extends State<_TabDialog> {
  late final _name = TextEditingController(text: widget.tab?.name ?? '');
  late int _color = widget.tab?.color ?? PlannerTemplate.accents[2];

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return AlertDialog(
      title: Text(widget.tab == null ? 'New tab' : 'Change tab'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            controller: _name,
            autofocus: widget.tab == null,
            maxLength: PlannerTab.longestName,
            textCapitalization: TextCapitalization.sentences,
            decoration: const InputDecoration(
              labelText: 'Name',
              hintText: 'Thesis, Org, Recipes…',
            ),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          EvenWrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              for (final color in PlannerTemplate.accents)
                Semantics(
                  button: true,
                  selected: color == _color,
                  label: 'Tab color',
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => setState(() => _color = color),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Color(color),
                        shape: BoxShape.circle,
                        border: color == _color
                            ? Border.all(color: colors.onSurface, width: 3)
                            : null,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: _name.text.trim().isEmpty
              ? null
              : () => Navigator.pop(context, (
                  name: _name.text.trim(),
                  color: _color,
                )),
          child: const Text('Save'),
        ),
      ],
    );
  }
}
