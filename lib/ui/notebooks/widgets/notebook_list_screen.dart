import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/notebook.dart';
import '../../../routing/routes.dart';
import '../../core/layout/window_size.dart';
import '../view_models/notebook_list_view_model.dart';
import 'notebook_card.dart';
import 'notebook_dialogs.dart';

/// Home screen: the user's notebooks in a grid sized for phone or tablet.
class NotebookListScreen extends StatelessWidget {
  const NotebookListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<NotebookListViewModel>();
    final isPhone = WindowSize.of(context) == WindowSize.compact;

    final Widget body;
    if (viewModel.isLoading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (viewModel.hasError) {
      body = const _Message(
        icon: Icons.error_outline,
        title: "Couldn't load your notebooks",
      );
    } else if (viewModel.notebooks.isEmpty) {
      body = const _Message(
        icon: Icons.menu_book_outlined,
        title: 'No notebooks yet',
        subtitle: 'Tap New notebook to start writing.',
      );
    } else {
      body = _NotebookGrid(notebooks: viewModel.notebooks, isPhone: isPhone);
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Lock In Z')),
      body: body,
      // Phones get the compact button; tablets have room for a label.
      floatingActionButton: isPhone
          ? FloatingActionButton(
              tooltip: 'New notebook',
              onPressed: () => _createNotebook(context),
              child: const Icon(Icons.add),
            )
          : FloatingActionButton.extended(
              onPressed: () => _createNotebook(context),
              icon: const Icon(Icons.add),
              label: const Text('New notebook'),
            ),
    );
  }
}

class _NotebookGrid extends StatelessWidget {
  const _NotebookGrid({required this.notebooks, required this.isPhone});

  final List<Notebook> notebooks;
  final bool isPhone;

  @override
  Widget build(BuildContext context) {
    final spacing = isPhone ? 12.0 : 24.0;
    const cardRatio = 0.72;
    return GridView.builder(
      // The bottom padding keeps the last row clear of the floating button.
      padding: EdgeInsets.fromLTRB(spacing, spacing, spacing, 96),
      gridDelegate: isPhone
          ? SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: spacing,
              crossAxisSpacing: spacing,
              childAspectRatio: cardRatio,
            )
          : SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 220,
              mainAxisSpacing: spacing,
              crossAxisSpacing: spacing,
              childAspectRatio: cardRatio,
            ),
      itemCount: notebooks.length,
      itemBuilder: (context, index) {
        final notebook = notebooks[index];
        return NotebookCard(
          key: ValueKey(notebook.id),
          notebook: notebook,
          onOpen: () => context.go(Routes.notebook(notebook.id)),
          onRename: () => _renameNotebook(context, notebook),
          onDelete: () => _deleteNotebook(context, notebook),
        );
      },
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.title, this.subtitle});

  final IconData icon;
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 64, color: theme.colorScheme.outline),
            const SizedBox(height: 16),
            Text(title, style: theme.textTheme.titleLarge),
            if (subtitle case final subtitle?) ...[
              const SizedBox(height: 8),
              Text(subtitle, textAlign: TextAlign.center),
            ],
          ],
        ),
      ),
    );
  }
}

Future<void> _createNotebook(BuildContext context) async {
  final viewModel = context.read<NotebookListViewModel>();
  final name = await showNotebookNameDialog(
    context,
    title: 'New notebook',
    confirmLabel: 'Create',
  );
  if (name == null || !context.mounted) return;
  final notebook = await _tryOrTell(
    context,
    () => viewModel.createNotebook(name),
    "Couldn't create the notebook.",
  );
  if (notebook != null && context.mounted) {
    context.go(Routes.notebook(notebook.id));
  }
}

Future<void> _renameNotebook(BuildContext context, Notebook notebook) async {
  final viewModel = context.read<NotebookListViewModel>();
  final name = await showNotebookNameDialog(
    context,
    title: 'Rename notebook',
    confirmLabel: 'Save',
    initialName: notebook.title,
  );
  if (name == null || !context.mounted) return;
  await _tryOrTell(
    context,
    () => viewModel.renameNotebook(notebook.id, name),
    "Couldn't rename the notebook.",
  );
}

Future<void> _deleteNotebook(BuildContext context, Notebook notebook) async {
  final viewModel = context.read<NotebookListViewModel>();
  final confirmed = await confirmDeleteNotebook(context, notebook.title);
  if (!confirmed || !context.mounted) return;
  await _tryOrTell(
    context,
    () => viewModel.deleteNotebook(notebook.id),
    "Couldn't delete the notebook.",
  );
}

/// Runs [action]. If it fails, reports the error and shows [failureMessage].
Future<T?> _tryOrTell<T>(
  BuildContext context,
  Future<T> Function() action,
  String failureMessage,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    return await action();
  } catch (error, stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stackTrace),
    );
    messenger.showSnackBar(SnackBar(content: Text(failureMessage)));
    return null;
  }
}
