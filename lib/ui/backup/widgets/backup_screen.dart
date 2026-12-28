import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../domain/models/notebook_file.dart';
import '../../../domain/models/phone_backup.dart';
import '../../../routing/routes.dart';
import '../../core/layout/window_size.dart';
import '../../core/screen_title.dart';
import '../../core/size_text.dart';
import '../view_models/backup_view_model.dart';
import 'backup_time.dart';

/// The ways to keep notebooks safe: the backup the app keeps on this device
/// by itself, Google Drive, and a file with everything in it.
class BackupScreen extends StatelessWidget {
  const BackupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<BackupViewModel>();
    final status = viewModel.status;
    final device = deviceName(context);
    return Scaffold(
      appBar: AppBar(
        title: const ScreenTitle('Backup'),
        bottom: viewModel.isBackingUp || viewModel.isMakingFile
            ? const PreferredSize(
                preferredSize: Size.fromHeight(4),
                child: LinearProgressIndicator(),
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
            child: ListView(
              padding: EdgeInsets.only(
                top: 8,
                bottom: 24 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                if (viewModel.isAvailable && status != null) ...[
                  _Heading('On this $device'),
                  ..._onThisDevice(context, viewModel, status, device),
                  const Divider(height: 32),
                  _Heading('Safe even if you lose this $device'),
                ],
                ListTile(
                  leading: const Icon(LucideIcons.cloudUpload),
                  title: const Text('Google Drive'),
                  subtitle: const Text(
                    'Keep a copy in your own Google Drive, and bring it back '
                    'from there.',
                  ),
                  onTap: () => context.go(Routes.driveBackupPath),
                ),
                Builder(
                  builder: (context) => ListTile(
                    leading: const Icon(LucideIcons.fileArchive),
                    title: const Text('Make a backup file'),
                    subtitle: Text(
                      viewModel.isMakingFile
                          ? 'Making it…'
                          : 'One file with everything in it, to save or send '
                                'where you like.',
                    ),
                    enabled: !viewModel.isMakingFile,
                    onTap: () => _makeFile(context, viewModel),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static List<Widget> _onThisDevice(
    BuildContext context,
    BackupViewModel viewModel,
    PhoneBackupStatus status,
    String device,
  ) {
    final last = status.last;
    final problem = status.problem;
    final missing = status.notCopied;
    return [
      SwitchListTile(
        value: status.isOn,
        onChanged: viewModel.setOn,
        title: const Text('Back up by itself'),
        subtitle: Text(
          'Saves your notebooks, calendar, stickers and settings in '
          "Documents/LockIn Z on this $device, and keeps the last few days. "
          'They stay there if the app is deleted. Anyone who can look '
          "through this $device's files can open them.",
        ),
      ),
      if (problem != null)
        ListTile(
          leading: Icon(
            LucideIcons.triangleAlert,
            color: Theme.of(context).colorScheme.error,
          ),
          title: Text(_problemText(problem, device)),
        ),
      ListTile(
        leading: Icon(
          last == null ? LucideIcons.archive : LucideIcons.circleCheck,
        ),
        title: Text(
          last == null
              ? 'Not backed up yet'
              : 'Last backup: ${backupTimeText(context, last.savedAt)}',
        ),
        subtitle: last == null
            ? null
            : Text('The backups take ${sizeText(status.size)}'),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
        child: FilledButton.icon(
          onPressed: viewModel.isBackingUp
              ? null
              : () => _backUpNow(context, viewModel),
          icon: const Icon(LucideIcons.archive),
          label: Text(viewModel.isBackingUp ? 'Backing up…' : 'Back up now'),
        ),
      ),
      if (missing > 0 && last != null)
        ListTile(
          leading: const Icon(LucideIcons.fileQuestionMark),
          title: Text(
            missing == 1
                ? "1 PDF, picture or recording isn't in the folder"
                : "$missing PDFs, pictures and recordings aren't in the "
                      'folder',
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'You deleted their copies, or there was no room. A backup '
                "from there can't bring them back.",
              ),
              OutlinedButton(
                onPressed: viewModel.isBackingUp
                    ? null
                    : () => _tryOrTell(context, viewModel, viewModel.copyAgain),
                child: const Text('Copy them again'),
              ),
            ],
          ),
        ),
      ListTile(
        leading: const Icon(LucideIcons.archiveRestore),
        title: const Text('Bring notebooks back'),
        subtitle: const Text(
          'From any of the last days, or from before the app was deleted.',
        ),
        onTap: () => context.go(Routes.phoneRestorePath),
      ),
    ];
  }

  static String _problemText(PhoneBackupProblem problem, String device) =>
      switch (problem) {
        PhoneBackupProblem.notAllowed =>
          "LockIn Z may not keep files on this $device yet. Tap \"Back up "
              'now", then "Allow".',
        PhoneBackupProblem.full =>
          "The last backup didn't fit: there's too little room on this "
              '$device.',
        PhoneBackupProblem.failed =>
          "The last backup didn't work. It's tried again after your next "
              'change.',
      };

  static Future<void> _backUpNow(
    BuildContext context,
    BackupViewModel viewModel,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final isBackedUp = await _tryOrTell(
      context,
      viewModel,
      viewModel.backUpNow,
    );
    if (isBackedUp == null) return;
    // Whatever an earlier try said is over.
    messenger.clearSnackBars();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          isBackedUp
              ? 'Everything is backed up.'
              : "There's nothing to back up yet.",
        ),
      ),
    );
  }

  /// Does [task], and says so if it fails; then it returns null.
  static Future<T?> _tryOrTell<T>(
    BuildContext context,
    BackupViewModel viewModel,
    Future<T> Function() task,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final device = deviceName(context);
    try {
      return await task();
    } catch (error, stackTrace) {
      final problem = switch (error) {
        PhoneBackupException(:final problem) => problem,
        _ => PhoneBackupProblem.failed,
      };
      if (problem == PhoneBackupProblem.failed) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stackTrace,
            library: 'backup',
          ),
        );
      }
      messenger.clearSnackBars();
      messenger.showSnackBar(
        SnackBar(
          content: Text(switch (problem) {
            PhoneBackupProblem.notAllowed =>
              "LockIn Z may not keep files on this $device.",
            PhoneBackupProblem.full =>
              "There's too little room on this $device.",
            PhoneBackupProblem.failed => "Couldn't back up.",
          }),
          persist: false,
          // Android asks only so often.
          action: problem == PhoneBackupProblem.notAllowed
              ? SnackBarAction(
                  label: 'Settings',
                  onPressed: viewModel.openSettings,
                )
              : null,
        ),
      );
      return null;
    }
  }

  /// Makes a file with every notebook and the settings, then shares it from
  /// the widget of [context], where the share sheet points on tablets.
  static Future<void> _makeFile(
    BuildContext context,
    BackupViewModel viewModel,
  ) async {
    final messenger = ScaffoldMessenger.of(context);
    final box = context.findRenderObject()! as RenderBox;
    final origin = box.localToGlobal(Offset.zero) & box.size;
    var failure = "Couldn't make the backup.";
    try {
      final path = await viewModel.makeFile();
      if (path == null) return;
      failure = "Couldn't share the backup.";
      await SharePlus.instance.share(
        ShareParams(
          files: [XFile(path, mimeType: NotebookFile.mimeType)],
          subject: 'LockIn Z backup',
          sharePositionOrigin: origin,
        ),
      );
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'backup',
        ),
      );
      messenger.showSnackBar(SnackBar(content: Text(failure)));
    }
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 4),
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );
}
