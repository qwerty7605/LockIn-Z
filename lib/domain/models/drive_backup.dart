/// When notebooks are backed up to Google Drive.
enum DriveBackupMode {
  /// Only when the user taps "Back up now".
  off,

  /// When something changed, the app asks first.
  ask,

  /// On its own, on Wi-Fi or another network that doesn't charge by the
  /// megabyte.
  automatic,
}

/// The Google account notebooks are backed up to.
class DriveAccount {
  const DriveAccount({required this.email, this.name});

  final String email;
  final String? name;
}

/// Why backing up to Google Drive didn't work.
enum DriveBackupProblem {
  /// This build of the app wasn't given a Google sign-in client ID.
  unavailable,

  /// The backup in Drive can't be read: it's damaged.
  damaged,

  /// Google sign-in failed, or no account is connected and the user must
  /// connect one again.
  notConnected,

  /// The backup in Drive was made by a newer version of the app.
  tooNew,

  /// Drive couldn't be reached, or something went wrong there.
  failed,
}

class DriveBackupException implements Exception {
  const DriveBackupException(this.problem, [this.cause]);

  final DriveBackupProblem problem;

  /// What went wrong underneath, if anything.
  final Object? cause;

  @override
  String toString() =>
      'DriveBackupException: ${problem.name}'
      '${cause == null ? '' : ': $cause'}';
}
