import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/drive_backup.dart';
import '../../../routing/routes.dart';
import '../../core/layout/window_size.dart';
import '../../core/screen_title.dart';
import '../view_models/drive_backup_view_model.dart';
import 'drive_backup_problem.dart';
import 'drive_question.dart';

/// Asks to connect a Google account, then picks when notebooks are backed up
/// to its Drive. Opens by itself the first time the app does.
class DriveBackupScreen extends StatelessWidget {
  const DriveBackupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<DriveBackupViewModel>();
    final busy = viewModel.isBackingUp || viewModel.isConnecting;
    final account = viewModel.isAvailable ? viewModel.account : null;
    final device = deviceName(context);
    return Scaffold(
      appBar: AppBar(
        title: const ScreenTitle('Google Drive backup'),
        bottom: busy
            ? const PreferredSize(
                preferredSize: Size.fromHeight(4),
                child: LinearProgressIndicator(),
              )
            : null,
      ),
      body: viewModel.isLoading
          ? const Center(child: CircularProgressIndicator())
          : SafeArea(
              top: false,
              bottom: false,
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 600),
                  child: ListView(
                    padding: EdgeInsets.only(
                      top: 8,
                      bottom: 8 + MediaQuery.paddingOf(context).bottom,
                    ),
                    children: [
                      if (account == null)
                        const DriveQuestion()
                      else ...[
                        Padding(
                          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                          child: Text(
                            'Keep a copy of your notebooks in your own Google '
                            'Drive, to bring them back on this $device or a '
                            'new one. PDFs, images and recordings go in a '
                            '"LockIn Z" folder you can open in Drive. Your ink '
                            'and settings go in a hidden folder only LockIn Z '
                            'can see.',
                          ),
                        ),
                        _AccountTile(account: account),
                        const Divider(),
                        _ModeChoice(viewModel: viewModel),
                        const Divider(),
                        _LastBackup(
                          viewModel: viewModel,
                          onConnect: () => _connect(context, viewModel),
                        ),
                        const Divider(),
                        ListTile(
                          leading: const Icon(LucideIcons.cloudDownload),
                          title: const Text('Restore from Google Drive'),
                          subtitle: Text(
                            'Bring notebooks from your backup onto this '
                            '$device.',
                          ),
                          onTap: () => context.go(Routes.driveRestorePath),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
      bottomNavigationBar: viewModel.isLoading || account != null
          ? null
          : viewModel.isAvailable
          ? _Answers(
              onAgree: viewModel.isConnecting
                  ? null
                  : () => _connect(context, viewModel),
            )
          : const SafeArea(child: _Unavailable()),
    );
  }
}

class _Unavailable extends StatelessWidget {
  const _Unavailable();

  @override
  Widget build(BuildContext context) {
    return const ListTile(
      leading: Icon(LucideIcons.cloudOff),
      title: Text("This version of the app can't connect to Google yet."),
    );
  }
}

/// Asks the user to pick a Google account, and says if that fails. Then
/// offers to restore the notebooks in its backup that aren't on this phone,
/// as on a new phone. [context] is the screen's.
Future<void> _connect(
  BuildContext context,
  DriveBackupViewModel viewModel,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final bool connected;
  try {
    connected = await viewModel.connect();
  } on DriveBackupException catch (error) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          error.problem == DriveBackupProblem.notConnected
              ? "Couldn't connect your Google account. Try again."
              : driveBackupProblemText(error.problem),
        ),
      ),
    );
    return;
  }
  if (!connected) return;
  final missing = await viewModel.notebooksNotHere();
  if (missing == 0 || !context.mounted) return;
  final restore = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Restore your notebooks?'),
      content: Text(
        missing == 1
            ? "Your Google Drive backup has a notebook that isn't on this "
                  '${deviceName(context)}. Bring it here now?'
            : 'Your Google Drive backup has $missing notebooks that aren\'t '
                  'on this ${deviceName(context)}. Bring them here now?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Not now'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Restore'),
        ),
      ],
    ),
  );
  if ((restore ?? false) && context.mounted) {
    context.go(Routes.driveRestorePath);
  }
}

/// The answers to [DriveQuestion], in reach however long it is.
class _Answers extends StatelessWidget {
  const _Answers({required this.onAgree});

