import '../../../domain/models/drive_backup.dart';

/// What to tell the user when backing up to Google Drive fails with
/// [problem].
String driveBackupProblemText(DriveBackupProblem problem) => switch (problem) {
  DriveBackupProblem.unavailable =>
    "Google Drive backup isn't set up in this version of the app.",
  DriveBackupProblem.notConnected =>
    "Couldn't use your Google account. Connect it again.",
  DriveBackupProblem.tooNew =>
    'Your backup was made by a newer version of Lock In Z. Update the app '
        'to keep backing up.',
  DriveBackupProblem.failed =>
    "Couldn't back up to Google Drive. Check your internet connection and "
        'try again.',
};
