/// Paths for every screen, so navigation code never builds them by hand.
abstract final class Routes {
  static const notebooks = '/';

  /// The editor, nested under [notebooks] so Back returns to the list.
  static const editor = 'notebooks/:id';

  static String notebook(String id) => '/notebooks/$id';

  /// Google Drive backup, nested under [notebooks] like [editor].
  static const driveBackup = 'backup';

  static const driveBackupPath = '/backup';

  /// Restoring from Google Drive, nested under [driveBackup].
  static const driveRestore = 'restore';

  static const driveRestorePath = '/backup/restore';
}