  /// Null while signing in.
  final VoidCallback? onAgree;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
        child: OverflowBar(
          alignment: MainAxisAlignment.center,
          overflowAlignment: OverflowBarAlignment.center,
          spacing: 8,
          children: [
            TextButton(
              onPressed: () => context.go(Routes.notebooks),
              child: const Text('Not now'),
            ),
            FilledButton(
              onPressed: onAgree,
              child: const Text('Agree and sign in'),
            ),
          ],
        ),
      ),
    );
  }
}

class _AccountTile extends StatelessWidget {
  const _AccountTile({required this.account});

  final DriveAccount account;

  Future<void> _disconnect(BuildContext context) async {
    final viewModel = context.read<DriveBackupViewModel>();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Disconnect Google account?'),
        content: const Text(
          'Backups stop. What\'s already in your Google Drive stays there.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Disconnect'),
          ),
        ],
      ),
    );
    if (confirmed ?? false) await viewModel.disconnect();
  }

  @override
  Widget build(BuildContext context) {
    final name = account.name;
    return ListTile(
      leading: const Icon(LucideIcons.circleUserRound),
      title: Text(name ?? account.email),
      subtitle: name == null ? null : Text(account.email),
      trailing: TextButton(
        onPressed: () => _disconnect(context),
        child: const Text('Disconnect'),
      ),
    );
  }
}

class _ModeChoice extends StatelessWidget {
  const _ModeChoice({required this.viewModel});

  final DriveBackupViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return RadioGroup<DriveBackupMode>(
      groupValue: viewModel.mode,
      onChanged: (mode) {
        if (mode != null) viewModel.setMode(mode);
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Text(
              'When to back up',
              style: Theme.of(context).textTheme.titleSmall,
            ),
          ),
          const RadioListTile(
            value: DriveBackupMode.off,
            title: Text('Only when I tap "Back up now"'),
          ),
          const RadioListTile(
            value: DriveBackupMode.ask,
            title: Text('Ask me first'),
            subtitle: Text(
              'When notebooks change, the notebook list offers to back them '
              'up.',
            ),
          ),
          const RadioListTile(
            value: DriveBackupMode.automatic,
            title: Text('Automatically on Wi-Fi'),
            subtitle: Text(
              'Backs up changes by itself, but never on mobile data.',
            ),
          ),
        ],
      ),
    );
  }
}

class _LastBackup extends StatelessWidget {
  const _LastBackup({required this.viewModel, required this.onConnect});

  final DriveBackupViewModel viewModel;

  /// Connects the account again.
  final VoidCallback onConnect;

  Future<void> _backUpNow(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    void tell(String message) =>
        messenger.showSnackBar(SnackBar(content: Text(message)));
    try {
      await viewModel.backUpNow();
      tell('Backed up to Google Drive.');
    } on DriveBackupException catch (error) {
      messenger.showSnackBar(
        SnackBar(
          persist: false,
          duration: const Duration(seconds: 8),
          content: Text(driveBackupProblemText(error.problem)),
          action: error.problem == DriveBackupProblem.notConnected
              ? SnackBarAction(label: 'Connect', onPressed: onConnect)
              : null,
        ),
      );
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(exception: error, stack: stackTrace),
      );
      tell("Couldn't back up to Google Drive.");
    }
  }

  @override
  Widget build(BuildContext context) {
    final lastBackup = viewModel.lastBackup?.toLocal();
    final String text;
    if (lastBackup == null) {
      text = 'Not backed up yet';
    } else {
      final localizations = MaterialLocalizations.of(context);
      final time = localizations.formatTimeOfDay(
        TimeOfDay.fromDateTime(lastBackup),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
      );
      text =
          'Last backup: ${localizations.formatMediumDate(lastBackup)}, $time';
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ListTile(
          leading: const Icon(LucideIcons.cloudCheck),
          title: Text(text),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: FilledButton.icon(
            onPressed: viewModel.isBackingUp ? null : () => _backUpNow(context),
            icon: const Icon(LucideIcons.cloudUpload),
            label: Text(viewModel.isBackingUp ? 'Backing up…' : 'Back up now'),
          ),
        ),
      ],
    );
  }
}
