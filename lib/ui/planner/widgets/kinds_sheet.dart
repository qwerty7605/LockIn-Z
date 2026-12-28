import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/plan_item.dart';
import '../../core/color_choice.dart';
import '../../core/layout/window_size.dart';
import '../view_models/planner_view_model.dart';

/// Opens the list of kinds of entry, to rename, recolor, hide, reorder,
/// add or delete them.
Future<void> showKindsSheet(BuildContext context, PlannerViewModel viewModel) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => ListenableBuilder(
        listenable: viewModel,
        builder: (context, _) => _KindsList(viewModel: viewModel),
      ),
    );

class _KindsList extends StatelessWidget {
  const _KindsList({required this.viewModel});

  final PlannerViewModel viewModel;

  Future<void> _edit(BuildContext context, PlanKind? kind) async {
    final edit = await showDialog<_KindEdit>(
      context: context,
      builder: (context) => _KindDialog(kind: kind),
    );
    switch (edit) {
      case _SaveKind(:final kind):
        await viewModel.saveKind(kind);
      case _DeleteKind() when kind != null:
        await viewModel.deleteKind(kind.id);
      case _DeleteKind() || null:
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final kinds = viewModel.kinds;
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.75,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, scroll) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 16, 4),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Kinds and colors',
                    style: theme.textTheme.titleLarge,
                  ),
                ),
                TextButton.icon(
                  onPressed: kinds.length < PlanKind.maxKinds
                      ? () => _edit(context, null)
                      : null,
                  icon: const Icon(LucideIcons.plus),
                  label: const Text('New kind'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
            child: Text(
              'Tap one to rename it or change what it does. Hidden kinds '
              "aren't offered for new entries. Drag to reorder.",
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: ReorderableListView.builder(
              scrollController: scroll,
              buildDefaultDragHandles: false,
              padding: EdgeInsets.fromLTRB(
                8,
                0,
                8,
                24 + coveredBottom(context),
              ),
              itemCount: kinds.length,
              onReorderItem: viewModel.moveKind,
              itemBuilder: (context, index) {
                final kind = kinds[index];
                final what = [
                  if (kind.canBeDone) 'Ticked off when done',
                  if (kind.isDeadline) 'Counted down to',
                  if (kind.isDayOff) "No class while it's on",
                  if (kind.stopsOnDaysOff) "Off when there's no class",
                  if (kind.hidden) 'Hidden',
                ];
                return ListTile(
                  key: ValueKey(kind.id),
                  leading: ColorDot(
                    color: kind.color,
                    size: 28,
                    onTap: () async {
                      final color = await showColorChoice(
                        context,
                        initial: kind.color,
                        title: kind.label,
                      );
                      if (color != null) {
                        await viewModel.saveKind(kind.copyWith(color: color));
                      }
                    },
                  ),
                  title: Text(
                    kind.label,
                    style: kind.hidden
                        ? TextStyle(color: theme.colorScheme.onSurfaceVariant)
                        : null,
                  ),
                  subtitle: what.isEmpty ? null : Text(what.join(' · ')),
                  onTap: () => _edit(context, kind),
                  trailing: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      IconButton(
                        tooltip: kind.hidden
                            ? 'Show ${kind.label}'
                            : 'Hide ${kind.label}',
                        onPressed: () => viewModel.saveKind(
                          kind.copyWith(hidden: !kind.hidden),
                        ),
                        icon: Icon(
                          kind.hidden ? LucideIcons.eyeOff : LucideIcons.eye,
                        ),
                      ),
                      ReorderableDragStartListener(
                        index: index,
                        child: const Padding(
                          padding: EdgeInsets.all(8),
                          child: Icon(LucideIcons.gripVertical),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

sealed class _KindEdit {
  const _KindEdit();
}

class _SaveKind extends _KindEdit {
  const _SaveKind(this.kind);

  final PlanKind kind;
}

class _DeleteKind extends _KindEdit {
  const _DeleteKind();
}

/// The name, color and behavior of [kind], or of a new kind.
class _KindDialog extends StatefulWidget {
  const _KindDialog({required this.kind});

  final PlanKind? kind;

  @override
  State<_KindDialog> createState() => _KindDialogState();
}

class _KindDialogState extends State<_KindDialog> {
  late final _name = TextEditingController(text: widget.kind?.label ?? '');
  late int _color = widget.kind?.color ?? choiceColors[5];
  late bool _canBeDone = widget.kind?.canBeDone ?? false;
  late bool _isDeadline = widget.kind?.isDeadline ?? false;
  late bool _isDayOff = widget.kind?.isDayOff ?? false;
  late bool _stopsOnDaysOff = widget.kind?.stopsOnDaysOff ?? false;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final kind = widget.kind ?? PlanKind(id: '', label: name, color: _color);
    Navigator.pop(
      context,
      _SaveKind(
        kind.copyWith(
          label: name,
          color: _color,
          canBeDone: _canBeDone,
          isDeadline: _isDeadline,
          isDayOff: _isDayOff,
          stopsOnDaysOff: _stopsOnDaysOff && !_isDayOff,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kind = widget.kind;
    return AlertDialog(
      title: Text(kind == null ? 'New kind' : 'Edit kind'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                ColorDot(
                  color: _color,
                  onTap: () async {
                    final color = await showColorChoice(
                      context,
                      initial: _color,
                    );
                    if (color != null) setState(() => _color = color);
                  },
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _name,
                    autofocus: kind == null,
                    maxLength: PlanKind.maxLabelLength,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: const InputDecoration(
                      labelText: 'Name',
                      hintText: 'Long test, Org meeting, Work…',
                      counterText: '',
                    ),
                    onSubmitted: (_) => _save(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Tick off when done'),
              value: _canBeDone,
              onChanged: (value) => setState(() => _canBeDone = value),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Count down to it'),
              subtitle: const Text('Shows in Coming up and on countdowns'),
              value: _isDeadline,
              onChanged: (value) => setState(() => _isDeadline = value),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text("No class while it's on"),
              subtitle: const Text('For holidays and suspended days'),
              value: _isDayOff,
              onChanged: (value) => setState(() => _isDayOff = value),
            ),
            if (!_isDayOff)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text("Off when there's no class"),
                subtitle: const Text('Its reminders stay quiet then'),
                value: _stopsOnDaysOff,
                onChanged: (value) => setState(() => _stopsOnDaysOff = value),
              ),
          ],
        ),
      ),
      actions: [
        if (kind != null && !kind.isBuiltIn)
          TextButton(
            onPressed: () async {
              final sure = await showDialog<bool>(
                context: context,
                builder: (context) => AlertDialog(
                  title: Text('Delete "${kind.label}"?'),
                  content: const Text(
                    'Its entries stay in the calendar, as Events.',
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Delete'),
                    ),
                  ],
                ),
              );
              if (sure == true && context.mounted) {
                Navigator.pop(context, const _DeleteKind());
              }
            },
            child: const Text('Delete'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        FilledButton(onPressed: _save, child: const Text('Save')),
      ],
    );
  }
}
