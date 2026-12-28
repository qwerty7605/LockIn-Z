import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/notebook_version.dart';
import '../../../routing/routes.dart';
import '../../core/ask.dart';
import '../../core/screen_title.dart';
import '../../core/time_text.dart';
import '../view_models/version_history_view_model.dart';

/// A notebook's saved versions, by day, newest first. Each can be opened as
/// a copy, or brought back in place of the notebook.
class VersionHistoryScreen extends StatelessWidget {
  const VersionHistoryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<VersionHistoryViewModel>();
    final Widget body;
    if (viewModel.isLoading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (viewModel.hasError) {
      body = const _Message("Couldn't load the versions.");
    } else if (viewModel.versions.isEmpty) {
      body = const _Message(
        'No versions yet. LockIn Z saves one every few minutes while you '
        'write, and when you leave the notebook.',
      );
    } else {
      body = _VersionList(viewModel: viewModel);
    }
    return PopScope(
      canPop: !viewModel.isRestoring,
      child: Scaffold(
        appBar: AppBar(
          title: const ScreenTitle('Version history'),
          actions: [
            IconButton(
              tooltip: 'Save a version now',
              onPressed: viewModel.isBusy ? null : () => _saveNow(context),
              icon: const Icon(LucideIcons.save),
            ),
            const SizedBox(width: 8),
          ],
          bottom: viewModel.isBusy
              ? const PreferredSize(
                  preferredSize: Size.fromHeight(4),
                  child: LinearProgressIndicator(),
                )
              : null,
        ),
        body: body,
      ),
    );
  }

  Future<void> _saveNow(BuildContext context) async {
    final viewModel = context.read<VersionHistoryViewModel>();
    final messenger = ScaffoldMessenger.of(context);
    final saved = await _tryOrTell(
      messenger,
      viewModel.saveNow,
      "Couldn't save a version.",
    );
    if (saved == false) {
      messenger.showSnackBar(
        const SnackBar(
          content: Text('Nothing changed since the last version.'),
        ),
      );
    }
  }
}

class _VersionList extends StatelessWidget {
  const _VersionList({required this.viewModel});

  final VersionHistoryViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    String? day;
    for (final version in viewModel.versions) {
      final thisDay = _dayOf(context, version.savedAt);
      if (thisDay != day) {
        day = thisDay;
        rows.add(_DayHeader(thisDay));
      }
      rows.add(
        ListTile(
          leading: const Icon(LucideIcons.history),
          title: Text(timeText(context, version.savedAt)),
          subtitle: Text(
            '${version.title} · '
            '${version.pageCount == 1 ? '1 page' : '${version.pageCount} pages'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          onTap: viewModel.isBusy ? null : () => _choose(context, version),
        ),
      );
    }
    return ListView(
      padding:
          const EdgeInsets.only(bottom: 24) + MediaQuery.paddingOf(context),
      children: rows,
    );
  }

  Future<void> _choose(BuildContext context, NotebookVersion version) async {
    final when =
        '${_dayOf(context, version.savedAt)}, '
        '${timeText(context, version.savedAt)}';
    final action = await showModalBottomSheet<_Action>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
                child: Text(
                  'Saved $when',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              const ListTile(
                leading: Icon(LucideIcons.copyPlus),
                title: Text('Open as a copy'),
                subtitle: Text(
                  'A new notebook as it was then. This one stays as it is.',
                ),
              ).tapped(context, _Action.copy),
              const ListTile(
                leading: Icon(LucideIcons.rotateCcw),
                title: Text('Restore this version'),
                subtitle: Text(
                  'This notebook goes back to how it was then. How it is '
                  'now is saved as a version first.',
                ),
              ).tapped(context, _Action.restore),
              const ListTile(
                leading: Icon(LucideIcons.trash2),
                title: Text('Delete this version'),
              ).tapped(context, _Action.delete),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (action == null || !context.mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    final router = GoRouter.of(context);
    switch (action) {
      case _Action.copy:
        final copy = await _tryOrTell(
          messenger,
          () => viewModel.restoreAsCopy(version, '${version.title} ($when)'),
          "Couldn't make the copy.",
        );
        if (copy != null) router.go(Routes.notebook(copy.id));
      case _Action.restore:
        final done = await _tryOrTell(messenger, () async {
          await viewModel.restore(version);
          return true;
        }, "Couldn't restore the version.");
        if (done != true) return;
        // The notebook opens again, as the version has it, and the one
        // beside it if there is one.
        final under = router.routerDelegate.currentConfiguration.uri;
        router.go(Routes.notebooks);
        WidgetsBinding.instance.addPostFrameCallback(
          (_) => router.go(
            Routes.notebooksAt(under).isEmpty
                ? Routes.notebook(viewModel.notebookId)
                : '$under',
          ),
        );
        messenger.showSnackBar(
          SnackBar(content: Text('Restored the version from $when.')),
        );
      case _Action.delete:
        final sure = await ask(
          context,
          title: 'Delete this version?',
          text:
              'You can\'t go back to $when any more. The notebook stays as it '
              'is now.',
          yes: 'Delete',
        );
        if (!sure) return;
        await _tryOrTell(
          messenger,
          () => viewModel.delete(version),
          "Couldn't delete the version.",
        );
    }
  }
}

enum _Action { copy, restore, delete }

extension on ListTile {
  /// This tile, closing the sheet it's in with [action] when tapped.
  Widget tapped(BuildContext context, _Action action) => ListTile(
    leading: leading,
    title: title,
    subtitle: subtitle,
    onTap: () => Navigator.pop(context, action),
  );
}

class _DayHeader extends StatelessWidget {
  const _DayHeader(this.day);

  final String day;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
      child: Text(
        day,
        style: theme.textTheme.titleSmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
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
              LucideIcons.history,
              size: 48,
              color: theme.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: 16),
            Text(
              text,
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyLarge?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Today", "Yesterday", or the date, for [time].
String _dayOf(BuildContext context, DateTime time) {
  final local = time.toLocal();
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(local.year, local.month, local.day);
  final daysAgo = today.difference(day).inDays;
  if (daysAgo == 0) return 'Today';
  if (daysAgo == 1) return 'Yesterday';
  return MaterialLocalizations.of(context).formatMediumDate(local);
}

/// Runs [action]. If it fails, reports the error, shows [failureMessage]
/// and returns null.
Future<T?> _tryOrTell<T>(
  ScaffoldMessengerState messenger,
  Future<T> Function() action,
  String failureMessage,
) async {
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
