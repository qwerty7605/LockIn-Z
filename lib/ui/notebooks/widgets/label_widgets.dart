import 'package:file_selector/file_selector.dart' show openFile;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/repositories/cover_repository.dart';
import '../../../domain/models/library.dart';
import '../../../domain/models/notebook.dart';
import '../../core/ask.dart';
import '../../core/even.dart';
import '../../core/name_field.dart';
import '../../core/picture_files.dart';
import '../../core/problem_text.dart';
import '../../core/readable_color.dart';
import '../../core/sheet.dart';
import '../../core/themes/app_theme.dart';
import '../view_models/notebook_list_view_model.dart';
import 'folder_widgets.dart';
import 'notebook_dialogs.dart';

/// A label's color dot and name, small.
class LabelChip extends StatelessWidget {
  const LabelChip({super.key, required this.label});

  final NotebookLabel label;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: Color(label.color),
        shape: const StadiumBorder(),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
        child: Text(
          label.name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            color: textOn(Color(label.color)),
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// Lets the user pick [notebook]'s labels, and make new ones.
Future<void> showNotebookLabels(BuildContext context, Notebook notebook) {
  final viewModel = context.read<NotebookListViewModel>();
  return showDialog<void>(
    context: context,
    builder: (context) => ChangeNotifierProvider.value(
      value: viewModel,
      child: _NotebookLabelsDialog(notebook: notebook),
    ),
  );
}

class _NotebookLabelsDialog extends StatefulWidget {
  const _NotebookLabelsDialog({required this.notebook});

  final Notebook notebook;

  @override
  State<_NotebookLabelsDialog> createState() => _NotebookLabelsDialogState();
}

class _NotebookLabelsDialogState extends State<_NotebookLabelsDialog> {
  final _name = TextEditingController();
  String? _problem;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  String? _wrong(NotebookListViewModel viewModel) => nameProblem(
    _name.text,
    others: [for (final label in viewModel.library.sortedLabels) label.name],
  );

  Future<void> _create(NotebookListViewModel viewModel) async {
    final name = _name.text.trim();
    final wrong = _wrong(viewModel);
    setState(() => _problem = wrong);
    if (wrong != null) return;
    _name.clear();
    await viewModel.createLabel(name, notebookId: widget.notebook.id);
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<NotebookListViewModel>();
    final library = viewModel.library;
    final has = library.notebookLabels[widget.notebook.id] ?? const {};
    return AlertDialog(
      // The name too, so a long one leaves room on a phone on its side.
      scrollable: true,
      // A box to tick has 11 of its own around it.
      contentPadding: const EdgeInsets.fromLTRB(24, 16, 12, 24),
      title: Text('Labels for "${widget.notebook.title}"'),
      content: SizedBox(
        width: 360,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final label in library.sortedLabels)
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: has.contains(label.id),
                onChanged: (value) => viewModel.setNotebookLabel(
                  widget.notebook.id,
                  label.id,
                  value ?? false,
                ),
                secondary: Icon(LucideIcons.tag, color: Color(label.color)),
                title: Text(label.name),
              ),
            if (library.labels.isNotEmpty) const SizedBox(height: 8),
            TextField(
              controller: _name,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                labelText: 'New label',
                hintText: 'Such as Midterms or Lab',
                error: problemIn(_problem),
                suffixIcon: IconButton(
                  tooltip: 'Add label',
                  icon: const Icon(LucideIcons.plus),
                  onPressed: () => _create(viewModel),
                ),
              ),
              onChanged: (_) {
                if (_problem == null) return;
                setState(() => _problem = _wrong(viewModel));
              },
              onSubmitted: (_) => _create(viewModel),
            ),
          ],
        ),
      ),
      actions: [
        if (library.labels.isNotEmpty)
          TextButton(
            onPressed: () => showLabelEditor(context),
            child: const Text('Edit labels'),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    );
  }
}

/// Lets the user rename, recolor and delete labels.
Future<void> showLabelEditor(BuildContext context) {
  final viewModel = context.read<NotebookListViewModel>();
  return showDialog<void>(
    context: context,
    builder: (context) => ChangeNotifierProvider.value(
      value: viewModel,
      child: const _LabelEditor(),
    ),
  );
}

class _LabelEditor extends StatelessWidget {
  const _LabelEditor();

