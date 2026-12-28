import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/services/backup_place.dart';
import '../../../domain/models/phone_backup.dart';
import '../../core/layout/window_size.dart';
import '../../core/sheet.dart';
import '../../core/size_text.dart';
import '../view_models/phone_restore_view_model.dart';
import 'backup_time.dart';
import 'restore_scaffold.dart';

/// Picks notebooks in a backup on this device and brings them into the app:
/// from the app's own folder, or one the user shows it.
class PhoneRestoreScreen extends StatelessWidget {
  const PhoneRestoreScreen({super.key});

  static const _pick = 'Pick the folder';

  static String _problemText(PhoneRestoreProblem problem, String device) =>
      switch (problem) {
        PhoneRestoreProblem.unreadable =>
          "This backup is damaged and couldn't be opened.",
        PhoneRestoreProblem.tooNew =>
          'This backup was made by a newer version of LockIn Z. Update the '
              'app to open it.',
        PhoneRestoreProblem.full =>
          "There's too little room on this $device. Make some room, then try "
              'again.',
        PhoneRestoreProblem.cannotPick =>
          'This $device has no screen for picking a folder.',
        PhoneRestoreProblem.failed =>
          "Couldn't bring your notebooks back. Try again.",
      };

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<PhoneRestoreViewModel>();
    final device = deviceName(context);
    final backup = viewModel.backup;
    return RestoreScaffold<PhoneRestoreProblem>(
      title: 'Bring notebooks back',
      viewModel: viewModel,
      icon: LucideIcons.archiveRestore,
      problemIcon: LucideIcons.circleAlert,
      problemText: (problem) => _problemText(problem, device),
      problemAction: viewModel.backups.length > 1
          ? (
              label: 'Pick another day',
              onPressed: () => _pickBackup(context, viewModel),
            )
          : (label: _pick, onPressed: viewModel.pickFolder),
      header: [
        if (backup != null)
          ListTile(
            contentPadding: rowWithButton,
            leading: const Icon(LucideIcons.calendarClock),
            title: Text(
              'Backup from ${backupTimeText(context, backup.savedAt)}',
            ),
            subtitle: Text(
              viewModel.backups.length == 1
                  ? sizeText(backup.size)
                  : '${sizeText(backup.size)} · '
                        '${viewModel.backups.length} days to choose from',
            ),
            trailing: TextButton(
              onPressed: viewModel.isRestoring
                  ? null
                  : () => _pickBackup(context, viewModel),
              child: const Text('Change'),
            ),
          ),
        if (viewModel.isWithoutFiles)
          _WithoutFiles(onPick: viewModel.pickFolder),
        const Divider(),
      ],
      empty: viewModel.hasPicked
          ? RestoreNote(
              icon: LucideIcons.folderSearch,
              text:
                  "There's no backup in that folder. Pick the one called "
                  '"LockIn Z", in Documents.',
              action: (label: _pick, onPressed: viewModel.pickFolder),
            )
          : RestoreNote(
              icon: LucideIcons.folderSearch,
              text:
                  'Your backups are in the "LockIn Z" folder, in this '
                  "$device's Documents. After you delete the app and install "
                  'it again, Android only lets it open that folder once you '
                  'show it where it is.',
              steps: const [
                'Tap "$_pick". It opens at the folder.',
                'Tap "Use this folder", then "Allow".',
              ],
              action: (label: _pick, onPressed: viewModel.pickFolder),
            ),
    );
  }

  /// Has the user pick the day of the backup, or another folder.
  static Future<void> _pickBackup(
    BuildContext context,
    PhoneRestoreViewModel viewModel,
  ) async {
    final picked = await showSheet<Object>(
      context,
      constraints: const BoxConstraints(maxWidth: 700),
      builder: (context) => _Backups(viewModel: viewModel),
    );
    if (picked is BackupFile) {
      await viewModel.show(picked);
    } else if (picked == _pick) {
      await viewModel.pickFolder();
    }
  }
}

/// The backups to choose from. Closes with the [BackupFile] picked, or
/// [PhoneRestoreScreen._pick] for another folder.
class _Backups extends StatelessWidget {
  const _Backups({required this.viewModel});

  final PhoneRestoreViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    return ListView(
      shrinkWrap: true,
      padding: EdgeInsets.only(bottom: 16 + coveredBottom(context)),
      children: [
        const SheetTitle('Backups'),
        for (final backup in viewModel.backups)
          ListTile(
            leading: Icon(
              backup == viewModel.backup
                  ? LucideIcons.check
                  : LucideIcons.calendarClock,
            ),
            title: Text(_capital(backupTimeText(context, backup.savedAt))),
            subtitle: Text(
              [
                // Those the app made are called after their day.
                if (!backup.name.startsWith(BackupPlace.namePrefix))
                  backup.name,
                sizeText(backup.size),
              ].join(' · '),
            ),
            selected: backup == viewModel.backup,
            selectedColor: Theme.of(context).colorScheme.onSurface,
            onTap: () => Navigator.pop(context, backup),
          ),
        const Divider(),
        ListTile(
          leading: const Icon(LucideIcons.folderSearch),
          title: const Text('Look in another folder'),
          subtitle: const Text(
            'Such as one you copied here from your old phone',
          ),
          onTap: () => Navigator.pop(context, PhoneRestoreScreen._pick),
        ),
      ],
    );
  }

  static String _capital(String text) =>
      '${text[0].toUpperCase()}${text.substring(1)}';
}

/// Says that PDFs, pictures and recordings won't come along from here.
class _WithoutFiles extends StatelessWidget {
  const _WithoutFiles({required this.onPick});

  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.fromLTRB(16, 8, 16, 16),
    child: Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 4, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(right: 12),
            child: Text(
              'Your PDFs, pictures and recordings are one folder up. To bring '
              'them back too, pick the "LockIn Z" folder itself.',
            ),
          ),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton(
              onPressed: onPick,
              child: const Text(PhoneRestoreScreen._pick),
            ),
          ),
        ],
      ),
    ),
  );
}
