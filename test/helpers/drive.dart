import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:lockin_z/data/services/drive_files.dart';
import 'package:lockin_z/data/services/google_account.dart';
import 'package:lockin_z/data/services/network_status.dart';
import 'package:lockin_z/data/services/staging_folder.dart';
import 'package:lockin_z/domain/models/drive_backup.dart';

/// A file or folder in [FakeDrive].
class FakeDriveFile {
  FakeDriveFile(
    this.name, {
    this.parent,
    this.isFolder = false,
    this.isAppFile = false,
    this.bytes,
    this.source,
  });

  String name;
  final String? parent;
  final bool isFolder;

  /// Whether it's in the hidden app folder.
  final bool isAppFile;
  bool trashed = false;

  /// What an app file holds.
  Uint8List? bytes;

  /// The path an uploaded file came from.
  final String? source;

  Object? get json => jsonDecode(utf8.decode(bytes!));
}

/// A Google Drive in memory.
class FakeDrive implements DriveFiles {
  final files = <String, FakeDriveFile>{};
  var _lastId = 0;

  /// The names of the files uploaded, in order.
  final uploads = <String>[];

  /// The files downloaded: the Drive ID of each, by the path it went to.
  final downloads = <String, String>{};

  /// What the next request throws, if anything.
  Object? error;

  final _failures = <String, Object>{};

  var closed = 0;

  /// Makes the next read or download of the file called [name] throw
  /// [error].
  void failOnce(String name, Object error) => _failures[name] = error;

  void _failFor(String id) {
    if (_failures.remove(files[id]?.name) case final error?) throw error;
  }

  String _add(FakeDriveFile file) {
    final id = 'drive${++_lastId}';
    files[id] = file;
    return id;
  }

  void _fail() {
    if (error case final error?) {
      this.error = null;
      throw error;
    }
  }

  /// The ID of the one file or folder called [name], not in the trash.
  String idOf(String name, {String? parent}) => files.entries
      .singleWhere(
        (file) =>
            file.value.name == name &&
            !file.value.trashed &&
            (parent == null || file.value.parent == parent),
      )
      .key;

  /// What app file [name] holds, as JSON.
  Map<String, Object?> appJson(String name) =>
      files[idOf(name)]!.json! as Map<String, Object?>;

  @override
  Future<Set<String>> liveIds() async {
    _fail();
    return {
      for (final MapEntry(:key, :value) in files.entries)
        if (!value.trashed && !value.isAppFile) key,
    };
  }

  @override
  Future<String?> findAppFile(String name) async {
    _fail();
    for (final MapEntry(:key, :value) in files.entries) {
      if (value.isAppFile && value.name == name) return key;
    }
    return null;
  }

  @override
  Future<Uint8List> read(String id) async {
    _fail();
    _failFor(id);
    return files[id]!.bytes!;
  }

  @override
  Future<bool> download(String id, String path) async {
    _fail();
    _failFor(id);
    if (!files.containsKey(id)) return false;
    downloads[path] = id;
    // Files uploaded from real ones, in tests that keep files.
    if (files[id]!.source case final source? when File(source).existsSync()) {
      File(path).parent.createSync(recursive: true);
      File(source).copySync(path);
    }
    return true;
  }

  @override
  Future<String> createFolder(String name, {String? parent}) async {
    _fail();
    return _add(FakeDriveFile(name, parent: parent, isFolder: true));
  }

  @override
  Future<void> rename(String id, String name) async {
    _fail();
    files[id]!.name = name;
  }

  @override
  Future<String> upload(
    String path, {
    required String name,
    required String parent,
    required String mimeType,
  }) async {
    _fail();
    uploads.add(name);
    return _add(FakeDriveFile(name, parent: parent, source: path));
  }

  @override
  Future<String> writeAppFile(
    String name,
    Uint8List bytes, {
    String? id,
  }) async {
    _fail();
    if (files[id] case final file?) {
      file.bytes = bytes;
      return id!;
    }
    return _add(FakeDriveFile(name, isAppFile: true, bytes: bytes));
  }

  @override
  Future<void> trash(String id) async {
    _fail();
    files[id]?.trashed = true;
  }

  @override
  Future<void> delete(String id) async {
    _fail();
    files.remove(id);
  }

  @override
  void close() => closed++;
}

/// A Google account that signs in at once, to [drive].
class FakeGoogleAccount implements GoogleAccount {
  FakeGoogleAccount({FakeDrive? drive, this.isAvailable = true})
    : drive = drive ?? FakeDrive();

  static const student = DriveAccount(
    email: 'student@example.com',
    name: 'Student',
  );

  FakeDrive drive;

  @override
  final bool isAvailable;

  /// The account connected, if any.
  DriveAccount? signedIn;

  /// Who the user picks when asked; null to cancel.
  DriveAccount? picks = student;

  /// Whether Drive needs the user to connect again.
  bool expired = false;

  var opened = 0;

  @override
  Future<DriveAccount?> restore() async => signedIn;

  @override
  Future<DriveAccount?> connect() async => signedIn = picks;

  @override
  Future<void> disconnect() async => signedIn = null;

  @override
  Future<DriveFiles?> openDrive() async {
    if (signedIn == null || expired) return null;
    opened++;
    return drive;
  }
}

/// A network that's always [unmetered], or not.
class FakeNetworkStatus implements NetworkStatus {
  bool unmetered = true;

  @override
  Future<bool> isUnmetered() async => unmetered;
}

/// A staging folder that makes no folder.
class MemoryStagingFolder implements StagingFolder {
  var deleted = 0;

  @override
  Future<String> create() async => '/downloads';

  @override
  Future<void> delete() async => deleted++;
}
