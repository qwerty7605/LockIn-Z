import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/page_design.dart';
import '../../notebooks/widgets/notebook_dialogs.dart';
import '../view_models/editor_view_model.dart';
import 'design_picture.dart';

/// Opens the user's page designs: saves the page being viewed as one, and
/// adds a page made from one, whose index it returns.
Future<int?> showPageDesignsSheet(
  BuildContext context,
  EditorViewModel viewModel,
) => showModalBottomSheet<int>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  // The sheet is outside the editor's provider, so it listens to the view
  // model directly.
  builder: (context) => ListenableBuilder(
    listenable: viewModel,
    builder: (context, _) => _PageDesignsSheet(viewModel: viewModel),
  ),
);

class _PageDesignsSheet extends StatelessWidget {
  const _PageDesignsSheet({required this.viewModel});

  final EditorViewModel viewModel;

  Future<void> _save(BuildContext context) async {
    final name = await showNotebookNameDialog(
      context,
      title: 'Save as a design',
      confirmLabel: 'Save',
      hint: 'Design',
      maxLength: PageDesign.longestName,
    );
    if (name == null) return;
    final design = await viewModel.savePageAsDesign(name);
    // A saved one shows up in the list; a snack bar would be under the
    // sheet.
    if (design != null || !context.mounted) return;
    await showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('No room for another design'),
        content: const Text(
          'There is room for ${PageDesign.most} designs. Delete one to save '
          'this page.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  Future<void> _add(BuildContext context, PageDesign design) async {
    final navigator = Navigator.of(context);
    final index = await viewModel.addPageFromDesign(design);
    navigator.pop(index);
  }

  Future<void> _rename(BuildContext context, PageDesign design) async {
    final name = await showNotebookNameDialog(
      context,
      title: 'Rename design',
      confirmLabel: 'Rename',
      initialName: design.name,
      hint: 'Design',
      maxLength: PageDesign.longestName,
    );
    if (name != null) await viewModel.renameDesign(design.id, name);
  }

  Future<void> _delete(BuildContext context, PageDesign design) async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Delete the design "${design.name}"?'),
        content: const Text('Pages made from it stay as they are.'),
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
    if (sure ?? false) await viewModel.deleteDesign(design.id);
  }

  @override
  Widget build(BuildContext context) {
    final texts = Theme.of(context).textTheme;
    final designs = viewModel.designs;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Page designs', style: texts.titleLarge),
          const SizedBox(height: 4),
          Text(
            'Save a page you made, like a layout you drew, and add pages '
            'like it whenever you want, here or in new notebooks.',
            style: texts.bodyMedium,
          ),
          const SizedBox(height: 12),
          Align(
            alignment: Alignment.centerLeft,
            child: FilledButton.tonalIcon(
              onPressed: viewModel.canSaveDesign ? () => _save(context) : null,
              icon: const Icon(LucideIcons.bookmarkPlus),
              label: const Text('Save this page as a design'),
            ),
          ),
          if (!viewModel.canSaveDesign) ...[
            const SizedBox(height: 4),
            Text(
              "A PDF's page can't be saved as a design.",
              style: texts.bodySmall,
            ),
          ],
          const SizedBox(height: 12),
          if (designs.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Text(
                'No designs yet.',
                textAlign: TextAlign.center,
                style: texts.bodyLarge,
              ),
            )
          else
            Flexible(
              child: GridView.extent(
                shrinkWrap: true,
                maxCrossAxisExtent: 160,
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                // An A4 page as wide as its name below it.
                childAspectRatio: 0.58,
                children: [
                  for (final design in designs)
                    _DesignTile(
                      design: design,
                      viewModel: viewModel,
                      onTap: () => _add(context, design),
                      onRename: () => _rename(context, design),
                      onDelete: () => _delete(context, design),
                    ),
                ],
              ),
            ),
          const SafeArea(top: false, child: SizedBox(height: 12)),
        ],
      ),
    );
  }
}

/// A design's picture and name; a tap adds a page made from it.
class _DesignTile extends StatelessWidget {
  const _DesignTile({
    required this.design,
    required this.viewModel,
    required this.onTap,
    required this.onRename,
    required this.onDelete,
  });

  final PageDesign design;
  final EditorViewModel viewModel;
  final VoidCallback onTap;
  final VoidCallback onRename;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      hint: 'Adds a page like it',
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Column(
          children: [
            Expanded(
              child: Center(
                child: DesignPicture(
                  design: design,
                  load: viewModel.designContent,
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: Text(
                    design.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                PopupMenuButton<VoidCallback>(
                  tooltip: 'More for ${design.name}',
                  icon: const Icon(LucideIcons.ellipsisVertical, size: 20),
                  onSelected: (action) => action(),
                  itemBuilder: (context) => [
                    PopupMenuItem(value: onRename, child: const Text('Rename')),
                    PopupMenuItem(value: onDelete, child: const Text('Delete')),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
