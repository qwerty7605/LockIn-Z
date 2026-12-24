import 'dart:math';

import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/drive_backup.dart';
import '../../../domain/models/notebook_file.dart';
import '../../../routing/routes.dart';
import '../../core/layout/window_size.dart';
import '../../core/screen_title.dart';
import '../../notebooks/widgets/notebook_dialogs.dart';
import '../view_models/drive_restore_view_model.dart';
import 'drive_backup_problem.dart';

/// Picks notebooks in the Google Drive backup and brings them onto this
/// phone.
class DriveRestoreScreen extends StatelessWidget {
  const DriveRestoreScreen({super.key});

  Future<void> _restore(
    BuildContext context,
    DriveRestoreViewModel viewModel,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    void tell(String message) =>
        messenger.showSnackBar(SnackBar(content: Text(message)));
    var existing = ExistingNotebooks.replace;
    final here = viewModel.selectedHere;
    if (here.isNotEmpty) {
      final choice = await askAboutExistingNotebooks(
        context,
        here,
        source: 'backup',
      );
      if (choice == null) return;
      existing = choice;
    }
    try {
      final restored = await viewModel.restore(existing: existing);
      final (:notebooks, :settings, :stickers) = restored;
      final parts = [
        if (notebooks > 0 || !settings && stickers == 0)
          notebooks == 1 ? '1 notebook' : '$notebooks notebooks',
        if (stickers > 0) stickers == 1 ? '1 sticker' : '$stickers stickers',
        if (settings) 'your pen and color settings',
      ];
      final last = parts.removeLast();
      tell(
        parts.isEmpty
            ? 'Restored $last.'
            : 'Restored ${parts.join(', ')} and $last.',
      );
      router.go(Routes.notebooks);
    } on DriveBackupException catch (error) {
      tell(driveRestoreProblemText(error.problem));
      // What's here now has changed.
      await viewModel.load();
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'backup',
        ),
      );
      tell("Couldn't restore from Google Drive.");
      await viewModel.load();
    }
  }

  static String _buttonText(DriveRestoreViewModel viewModel) {
    if (viewModel.isRestoring) {
      final total = viewModel.total;
      return total == 0
          ? 'Restoring…'
          : 'Restoring ${min(viewModel.done + 1, total)} of $total…';
    }
    return switch (viewModel.selectedCount) {
      0 => 'Restore settings',
      1 => 'Restore 1 notebook',
      final count => 'Restore $count notebooks',
    };
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<DriveRestoreViewModel>();
    final Widget body;
    var hasChoices = false;
    if (viewModel.isLoading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (viewModel.problem case final problem?) {
      body = _Problem(
        text: driveRestoreProblemText(problem),
        onRetry: viewModel.load,
      );
    } else if (viewModel.notebooks.isEmpty && !viewModel.hasSettings) {
      body = const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Text(
            "There's nothing in your Google Drive backup yet.",
            textAlign: TextAlign.center,
          ),
        ),
      );
    } else {
      hasChoices = true;
      body = _Choices(viewModel: viewModel);
    }
    return Scaffold(
      appBar: AppBar(
        title: const ScreenTitle('Restore from Google Drive'),
        bottom: viewModel.isRestoring
            ? PreferredSize(
                preferredSize: const Size.fromHeight(4),
                child: LinearProgressIndicator(
                  value: viewModel.total == 0
                      ? null
                      : viewModel.done / viewModel.total,
                ),
              )
            : null,
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: body,
          ),
        ),
      ),
      bottomNavigationBar: hasChoices
          ? SafeArea(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Align(
                  heightFactor: 1,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 568),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: viewModel.canRestore
                            ? () => _restore(context, viewModel)
                            : null,
                        icon: const Icon(LucideIcons.cloudDownload),
                        label: Text(_buttonText(viewModel)),
                      ),
                    ),
                  ),
                ),
              ),
            )
          : null,
    );
  }
}

class _Choices extends StatelessWidget {
  const _Choices({required this.viewModel});

  final DriveRestoreViewModel viewModel;

  static String _status(NotebookFileEntry notebook, String device) {
    final here = notebook.existing;
    if (here == null) return 'Not on this $device';
    return switch (notebook.updatedAt.compareTo(here.updatedAt)) {
      > 0 => 'Newer than the copy here',
      < 0 => 'Older than the copy here',
      _ => 'Same as the copy here',
    };
  }

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final enabled = !viewModel.isRestoring;
    final device = deviceName(context);
    return ListView(
      padding: const EdgeInsets.symmetric(vertical: 8),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Text('Pick what to bring onto this $device.'),
        ),
        for (final notebook in viewModel.notebooks)
          CheckboxListTile(
            value: viewModel.isSelected(notebook.id),
            onChanged: enabled ? (_) => viewModel.toggle(notebook.id) : null,
            title: Text(notebook.title),
            subtitle: Text(
              'Changed '
              '${localizations.formatShortDate(notebook.updatedAt.toLocal())}'
              ' · ${_status(notebook, device)}',
            ),
          ),
        if (viewModel.hasSettings) ...[
          const Divider(),
          CheckboxListTile(
            value: viewModel.withSettings,
            onChanged: enabled
                ? (picked) => viewModel.setWithSettings(picked ?? false)
                : null,
            title: const Text('Pen and color settings'),
            subtitle: Text('Replace the ones on this $device'),
          ),
        ],
      ],
    );
  }
}

class _Problem extends StatelessWidget {
  const _Problem({required this.text, required this.onRetry});

  final String text;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(LucideIcons.cloudOff, size: 48),
            const SizedBox(height: 16),
            Text(text, textAlign: TextAlign.center),
            const SizedBox(height: 16),
            OutlinedButton(onPressed: onRetry, child: const Text('Try again')),
          ],
        ),
      ),
    );
  }
}
