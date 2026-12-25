import 'package:material_ui/material_ui.dart';

import '../../../domain/models/phone_backup.dart';
import '../../core/layout/window_size.dart';
import 'backup_time.dart';

/// Asks whether to bring back the notebooks in [backup], from before the app
/// was installed.
Future<bool> askAboutEarlierBackup(
  BuildContext context,
  EarlierBackup backup,
) async {
  final device = deviceName(context);
  final when = backup.canRead
      ? backupTimeText(context, backup.savedAt)
      : backupDayText(context, backup.savedAt);
  final bringBack = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      scrollable: true,
      title: const Text('Bring your notebooks back?'),
      content: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('This $device still has your backup from $when.'),
          if (!backup.canRead) ...[
            const SizedBox(height: 16),
            const Text(
              'Android asks you to show it to the app first: tap "Use this '
              'folder", then "Allow".',
            ),
          ],
          const SizedBox(height: 16),
          const Text(
            'You can also do it later: tap the menu at the top left, then '
            'Backup.',
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Not now'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Bring them back'),
        ),
      ],
    ),
  );
  return bringBack ?? false;
}

/// What to do about a backup file whose PDFs, pictures and recordings are in
/// the folder it's from.
enum FilesElsewhere {
  /// Bring the notebooks back from that folder, with their files.
  bringBack,

  /// Import only what's in the file.
  leaveOut,
}

/// Asks what to do about a backup file that [count] files belong to which
/// aren't in it. Returns null if the user cancels.
Future<FilesElsewhere?> askAboutFilesElsewhere(
  BuildContext context,
  int count,
) => showDialog<FilesElsewhere>(
  context: context,
  builder: (context) => AlertDialog(
    scrollable: true,
    title: const Text("This backup's files are in its folder"),
    content: Text(
      '${count == 1 ? "A PDF, picture or recording isn't" : "$count PDFs, "
                "pictures and recordings aren't"} in this file: the app keeps '
      'them beside it, in the "LockIn Z" folder. If you have that folder, '
      'bring your notebooks back from there.',
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, FilesElsewhere.leaveOut),
        child: const Text('Only the notes'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, FilesElsewhere.bringBack),
        child: const Text('Use the folder'),
      ),
    ],
  ),
);
