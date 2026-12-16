import 'package:extension_google_sign_in_as_googleapis_auth/extension_google_sign_in_as_googleapis_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:googleapis/drive/v3.dart' show DriveApi;

import '../../domain/models/drive_backup.dart';
import 'drive_files.dart';

/// The user's Google account, for backing up to their own Google Drive.
/// Signs in with google_sign_in.
///
/// Signing in needs the app's OAuth client ID from Google Cloud, given
/// when the app is built: `--dart-define=GOOGLE_SERVER_CLIENT_ID=...`. See
/// docs/GOOGLE_DRIVE.md. It isn't a secret, but this keeps it out of the
/// code.
class GoogleAccount {
  GoogleAccount({
    this._serverClientId = const String.fromEnvironment(
      'GOOGLE_SERVER_CLIENT_ID',
    ),
  });

  /// What the app asks to use: only the files it makes in Drive, and its
  /// own hidden folder there. Neither lets it see the user's other files.
  static const scopes = [DriveApi.driveFileScope, DriveApi.driveAppdataScope];

  final String _serverClientId;
  Future<void>? _initialized;
  GoogleSignInAccount? _user;

  /// Whether this build of the app can sign in to Google.
  bool get isAvailable => _serverClientId.isNotEmpty;

  Future<void> _initialize() => _initialized ??= GoogleSignIn.instance
      .initialize(serverClientId: _serverClientId);

  /// Signs in again the account connected before, without asking, and
  /// returns it; null if there's none or that isn't possible.
  Future<DriveAccount?> restore() async {
    if (!isAvailable) return null;
    if (_user case final user?) return _toAccount(user);
    await _initialize();
    try {
      _user = await GoogleSignIn.instance.attemptLightweightAuthentication();
    } on GoogleSignInException {
      _user = null;
    }
    return _user == null ? null : _toAccount(_user!);
  }

  /// Asks the user to pick an account and let the app use Drive, and
  /// returns the account; null if they cancel. Call it only when the user
  /// asked to connect. Throws [DriveBackupException] if it fails.
  Future<DriveAccount?> connect() async {
    if (!isAvailable) {
      throw const DriveBackupException(DriveBackupProblem.unavailable);
    }
    await _initialize();
    try {
      final user = await GoogleSignIn.instance.authenticate(scopeHint: scopes);
      await user.authorizationClient.authorizeScopes(scopes);
      _user = user;
      return _toAccount(user);
    } on GoogleSignInException catch (error) {
      if (error.code == GoogleSignInExceptionCode.canceled) return null;
      throw DriveBackupException(DriveBackupProblem.notConnected, error);
    }
  }

  /// Signs out, and takes back the app's permission to use Drive.
  Future<void> disconnect() async {
    if (!isAvailable) return;
    await _initialize();
    _user = null;
    await GoogleSignIn.instance.disconnect();
  }

  /// Opens the user's Drive without asking them anything; null if they
  /// must connect again first. Close it when done.
  Future<DriveFiles?> openDrive() async {
    if (_user == null) await restore();
    final user = _user;
    if (user == null) return null;
    final authorization = await user.authorizationClient.authorizationForScopes(
      scopes,
    );
    if (authorization == null) return null;
    return DriveFiles(
      authorization.authClient(scopes: scopes),
      // The next try gets a fresh one.
      onExpired: () => user.authorizationClient.clearAuthorizationToken(
        accessToken: authorization.accessToken,
      ),
    );
  }

  static DriveAccount _toAccount(GoogleSignInAccount user) =>
      DriveAccount(email: user.email, name: user.displayName);
}
