import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/binned_notebook.dart';
import '../../core/ask.dart';
import '../../core/layout/window_size.dart';
import '../../core/screen_title.dart';
import '../view_models/bin_view_model.dart';

/// Recently deleted: notebooks wait here for 30 days, to be brought back or
/// deleted for good.
class BinScreen extends StatelessWidget {
  const BinScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<BinViewModel>();
    final Widget body;
    if (viewModel.isLoading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (viewModel.hasError) {
      body = const _Message("Couldn't load Recently deleted.");
    } else if (viewModel.notebooks.isEmpty) {
      body = const _Message(
        'Nothing here. Notebooks you delete wait here for 30 days, so you '
        'can bring them back.',
      );
    } else {
      body = ListView(
        padding: const EdgeInsets.symmetric(vertical: 8) + rowMargins(context),
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(
              'Notebooks here are deleted permanently after 30 days.',
            ),
          ),
          for (final notebook in viewModel.notebooks)
            _BinnedTile(viewModel: viewModel, notebook: notebook),
        ],
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: const ScreenTitle('Recently deleted'),
        actions: [
          if (viewModel.notebooks.isNotEmpty)
            TextButton(
              onPressed: () => _emptyBin(context),
              child: const Text('Empty'),
            ),
        ],
      ),
      body: body,
    );
  }

  Future<void> _emptyBin(BuildContext context) async {
    final viewModel = context.read<BinViewModel>();
    final count = viewModel.notebooks.length;
    final confirmed = await ask(
      context,
      title: 'Empty Recently deleted?',
      text: count == 1
          ? 'The notebook here will be deleted permanently. This can\'t be '
                'undone.'
          : 'All $count notebooks here will be deleted permanently. This '
                'can\'t be undone.',
      yes: 'Delete',
    );
    if (!confirmed || !context.mounted) return;
    await _tryOrTell(context, viewModel.emptyBin, "Couldn't empty it.");
  }
}

class _BinnedTile extends StatelessWidget {
  const _BinnedTile({required this.viewModel, required this.notebook});

  final BinViewModel viewModel;
  final BinnedNotebook notebook;

  @override
  Widget build(BuildContext context) {
    final days = viewModel.daysLeft(notebook);
    final title = notebook.notebook.title;
    return ListTile(
      contentPadding: rowWithButton,
      leading: const Icon(LucideIcons.notebook),
      title: Text(title),
      subtitle: Text(
        days == 1 ? 'Deleted permanently tomorrow' : '$days days left',
      ),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconButton(
            tooltip: 'Restore $title',
            icon: const Icon(LucideIcons.undo2),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              final restored = await _tryOrTell(
                context,
                () => viewModel.restore(notebook.notebook.id),
                "Couldn't restore the notebook.",
              );
              if (restored) {
                messenger.showSnackBar(
                  SnackBar(content: Text('Restored "$title".')),
                );
              }
            },
          ),
          IconButton(
            tooltip: 'Delete $title permanently',
            icon: const Icon(LucideIcons.trash2),
            onPressed: () async {
              final confirmed = await ask(
                context,
                title: 'Delete permanently?',
                text:
                    '"$title" and all of its pages will be deleted. This '
                    'can\'t be undone.',
                yes: 'Delete',
              );
              if (!confirmed || !context.mounted) return;
              await _tryOrTell(
                context,
                () => viewModel.deleteForever(notebook.notebook.id),
                "Couldn't delete the notebook.",
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Runs [action]; if it fails, shows [failureMessage]. Returns whether it
/// worked.
Future<bool> _tryOrTell(
  BuildContext context,
  Future<void> Function() action,
  String failureMessage,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    await action();
    return true;
  } catch (error, stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stackTrace, library: 'bin'),
    );
    messenger.showSnackBar(SnackBar(content: Text(failureMessage)));
    return false;
  }
}

class _Message extends StatelessWidget {
  const _Message(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              LucideIcons.trash2,
              size: 48,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              text,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge,
            ),
          ],
        ),
      ),
    );
  }
}