  /// Deletes [label] once the user is sure, as it comes off notebooks.
  Future<void> _delete(
    BuildContext context,
    NotebookListViewModel viewModel,
    NotebookLabel label,
  ) async {
    final count = viewModel.library.notebookLabels.values
        .where((labels) => labels.contains(label.id))
        .length;
    final sure = await ask(
      context,
      title: 'Delete "${label.name}"?',
      text: switch (count) {
        0 => 'No notebook has this label.',
        1 => 'It comes off 1 notebook. The notebook stays.',
        _ => 'It comes off $count notebooks. The notebooks stay.',
      },
      yes: 'Delete',
    );
    if (sure) await viewModel.deleteLabel(label.id);
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<NotebookListViewModel>();
    final labels = viewModel.library.sortedLabels;
    return AlertDialog(
      title: const Text('Labels'),
      // The buttons at both ends of a row have 12 of their own.
      contentPadding: labels.isEmpty
          ? null
          : const EdgeInsets.fromLTRB(12, 16, 12, 24),
      content: SizedBox(
        width: 360,
        child: labels.isEmpty
            ? const Text(
                'No labels yet. Add one from a notebook\'s menu → Labels.',
              )
            : ListView(
                shrinkWrap: true,
                children: [
                  for (final label in labels)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      horizontalTitleGap: 4,
                      leading: IconButton(
                        tooltip: 'Color of ${label.name}',
                        icon: Icon(LucideIcons.tag, color: Color(label.color)),
                        onPressed: () async {
                          final color = await pickFolderColor(
                            context,
                            current: label.color,
                            title: 'Label color',
                            choices: NotebookLabel.colors,
                          );
                          if (color != null) {
                            await viewModel.changeLabel(label.id, color: color);
                          }
                        },
                      ),
                      title: Text(label.name),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          IconButton(
                            tooltip: 'Rename ${label.name}',
                            icon: const Icon(LucideIcons.pencil),
                            onPressed: () async {
                              final name = await showNotebookNameDialog(
                                context,
                                title: 'Rename label',
                                confirmLabel: 'Rename',
                                initialName: label.name,
                                hint: 'Label',
                                others: [
                                  for (final other in labels)
                                    if (other.id != label.id) other.name,
                                ],
                              );
                              if (name != null) {
                                await viewModel.changeLabel(
                                  label.id,
                                  name: name,
                                );
                              }
                            },
                          ),
                          IconButton(
                            tooltip: 'Delete ${label.name}',
                            icon: const Icon(LucideIcons.trash2),
                            onPressed: () => _delete(context, viewModel, label),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Done'),
        ),
      ],
    );
  }
}

/// Lets the user pick how [notebook]'s cover looks: a color or a picture.
Future<void> showCoverSheet(BuildContext context, Notebook notebook) {
  final viewModel = context.read<NotebookListViewModel>();
  return showSheet<void>(
    context,
    builder: (context) => ChangeNotifierProvider.value(
      value: viewModel,
      child: _CoverSheet(notebook: notebook),
    ),
  );
}

class _CoverSheet extends StatelessWidget {
  const _CoverSheet({required this.notebook});

  final Notebook notebook;

  /// The cover colors: the default look, then folders' soft colors.
  static const colors = [null, ...Folder.colors];

  Future<void> _pickPicture(
    BuildContext context,
    NotebookListViewModel viewModel,
  ) async {
    final file = await openFile(acceptedTypeGroups: const [pictureFiles]);
    if (file == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    Navigator.pop(context);
    try {
      await viewModel.setCoverPicture(notebook.id, file.path);
    } on NotAPictureException {
      messenger.showSnackBar(
        const SnackBar(content: Text("That file isn't a picture.")),
      );
    } on Exception {
      messenger.showSnackBar(
        const SnackBar(content: Text("Couldn't change the cover.")),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<NotebookListViewModel>();
    final look = viewModel.library.coverOf(notebook.id);
    final scheme = Theme.of(context).colorScheme;
    final (from, to) = CoverColors.of(context).pairs.first;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Change cover', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 16),
            EvenWrap(
              spacing: 12,
              runSpacing: 12,
              children: [
                for (final color in colors)
                  Semantics(
                    button: true,
                    selected: look.pictureId == null && look.color == color,
                    label: color == null ? 'Default cover' : 'Cover color',
                    child: InkResponse(
                      onTap: () => viewModel.setCoverColor(notebook.id, color),
                      child: Container(
                        width: 44,
                        height: 44,
                        decoration: BoxDecoration(
                          color: color == null ? null : Color(color),
                          gradient: color == null
                              ? LinearGradient(colors: [from, to])
                              : null,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: look.pictureId == null && look.color == color
                                ? scheme.primary
                                : scheme.outlineVariant,
                            width: look.pictureId == null && look.color == color
                                ? 3
                                : 1,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 16),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(LucideIcons.image),
              title: const Text('Choose a photo'),
              onTap: () => _pickPicture(context, viewModel),
            ),
            if (look.pictureId != null)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(LucideIcons.imageOff),
                title: const Text('Remove the photo'),
                onTap: () {
                  Navigator.pop(context);
                  viewModel.removeCoverPicture(notebook.id);
                },
              ),
          ],
        ),
      ),
    );
  }
}
