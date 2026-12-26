import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/library.dart';
import '../../../domain/models/notebook.dart';
import '../../core/layout/window_size.dart';

/// Lets the user pick one of [notebooks], in the order they're in, each with
/// the folder [library] keeps it in. Returns null if they close it.
Future<Notebook?> pickNotebook(
  BuildContext context, {
  required String title,
  required List<Notebook> notebooks,
  required Library library,
}) async => (await _show(
  context,
  title: title,
  notebooks: notebooks,
  library: library,
))?.notebook;

/// As [pickNotebook], but offers a new notebook first, described as
/// [newOne]. The answer has no notebook then.
Future<({Notebook? notebook})?> pickNotebookOrNew(
  BuildContext context, {
  required String title,
  required String newOne,
  required List<Notebook> notebooks,
  required Library library,
}) => _show(
  context,
  title: title,
  newOne: newOne,
  notebooks: notebooks,
  library: library,
);

Future<({Notebook? notebook})?> _show(
  BuildContext context, {
  required String title,
  required List<Notebook> notebooks,
  required Library library,
  String? newOne,
}) => showModalBottomSheet<({Notebook? notebook})>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => _NotebookPicker(
    title: title,
    newOne: newOne,
    notebooks: notebooks,
    library: library,
  ),
);

class _NotebookPicker extends StatefulWidget {
  const _NotebookPicker({
    required this.title,
    required this.newOne,
    required this.notebooks,
    required this.library,
  });

  final String title;

  /// What a new notebook is for, to offer one; null not to.
  final String? newOne;
  final List<Notebook> notebooks;
  final Library library;

  @override
  State<_NotebookPicker> createState() => _NotebookPickerState();
}

class _NotebookPickerState extends State<_NotebookPicker> {
  /// More than this, and there's a box to search them.
  static const _fewNotebooks = 7;

  String _search = '';

  @override
  Widget build(BuildContext context) {
    final words = _search.toLowerCase().split(' ')
      ..removeWhere((word) => word.isEmpty);
    final found = [
      for (final notebook in widget.notebooks)
        if (words.every(notebook.title.toLowerCase().contains)) notebook,
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            widget.title,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        if (widget.notebooks.length > _fewNotebooks)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: TextField(
              textInputAction: TextInputAction.search,
              decoration: const InputDecoration(
                hintText: 'Search notebooks',
                prefixIcon: Icon(LucideIcons.search),
              ),
              onChanged: (value) => setState(() => _search = value),
            ),
          ),
        if (widget.newOne case final newOne?)
          ListTile(
            leading: const Icon(LucideIcons.filePlus),
            title: const Text('New notebook'),
            subtitle: Text(newOne),
            onTap: () => Navigator.pop(context, (notebook: null)),
          ),
        Flexible(
          child: ListView.builder(
            shrinkWrap: true,
            padding: EdgeInsets.only(bottom: coveredBottom(context) + 8),
            itemCount: found.isEmpty ? 1 : found.length,
            itemBuilder: (context, index) {
              if (found.isEmpty) {
                return ListTile(
                  title: Text(
                    widget.notebooks.isEmpty
                        ? 'No other notebooks yet'
                        : 'No notebook found',
                  ),
                );
              }
              final notebook = found[index];
              final folder =
                  widget.library.folders[widget.library.folderOf(notebook.id)];
              return ListTile(
                leading: const Icon(LucideIcons.notebook),
                title: Text(
                  notebook.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: folder == null
                    ? null
                    : Text(
                        folder.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                onTap: () => Navigator.pop(context, (notebook: notebook)),
              );
            },
          ),
        ),
      ],
    );
  }
}
