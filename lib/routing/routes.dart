/// Paths for every screen, so navigation code never builds them by hand.
abstract final class Routes {
  static const notebooks = '/';

  /// The editor, nested under [notebooks] so Back returns to the list.
  static const editor = 'notebooks/:id';

  static String notebook(String id) => '/notebooks/$id';

  /// The notebook [id], showing the page at [pageIndex].
  static String notebookAt(String id, int pageIndex) =>
      '/notebooks/$id?page=$pageIndex';

  /// A notebook's study tools, nested under [editor].
  static const study = 'study';

  static String studyPath(String notebookId) => '/notebooks/$notebookId/study';

  /// A notebook's version history, nested under [editor].
  static const versions = 'versions';

  static String versionsPath(String notebookId) =>
      '/notebooks/$notebookId/versions';

  /// What the app uses on the device, pushed over [notebooks] the first
  /// time it opens.
  static const permissions = 'permissions';

  static const permissionsPath = '/permissions';

  /// Google Drive backup, nested under [notebooks] like [editor].
  static const driveBackup = 'backup';

  static const driveBackupPath = '/backup';

  /// Restoring from Google Drive, nested under [driveBackup].
  static const driveRestore = 'restore';

  static const driveRestorePath = '/backup/restore';

  /// The OpenAI key and usage for study tools, nested under [notebooks].
  static const ai = 'ai';

  static const aiPath = '/ai';

  /// Recently deleted, nested under [notebooks].
  static const bin = 'bin';

  static const binPath = '/bin';

  /// What takes up room on the device, nested under [notebooks].
  static const storage = 'storage';

  static const storagePath = '/storage';

  /// The planner, nested under [notebooks].
  static const planner = 'planner';

  static const plannerPath = '/planner';

  /// Study time, nested under [notebooks].
  static const stats = 'stats';

  static const statsPath = '/stats';

  /// The class schedule maker, nested under [notebooks].
  static const schedule = 'schedule';

  static const schedulePath = '/schedule';

  /// Study with friends, nested under [notebooks].
  static const friends = 'friends';

  static const friendsPath = '/friends';

  /// The app's colors and word size, nested under [notebooks].
  static const look = 'look';

  static const lookPath = '/look';

  /// The study timer over the whole screen, nested under [notebooks].
  static const focus = 'focus';

  static const focusPath = '/focus';
}
