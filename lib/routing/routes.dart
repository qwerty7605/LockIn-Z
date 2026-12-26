/// Paths for every screen, so navigation code never builds them by hand.
abstract final class Routes {
  static const notebooks = '/';

  /// The editor, nested under [notebooks] so Back returns to the list.
  static const editor = 'notebooks/:id';

  static String notebook(String id) => '/notebooks/$id';

  /// The ID of the notebook whose pages are shown at [path]; null at any
  /// other place.
  static String? notebookAtPath(String path) =>
      _notebookPath.firstMatch(path)?[1];

  static final _notebookPath = RegExp(r'^/notebooks/([^/]+)$');

  /// The notebook [id], showing the page at [pageIndex].
  static String notebookAt(String id, int pageIndex) =>
      '/notebooks/$id?page=$pageIndex';

  /// A notebook's study tools, nested under [editor].
  static const study = 'study';

  static String studyPath(String notebookId) => '/notebooks/$notebookId/study';

  /// A notebook's flashcards among its study tools.
  static String flashcardsOf(String notebookId) =>
      '/notebooks/$notebookId/study?show=flashcards';

  /// The flashcards of all notebooks, nested under [notebooks].
  static const flashcards = 'flashcards';

  static const flashcardsPath = '/flashcards';

  /// A notebook's version history, nested under [editor].
  static const versions = 'versions';

  static String versionsPath(String notebookId) =>
      '/notebooks/$notebookId/versions';

  /// Photographing pages in one go, pushed over [notebooks] for a new
  /// notebook, or over a notebook for that one.
  static const scan = 'scan';

  static const scanPath = '/scan';

  /// What the app uses on the device, pushed over [notebooks] the first
  /// time it opens.
  static const permissions = 'permissions';

  static const permissionsPath = '/permissions';

  /// The ways to keep notebooks safe, nested under [notebooks] like
  /// [editor].
  static const backup = 'backup';

  static const backupPath = '/backup';

  /// Bringing notebooks back from a folder on this device, nested under
  /// [backup].
  static const phoneRestore = 'restore';

  static const phoneRestorePath = '/backup/restore';

  /// The same, asking for the folder at once.
  static const phoneRestorePickPath = '/backup/restore?pick=1';

  /// Google Drive backup, nested under [backup].
  static const driveBackup = 'drive';

  static const driveBackupPath = '/backup/drive';

  /// Restoring from Google Drive, nested under [driveBackup].
  static const driveRestore = 'restore';

  static const driveRestorePath = '/backup/drive/restore';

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
