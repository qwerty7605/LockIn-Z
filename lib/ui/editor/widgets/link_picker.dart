import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/page_link.dart';
import '../../core/layout/window_size.dart';
import '../../core/try_or_tell.dart';
import '../../notebooks/widgets/notebook_picker.dart';
import '../view_models/editor_view_model.dart';
import 'page_overview.dart';

/// Where a new link leads, and what it's called unless the user says
/// otherwise.
typedef PickedLink = ({PageLink link, String name});

enum _Where { page, notebook }

/// Lets the user pick what to link to: a page of this notebook, another
/// notebook, or a page of that one. Null if they close it.
Future<PickedLink?> pickLink(
  BuildContext context,
  EditorViewModel viewModel,
) async {
  final where = await showModalBottomSheet<_Where>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => ListView(
      shrinkWrap: true,
      padding: EdgeInsets.only(bottom: 8 + coveredBottom(context)),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            'Link to…',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        ListTile(
          leading: const Icon(LucideIcons.file),
          title: const Text('A page of this notebook'),
          onTap: () => Navigator.pop(context, _Where.page),
        ),
        ListTile(
          leading: const Icon(LucideIcons.notebook),
          title: const Text('Another notebook'),
          onTap: () => Navigator.pop(context, _Where.notebook),
        ),
      ],
    ),
  );
  if (where == null || !context.mounted) return null;
  return switch (where) {
    _Where.page => _pickPage(context, viewModel),
    _Where.notebook => _pickInAnother(context, viewModel),
  };
}

Future<PickedLink?> _pickPage(
  BuildContext context,
  EditorViewModel viewModel,
) async {
  final index = await showPageOverview(context, title: 'Link to which page?');
  if (index == null || index >= viewModel.pages.length) return null;
  return (
    link: PageLink(
      notebookId: viewModel.notebookId,
      pageId: viewModel.pages[index].pageId,
    ),
    name: EditorViewModel.bookmarkName(
      index,
      viewModel.bookmarkOf(index) ?? '',
    ),
  );
}

Future<PickedLink?> _pickInAnother(
  BuildContext context,
  EditorViewModel viewModel,
) async {
  const failed = "Couldn't find your notebooks.";
  final found = await tryOrTell(
    context,
    () async => (
      notebooks: await viewModel.notebooksToLink(),
      library: await viewModel.library(),
    ),
    failed,
  );
  if (found == null || !context.mounted) return null;
  final notebook = await pickNotebook(
    context,
    title: 'Link to which notebook?',
    notebooks: [
      for (final notebook in found.notebooks)
        if (notebook.id != viewModel.notebookId) notebook,
    ],
    library: found.library,
  );
  if (notebook == null || !context.mounted) return null;
  final pages = await tryOrTell(
    context,
    () => viewModel.pagesToLink(notebook.id),
    failed,
  );
  if (pages == null || !context.mounted) return null;
  return showModalBottomSheet<PickedLink>(
    context: context,
    showDragHandle: true,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            'Link to which page?',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        Flexible(
          child: ListView.builder(
            shrinkWrap: true,
            padding: EdgeInsets.only(bottom: 8 + coveredBottom(context)),
            itemCount: pages.length + 1,
            itemBuilder: (context, row) {
              if (row == 0) {
                return ListTile(
                  leading: const Icon(LucideIcons.notebook),
                  title: const Text('The whole notebook'),
                  subtitle: Text(
                    notebook.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => Navigator.pop(context, (
                    link: PageLink(notebookId: notebook.id),
                    name: notebook.title,
                  )),
                );
              }
              final index = row - 1;
              final (:id, :bookmark) = pages[index];
              final name = EditorViewModel.bookmarkName(index, bookmark ?? '');
              final page = 'Page ${index + 1}';
              return ListTile(
                leading: Icon(
                  bookmark == null ? LucideIcons.file : LucideIcons.bookmark,
                ),
                title: Text(name, maxLines: 1, overflow: TextOverflow.ellipsis),
                subtitle: name == page ? null : Text(page),
                onTap: () => Navigator.pop(context, (
                  link: PageLink(notebookId: notebook.id, pageId: id),
                  name: '${notebook.title}: $name',
                )),
              );
            },
          ),
        ),
      ],
    ),
  );
}
