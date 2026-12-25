import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/drive_backup.dart';
import '../view_models/drive_restore_view_model.dart';
import 'drive_backup_problem.dart';
import 'restore_scaffold.dart';

/// Picks notebooks in the Google Drive backup and brings them onto this
/// phone.
class DriveRestoreScreen extends StatelessWidget {
  const DriveRestoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<DriveRestoreViewModel>();
    return RestoreScaffold<DriveBackupProblem>(
      title: 'Restore from Google Drive',
      viewModel: viewModel,
      icon: LucideIcons.cloudDownload,
      problemIcon: LucideIcons.cloudOff,
      problemText: driveRestoreProblemText,
      problemAction: (label: 'Try again', onPressed: viewModel.load),
      empty: const RestoreNote(
        icon: LucideIcons.cloud,
        text: "There's nothing in your Google Drive backup yet.",
      ),
    );
  }
}
