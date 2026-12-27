import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:googleapis/drive/v3.dart' as drive;
import 'package:http/http.dart' as http;

import '../../domain/models/drive_backup.dart';

/// The files the app keeps in the user's Google Drive. It sees only those
/// it made: the scopes it asks for allow no more.
class DriveFiles {
  /// Uses Drive through [client], which carries the user's permission.
  /// [onExpired] runs if Drive says the permission has run out.
  DriveFiles(this._client, {this._onExpired}) : _api = drive.DriveApi(_client);

  static const _folderType = 'application/vnd.google-apps.folder';
  static const _appFolder = 'appDataFolder';

  final http.Client _client;
  final drive.DriveApi _api;
  final Future<void> Function()? _onExpired;

  /// The IDs of the files and folders the app made in Drive that aren't in
  /// the trash, wherever the user moved them. Not those in the hidden app
  /// folder.
  Future<Set<String>> liveIds() => _call(() async {
    final ids = <String>{};
    String? page;
    do {
      final list = await _api.files.list(
        q: 'trashed = false',
        spaces: 'drive',
        pageSize: 1000,
        pageToken: page,
        $fields: 'nextPageToken, files(id)',
      );
      ids.addAll([for (final file in list.files ?? <drive.File>[]) file.id!]);
      page = list.nextPageToken;
    } while (page != null);
    return ids;
  });

  /// The ID of the file called [name] in the hidden app folder; null if
  /// there's none.
  Future<String?> findAppFile(String name) => _call(() async {
    final list = await _api.files.list(
      q: "name = '$name' and trashed = false",
      spaces: _appFolder,
      pageSize: 10,
      $fields: 'files(id)',
    );
    return list.files?.firstOrNull?.id;
  });

  /// What file [id] holds.
  Future<Uint8List> read(String id) => _call(() async {
    final media = await _api.files.get(
      id,
      downloadOptions: drive.DownloadOptions.fullMedia,
    ) as drive.Media;
    final bytes = BytesBuilder(copy: false);
    await media.stream.forEach(bytes.add);
    return bytes.takeBytes();
  });

  /// Downloads file [id] to a new file at [path]. Returns false if it's not
  /// in Drive any more.
  Future<bool> download(String id, String path) => _call(() async {
    final drive.Media media;
    try {
      media = await _api.files.get(
        id,
        downloadOptions: drive.DownloadOptions.fullMedia,
      ) as drive.Media;
    } on drive.DetailedApiRequestError catch (error) {
      if (error.status == 404) return false;
      rethrow;
    }
    await media.stream.pipe(File(path).openWrite());
    return true;
  });

  /// Makes a folder called [name] in folder [parent], or else at the top of
  /// My Drive, and returns its ID.
  Future<String> createFolder(String name, {String? parent}) => _call(() async {
    final folder = await _api.files.create(
      drive.File(
        name: name,
        mimeType: _folderType,
        parents: parent == null ? null : [parent],
      ),
      $fields: 'id',
    );
    return folder.id!;
  });

  Future<void> rename(String id, String name) =>
      _call(() => _api.files.update(drive.File(name: name), id, $fields: 'id'));

  /// Uploads the file at [path] as [name] in folder [parent], and returns
  /// its ID.
  Future<String> upload(
    String path, {
    required String name,
    required String parent,
    required String mimeType,
  }) => _call(() async {
    final file = File(path);
    final uploaded = await _api.files.create(
      drive.File(name: name, parents: [parent]),
      uploadMedia: drive.Media(
        file.openRead(),
        await file.length(),
        contentType: mimeType,
      ),
      uploadOptions: drive.UploadOptions.resumable,
      $fields: 'id',
    );
    return uploaded.id!;
  });

  /// Saves [bytes] as JSON called [name] in the hidden app folder, over
  /// file [id] if it's given and still there, and returns the file's ID.
  Future<String> writeAppFile(String name, Uint8List bytes, {String? id}) =>
      _call(() async {
        drive.Media media() => drive.Media(
          Stream.value(bytes),
          bytes.length,
          contentType: 'application/json',
        );
        if (id != null) {
          try {
            await _api.files.update(
              drive.File(),
              id,
              uploadMedia: media(),
              $fields: 'id',
            );
            return id;
          } on drive.DetailedApiRequestError catch (error) {
            if (error.status != 404) rethrow;
          }
        }
        final created = await _api.files.create(
          drive.File(name: name, parents: [_appFolder]),
          uploadMedia: media(),
          $fields: 'id',
        );
        return created.id!;
      });

  /// Moves file or folder [id] to the trash, where the user can still get
  /// it back for a while.
  Future<void> trash(String id) => _call(
    () => _ignoreMissing(
      () => _api.files.update(drive.File(trashed: true), id, $fields: 'id'),
    ),
  );

  /// Deletes file [id] for good.
  Future<void> delete(String id) =>
      _call(() => _ignoreMissing(() => _api.files.delete(id)));

  /// Frees the connection.
  void close() => _client.close();

  static Future<void> _ignoreMissing(Future<Object?> Function() request) async {
    try {
      await request();
    } on drive.DetailedApiRequestError catch (error) {
      if (error.status != 404) rethrow;
    }
  }

  /// Runs [request], turning what can go wrong into
  /// [DriveBackupException]s.
  Future<T> _call<T>(Future<T> Function() request) async {
    try {
      return await request();
    } on drive.DetailedApiRequestError catch (error) {
      if (error.status == 401) {
        await _onExpired?.call();
        throw DriveAccessExpired(error);
      }
      throw DriveBackupException(DriveBackupProblem.failed, error);
    } on drive.ApiRequestError catch (error) {
      throw DriveBackupException(DriveBackupProblem.failed, error);
    } on http.ClientException catch (error) {
      throw DriveBackupException(DriveBackupProblem.failed, error);
    } on IOException catch (error) {
      // Also what a Wi-Fi's sign-in page does to a safe connection.
      throw DriveBackupException(DriveBackupProblem.failed, error);
    } on TimeoutException catch (error) {
      throw DriveBackupException(DriveBackupProblem.failed, error);
    }
  }
}

/// Drive refused the user's permission as run out. Opening Drive again
/// gets a fresh one.
class DriveAccessExpired implements Exception {
  const DriveAccessExpired([this.cause]);

  final Object? cause;

  @override
  String toString() => 'DriveAccessExpired: $cause';
}
