/// A backup in the `LockIn Z` folder: a file with every notebook as it was
/// when it was made. The PDFs, pictures and recordings aren't in it, as their
/// copies are in the same folder.
class BackupFile {
  const BackupFile({required this.name, required this.savedAt, this.size = 0});

  /// Its name, such as `LockIn Z backup 2026-12-25.lockinz`.
  final String name;
  final DateTime savedAt;

  /// How big it is, in bytes.
  final int size;
}

/// A backup from before the app was installed: it was on this device and got
/// deleted, or the folder came from another device.
class EarlierBackup {
  const EarlierBackup({required this.savedAt, required this.canRead});

  /// When it was made, or only the day if the app can't read it.
  final DateTime savedAt;

  /// Whether the app can read it as it is. Android keeps the files of an app
  /// that was deleted from it, also once it's back, until the user picks
  /// their folder.
  final bool canRead;
}

/// Why backing up on this device didn't work.
enum PhoneBackupProblem {
  /// The app may not keep files in the device's Documents folder.
  notAllowed,

  /// There's too little room on the device.
  full,

  /// Something else went wrong.
  failed,
}

/// Thrown when backing up on this device fails.
class PhoneBackupException implements Exception {
  const PhoneBackupException(this.problem, [this.cause]);

  final PhoneBackupProblem problem;

  /// What went wrong underneath, if anything.
  final Object? cause;

  @override
  String toString() =>
      'PhoneBackupException: ${problem.name}'
      '${cause == null ? '' : ': $cause'}';
}

/// How the backup on this device stands.
class PhoneBackupStatus {
  const PhoneBackupStatus({
    required this.isOn,
    this.last,
    this.size = 0,
    this.notCopied = 0,
    this.problem,
  });

  /// Whether backups are made by themselves.
  final bool isOn;

  /// The last backup; null if there's none.
  final BackupFile? last;

  /// How much room the backups take, in bytes.
  final int size;

  /// How many PDFs, pictures and recordings have no copy in the folder, so
  /// the backup is without them: the user deleted the copy, or there was no
  /// room for it.
  final int notCopied;

  /// Why the last try didn't work; null if it did.
  final PhoneBackupProblem? problem;

  /// Whether backups are to be made, and the last one wasn't.
  bool get fails => isOn && problem != null;
}
