/// Paths for every screen, so navigation code never builds them by hand.
abstract final class Routes {
  static const notebooks = '/';

  /// The editor, nested under [notebooks] so Back returns to the list.
  static const editor = 'notebooks/:id';

  /// The notebook [id], sharing the screen with the notebook [beside] if
  /// that's given.
  static String notebook(String id, {String? beside}) => Uri(
    path: '/notebooks/$id',
    queryParameters: beside == null ? null : {_beside: beside},
  ).toString();

  static const _beside = 'beside';

  /// The IDs of the notebooks whose pages are shown at [uri], one or two;
  /// none at any other place.
  static List<String> notebooksAt(Uri uri) {
    final first = _notebookPath.firstMatch(uri.path)?[1];
    return first == null ? const [] : notebooksFrom(first, uri);
  }

  static final _notebookPath = RegExp(r'^/notebooks/([^/]+)$');

  /// The notebook [id] that [uri] is about, and the one beside it, if any.
  static List<String> notebooksFrom(String id, Uri uri) {
    final beside = uri.queryParameters[_beside];
    return [id, if (beside != null && beside != id) beside];
  }

  /// The notebook [id], showing the page at [pageIndex], and what's on it
  /// that has the words [find], if they're given.
  static String notebookAt(String id, int pageIndex, {String? find}) => Uri(
    path: '/notebooks/$id',
    queryParameters: {'page': '$pageIndex', 'find': ?find},
  ).toString();

  /// A notebook's study tools, nested under [editor]. Pushed over it, as
  /// two notebooks may be open there.
  static const study = 'study';

  static String studyPath(String notebookId) => '/notebooks/$notebookId/study';

  /// A notebook's flashcards among its study tools.
  static String flashcardsOf(String notebookId) =>
      '/notebooks/$notebookId/study?show=flashcards';

  /// The flashcards of all notebooks, nested under [notebooks].
  static const flashcards = 'flashcards';

  static const flashcardsPath = '/flashcards';

  /// A notebook's version history, nested under [editor] and pushed over it.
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

  /// What's set up once and rarely looked at, nested under [notebooks].
  static const settings = 'settings';

  static const settingsPath = '/settings';

  /// The ways to keep notebooks safe, nested under [settings].
  static const backup = 'backup';

  static const backupPath = '$settingsPath/backup';

  /// Bringing notebooks back from a folder on this device, nested under
  /// [backup].
  static const phoneRestore = 'restore';

  static const phoneRestorePath = '$backupPath/restore';

  /// The same, asking for the folder at once.
  static const phoneRestorePickPath = '$phoneRestorePath?pick=1';

  /// Google Drive backup, nested under [backup].
  static const driveBackup = 'drive';

  static const driveBackupPath = '$backupPath/drive';

  /// Restoring from Google Drive, nested under [driveBackup].
  static const driveRestore = 'restore';

  static const driveRestorePath = '$driveBackupPath/restore';

  /// What the study tools used, nested under [settings].
  static const ai = 'ai';

  static const aiPath = '$settingsPath/ai';

  /// The plans for the study tools, nested under [settings].
  static const plans = 'plans';

  static const plansPath = '$settingsPath/plans';

  /// Recently deleted, nested under [notebooks].
  static const bin = 'bin';

  static const binPath = '/bin';

  /// What takes up room on the device, nested under [settings].
  static const storage = 'storage';

  static const storagePath = '$settingsPath/storage';

  /// The planner, nested under [notebooks].
  static const planner = 'planner';

  static const plannerPath = '/planner';

  /// The planner, showing the date of [day].
  static String plannerOn(DateTime day) =>
      '$plannerPath?day=${day.toIso8601String().substring(0, 10)}';

  /// Time studied, nested under [notebooks].
  static const stats = 'stats';

  static const statsPath = '/stats';

  /// The class schedule maker, nested under [notebooks].
  static const schedule = 'schedule';

  static const schedulePath = '/schedule';

  /// Study with friends, nested under [notebooks].
  static const friends = 'friends';

  static const friendsPath = '/friends';

  /// The app's colors and word size, nested under [settings].
  static const look = 'look';

  static const lookPath = '$settingsPath/look';

  /// How to do things in the app, nested under [notebooks].
  static const help = 'help';

  static const helpPath = '/help';

  /// Telling about a problem, nested under [notebooks].
  static const report = 'report';

  static const reportPath = '/report';

  /// The study timer over the whole screen, nested under [notebooks].
  static const focus = 'focus';

  static const focusPath = '/focus';
}
