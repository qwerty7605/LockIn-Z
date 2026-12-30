import 'dart:math';

import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/notebook_file.dart';
import '../../../domain/models/restored_backup.dart';
import '../../../routing/routes.dart';
import '../../core/layout/window_size.dart';
import '../../core/screen_title.dart';
import '../../notebooks/widgets/notebook_dialogs.dart';
import '../view_models/restore_view_model.dart';

/// Picks notebooks in a backup and brings them onto this device: what the
/// restore screens have in common.
class RestoreScaffold<P extends Object> extends StatelessWidget {
  const RestoreScaffold({
    super.key,
    required this.title,
    required this.viewModel,
    required this.icon,
    required this.problemIcon,
    required this.problemText,
    required this.problemAction,
    required this.empty,
    this.header = const [],
  });

  final String title;
  final RestoreViewModel<P> viewModel;

  /// The restore button's.
  final IconData icon;
  final IconData problemIcon;

  /// What to tell the user about a problem.
  final String Function(P problem) problemText;

  /// What the button does if the backup can't be read, and what it says.
  final ({String label, VoidCallback onPressed}) problemAction;

  /// Shown instead of the choices if there's nothing in the backup.
  final Widget empty;

  /// Shown above the choices.
  final List<Widget> header;

  Future<void> _restore(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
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
      messenger.showSnackBar(
        SnackBar(
          persist: false,
          duration: Duration(seconds: restored.missing > 0 ? 10 : 4),
          content: Text(_restoredText(restored)),
        ),
      );
      router.go(Routes.notebooks);
    } catch (error, stackTrace) {
      final problem = viewModel.problemFor(error, stackTrace);
      messenger.showSnackBar(SnackBar(content: Text(problemText(problem))));
      // What's here now has changed.
      await viewModel.load();
    }
  }

  static String _restoredText(RestoredBackup restored) {
    final notebooks = restored.notebooks.length;
    final RestoredBackup(:settings, :stickers, :missing) = restored;
    final parts = [
      if (notebooks > 0 || settings == null && stickers == 0)
        notebooks == 1 ? '1 notebook' : '$notebooks notebooks',
      if (stickers > 0) stickers == 1 ? '1 sticker' : '$stickers stickers',
      if (settings != null) 'your calendar, folders and settings',
    ];
    final last = parts.removeLast();
    return [
      parts.isEmpty
          ? 'Restored $last.'
          : 'Restored ${parts.join(', ')} and $last.',
      if (missing == 1)
        "A PDF, picture or recording wasn't in the backup any more.",
      if (missing > 1)
        "$missing PDFs, pictures and recordings weren't in the backup any "
            'more.',
    ].join(' ');
  }

  String get _buttonText {
    if (viewModel.isRestoring) {
      final total = viewModel.total;
      return total == 0
          ? 'Restoring…'
          : 'Restoring ${min(viewModel.done + 1, total)} of $total…';
    }
    return switch (viewModel.selectedCount) {
      0 => viewModel.withSettings ? 'Restore settings' : 'Restore',
      1 => 'Restore 1 notebook',
      final count => 'Restore $count notebooks',
    };
  }

  @override
  Widget build(BuildContext context) {
    final Widget body;
    var hasChoices = false;
    if (viewModel.isLoading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (viewModel.problem case final problem?) {
      body = RestoreNote(
        icon: problemIcon,
        text: problemText(problem),
        action: problemAction,
      );
    } else if (viewModel.notebooks.isEmpty && !viewModel.hasSettings) {
      body = empty;
    } else {
      hasChoices = true;
      body = _Choices(viewModel: viewModel, header: header);
    }
    return Scaffold(
      appBar: AppBar(
        title: ScreenTitle(title),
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
            constraints: const BoxConstraints(maxWidth: 700),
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
                    constraints: const BoxConstraints(maxWidth: 668),
                    child: SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: viewModel.canRestore
                            ? () => _restore(context)
                            : null,
                        icon: Icon(icon),
                        label: Text(_buttonText),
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
  const _Choices({required this.viewModel, required this.header});

  final RestoreViewModel viewModel;
  final List<Widget> header;

  static String _status(NotebookFileEntry notebook, String device) {
    final here = notebook.existing;
    if (here == null) return 'Not on this $device';
    if (notebook.isDeletedHere) {
      return here.updatedAt.isAfter(notebook.updatedAt)
          ? 'A newer copy is in Recently deleted'
          : 'In Recently deleted on this $device';
    }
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
        ...header,
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Text('Pick what to bring onto this $device.'),
        ),
        for (final notebook in viewModel.notebooks)
          CheckboxListTile(
            contentPadding: rowWithButton,
            value: viewModel.isSelected(notebook.id),
            onChanged: enabled ? (_) => viewModel.toggle(notebook.id) : null,
            title: Text(
              notebook.title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              [
                'Changed '
                    '${localizations.formatShortDate(notebook.updatedAt.toLocal())}',
                _status(notebook, device),
                if (notebook.isDeleted) 'Was in Recently deleted',
              ].join(' · '),
            ),
          ),
        if (viewModel.hasSettings) ...[
          const Divider(),
          CheckboxListTile(
            contentPadding: rowWithButton,
            value: viewModel.withSettings,
            onChanged: enabled
                ? (picked) => viewModel.setWithSettings(picked ?? false)
                : null,
            title: const Text('Calendar, folders and settings'),
            subtitle: Text(
              'Adds to the calendar and folders here, and replaces the pen, '
              'color and look settings on this $device',
            ),
          ),
        ],
      ],
    );
  }
}

/// Says why there's nothing to pick, with what to do about it.
class RestoreNote extends StatelessWidget {
  const RestoreNote({
    super.key,
    required this.icon,
    required this.text,
    this.steps = const [],
    this.action,
  });

  final IconData icon;
  final String text;

  /// What to do, one after the other.
  final List<String> steps;
  final ({String label, VoidCallback onPressed})? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: SingleChildScrollView(
        padding:
            const EdgeInsets.all(24) +
            MediaQuery.paddingOf(context).copyWith(top: 0),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 48),
            const SizedBox(height: 16),
            Text(text, textAlign: TextAlign.center),
            if (steps.isNotEmpty) ...[
              const SizedBox(height: 16),
              for (final (index, step) in steps.indexed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(width: 24, child: Text('${index + 1}.')),
                      Expanded(child: Text(step)),
                    ],
                  ),
                ),
            ],
            if (action case (:final label, :final onPressed)?) ...[
              const SizedBox(height: 24),
              FilledButton(onPressed: onPressed, child: Text(label)),
            ],
          ],
        ),
      ),
    );
  }
}
