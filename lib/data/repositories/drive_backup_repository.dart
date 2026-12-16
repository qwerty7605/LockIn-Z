import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';

import '../../domain/models/drive_backup.dart';
import '../database/app_database.dart';
import '../database/notebook_data.dart';
import '../services/drive_files.dart';
import '../services/google_account.dart';
import '../services/network_status.dart';
import '../services/pdf_store.dart';
import '../services/recording_store.dart';

/// Backs notebooks up to the user's own Google Drive.
///
/// PDFs and recordings go where the user can see them: a `Lock In Z` folder
/// with a folder for each notebook, named after it, holding its PDFs under
/// their own names and a `Recordings` folder with a file for each
/// recording, named by when it started. The rest goes to the app's hidden
/// folder in Drive:
/// - `backup.json`: `type` "lockinz-drive"; `version` and
///   `minReaderVersion`, as in notebook files; `updatedAt`; `folderId`, the
///   Drive ID of the `Lock In Z` folder; `settingsFileId`; and `notebooks`,
///   each with its `id`, `title`, `updatedAt`, `dataFileId`, `folderId`,
///   `recordingsFolderId`, and its `pdfs` and `recordings`, each with its
///   `id` and the `fileId` of its file in Drive.
/// - `notebook-<id>.json`: each notebook, as notebook files hold it (see
///   NotebookFileRepository).
/// - `settings.json`: the settings, as backup files hold them.
///
/// Files are tracked by their Drive IDs, so renaming or moving them in
/// Drive breaks nothing, and one deleted there is uploaded again. PDFs and
/// recordings never change, so each is uploaded once; a notebook's data is
/// uploaded again when it changed. A notebook deleted here leaves the
/// backup too, its folder going to Drive's trash, where it can be got back
/// for a while. Notebooks backed up from another phone stay, and one
/// changed on another phone since this one backed it up is left as it is.
class DriveBackupRepository {
  DriveBackupRepository(
    this._db,
    this._pdfStore,
    this._recordingStore, {
    required this._account,
    this._network = const NetworkStatus(),
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  /// The format backups are written in; see NotebookFileRepository.version.
  static const version = 1;
  static const minReaderVersion = 1;

  /// The name of the folder the user sees.
  static const folderName = 'Lock In Z';

  static const _type = 'lockinz-drive';
  static const _manifestName = 'backup.json';
  static const _settingsName = 'settings.json';
  static const _recordingsFolderName = 'Recordings';
  static const _modeKey = 'drive_backup_mode';
  static const _stateKey = 'drive_backup';

  final AppDatabase _db;
  final PdfStore _pdfStore;
  final RecordingStore _recordingStore;
  final GoogleAccount _account;
  final NetworkStatus _network;
  final DateTime Function() _clock;

  final _changes = StreamController<void>.broadcast();
  Future<void> _busy = Future.value();
  bool _isBackingUp = false;

  /// Whether this build of the app can back up to Drive.
  bool get isAvailable => _account.isAvailable;

  /// Whether a backup is running.
  bool get isBackingUp => _isBackingUp;

  /// Fires when a backup starts or ends, or the account or mode changes.
  Stream<void> get changes => _changes.stream;

  /// The connected account, signed in again without asking; null if none.
  /// When Google can't be reached, such as offline, the account connected
  /// last, by its email only.
  Future<DriveAccount?> account() async {
    final state = await _readState();
    if (state == null) return null;
    final account = await _account.restore();
    if (account == null) return DriveAccount(email: state.account);
    if (account.email != state.account) {
      // Another account's Drive: its backup starts afresh.
      await _writeState(_State(account: account.email));
    }
    return account;
  }

  /// Asks the user to pick a Google account and let the app use Drive, and
  /// returns it; null if they cancel. Throws [DriveBackupException] if it
  /// fails.
  Future<DriveAccount?> connect() => _oneAtATime(() async {
    final account = await _account.connect();
    if (account == null) return null;
    if ((await _readState())?.account != account.email) {
      await _writeState(_State(account: account.email));
    }
    _changes.add(null);
    return account;
  });

  /// Signs out of Google, takes back the app's permission to use Drive,
  /// and stops backing up. What's in Drive stays.
  Future<void> disconnect() => _oneAtATime(() async {
    await _account.disconnect();
    await (_db.delete(
      _db.settings,
    )..where((row) => row.key.equals(_stateKey))).go();
    await _write(_modeKey, DriveBackupMode.off.name);
    _changes.add(null);
  });

  /// When notebooks are backed up.
  Future<DriveBackupMode> mode() async => switch (await _read(_modeKey)) {
    final String name =>
      DriveBackupMode.values.asNameMap()[name] ?? DriveBackupMode.off,
    _ => DriveBackupMode.off,
  };

  Future<void> setMode(DriveBackupMode mode) async {
    await _write(_modeKey, mode.name);
    _changes.add(null);
  }

  /// When the last backup finished; null if there's been none.
  Future<DateTime?> lastBackup() async => (await _readState())?.lastBackup;

  /// Whether an account is connected and anything changed since the last
  /// backup: notebooks or [settings]. Checks without going online.
  Future<bool> hasChanges({required Map<String, Object?> settings}) async {
    final state = await _readState();
    if (state == null) return false;
    final notebooks = await _db.select(_db.notebooks).get();
    if (state.lastBackup == null) return notebooks.isNotEmpty;
    if (notebooks.length != state.notebooks.length) return true;
    for (final notebook in notebooks) {
      if (state.notebooks[notebook.id] != jsonTime(notebook.updatedAt)) {
        return true;
      }
    }
    return state.settings != jsonEncode(settings);
  }

  /// Whether the device is on a network that doesn't charge by the
  /// megabyte, for automatic backups.
  Future<bool> isOnUnmeteredNetwork() => _network.isUnmetered();

  /// Backs up every notebook and [settings]. One backup runs at a time; a
  /// second waits for the first. Throws [DriveBackupException] if it fails.
  Future<void> backUp({required Map<String, Object?> settings}) =>
      _oneAtATime(() async {
        _isBackingUp = true;
        _changes.add(null);
        try {
          try {
            await _backUpOnce(settings);
          } on DriveAccessExpired {
            // Opening Drive again gets a fresh permission.
            await _backUpOnce(settings);
          }
        } on DriveAccessExpired catch (error) {
          throw DriveBackupException(DriveBackupProblem.notConnected, error);
        } finally {
          _isBackingUp = false;
          _changes.add(null);
        }
      });

  Future<void> _backUpOnce(Map<String, Object?> settings) async {
    final state = await _readState();
    if (state == null) {
      throw const DriveBackupException(DriveBackupProblem.notConnected);
    }
    final drive =
        await _account.openDrive() ??
        (throw const DriveBackupException(DriveBackupProblem.notConnected));
    try {
      final manifestId = await drive.findAppFile(_manifestName);
      final remote = manifestId == null
          ? null
          : _Manifest.read(await drive.read(manifestId));
      final live = await drive.liveIds();

      var folderId = remote?.folderId;
      if (folderId == null || !live.contains(folderId)) {
        folderId = await drive.createFolder(folderName);
      }
      final entries = {
        for (final entry in remote?.notebooks ?? const <_Entry>[])
          entry.id: entry,
      };
      final notebooks =
          await (_db.select(_db.notebooks)..orderBy([
                (row) => OrderingTerm(expression: row.createdAt),
                (row) => OrderingTerm(expression: row.id),
              ]))
              .get();
      final here = {for (final notebook in notebooks) notebook.id};

      // Deleted here since this phone backed them up.
      for (final id in state.notebooks.keys) {
        if (here.contains(id)) continue;
        final entry = entries.remove(id);
        if (entry == null) continue;
        if (live.contains(entry.folderId)) await drive.trash(entry.folderId);
        await drive.delete(entry.dataFileId);
      }

      final keptPdfs = await _pdfStore.fileIds();
      final keptAudio = await _recordingStore.finishedIds();
      for (final notebook in notebooks) {
        final entry = entries[notebook.id];
        // Changed on another phone since: that copy is newer.
        if (entry != null && entry.updatedAt.isAfter(notebook.updatedAt)) {
          continue;
        }
        entries[notebook.id] = await _backUpNotebook(
          drive,
          notebook,
          entry,
          folderId: folderId,
          live: live,
          keptPdfs: keptPdfs,
          keptAudio: keptAudio,
        );
      }

      final settingsJson = jsonEncode(settings);
      var settingsFileId = remote?.settingsFileId;
      if (settingsFileId == null || state.settings != settingsJson) {
        settingsFileId = await drive.writeAppFile(
          _settingsName,
          utf8.encode(settingsJson),
          id: settingsFileId,
        );
      }

      final now = _clock();
      await drive.writeAppFile(
        _manifestName,
        _Manifest(
          updatedAt: now,
          folderId: folderId,
          settingsFileId: settingsFileId,
          notebooks: entries.values.toList(),
        ).toJson(),
        id: manifestId,
      );
      await _writeState(
        _State(
          account: state.account,
          lastBackup: now,
          settings: settingsJson,
          notebooks: {
            for (final notebook in notebooks)
              notebook.id: jsonTime(notebook.updatedAt),
          },
        ),
      );
    } finally {
      drive.close();
    }
  }

  /// Backs up [notebook], whose last backup is [entry], if any, and returns
  /// what the backup now holds of it.
  Future<_Entry> _backUpNotebook(
    DriveFiles drive,
    NotebookRow notebook,
    _Entry? entry, {
    required String folderId,
    required Set<String> live,
    required Set<String> keptPdfs,
    required Set<String> keptAudio,
  }) async {
    var notebookFolderId = entry?.folderId;
    if (notebookFolderId == null || !live.contains(notebookFolderId)) {
      notebookFolderId = await drive.createFolder(
        notebook.title,
        parent: folderId,
      );
    } else if (entry!.title != notebook.title) {
      await drive.rename(notebookFolderId, notebook.title);
    }

    final pdfFiles = await (_db.select(
      _db.pdfFiles,
    )..where((row) => row.notebookId.equals(notebook.id))).get();
    final pdfs = <String, String>{};
    for (final pdf in pdfFiles) {
      final uploaded = entry?.pdfs[pdf.id];
      if (uploaded != null && live.contains(uploaded)) {
        pdfs[pdf.id] = uploaded;
      } else if (keptPdfs.contains(pdf.id)) {
        pdfs[pdf.id] = await drive.upload(
          await _pdfStore.pathOf(pdf.id),
          name: pdf.name,
          parent: notebookFolderId,
          mimeType: 'application/pdf',
        );
      }
    }

    final finished =
        await (_db.select(_db.recordings)..where(
              (row) =>
                  row.notebookId.equals(notebook.id) &
                  row.durationMs.isNotNull(),
            ))
            .get();
    var recordingsFolderId = entry?.recordingsFolderId;
    final recordings = <String, String>{};
    for (final recording in finished) {
      if (!keptAudio.contains(recording.id)) continue;
      final uploaded = entry?.recordings[recording.id];
      if (uploaded != null && live.contains(uploaded)) {
        recordings[recording.id] = uploaded;
        continue;
      }
      if (recordingsFolderId == null || !live.contains(recordingsFolderId)) {
        recordingsFolderId = await drive.createFolder(
          _recordingsFolderName,
          parent: notebookFolderId,
        );
      }
      recordings[recording.id] = await drive.upload(
        await _recordingStore.pathOf(recording.id),
        name: recordingFileName(recording.startedAt),
        parent: recordingsFolderId,
        mimeType: 'audio/mp4',
      );
    }

    // Deleted here, so out of the backup too.
    for (final MapEntry(key: id, value: fileId) in [
      ...?entry?.pdfs.entries,
      ...?entry?.recordings.entries,
    ]) {
      if (!pdfs.containsKey(id) &&
          !recordings.containsKey(id) &&
          live.contains(fileId)) {
        await drive.trash(fileId);
      }
    }

    var dataFileId = entry?.dataFileId;
    if (entry == null || notebook.updatedAt.isAfter(entry.updatedAt)) {
      final data = await NotebookData.read(_db, notebook, withAudio: keptAudio);
      dataFileId = await drive.writeAppFile(
        'notebook-${notebook.id}.json',
        data.toJson(),
        id: dataFileId,
      );
    }
    return _Entry(
      id: notebook.id,
      title: notebook.title,
      updatedAt: notebook.updatedAt,
      dataFileId: dataFileId!,
      folderId: notebookFolderId,
      recordingsFolderId: recordingsFolderId,
      pdfs: pdfs,
      recordings: recordings,
    );
  }

  /// The name of the file of a recording started at [startedAt], in local
  /// time, such as `2026-12-16 09-30-05.m4a`.
  static String recordingFileName(DateTime startedAt) {
    final time = startedAt.toLocal();
    String two(int number) => '$number'.padLeft(2, '0');
    return '${time.year}-${two(time.month)}-${two(time.day)} '
        '${two(time.hour)}-${two(time.minute)}-${two(time.second)}.m4a';
  }

  Future<_State?> _readState() async {
    final json = await _read(_stateKey);
    return json is Map<String, Object?> ? _State.fromJson(json) : null;
  }

  Future<void> _writeState(_State state) => _write(_stateKey, state.toJson());

  Future<Object?> _read(String key) async {
    final row = await (_db.select(
      _db.settings,
    )..where((row) => row.key.equals(key))).getSingleOrNull();
    return row == null ? null : jsonDecode(row.value);
  }

  Future<void> _write(String key, Object? value) => _db
      .into(_db.settings)
      .insertOnConflictUpdate(SettingRow(key: key, value: jsonEncode(value)));

  Future<T> _oneAtATime<T>(Future<T> Function() task) {
    final result = _busy.then((_) => task());
    _busy = result.then<void>((_) {}, onError: (_) {});
    return result;
  }
}

/// What this phone knows of its backups, kept with the settings: the
/// account they go to, and what was backed up last.
class _State {
  _State({
    required this.account,
    this.lastBackup,
    this.settings,
    this.notebooks = const {},
  });

  factory _State.fromJson(Map<String, Object?> json) => _State(
    account: json['account'] as String? ?? '',
    lastBackup: switch (json['lastBackup']) {
      final String time => DateTime.tryParse(time),
      _ => null,
    },
    settings: json['settings'] as String?,
    notebooks: {
      if (json['notebooks'] case final Map<String, Object?> notebooks)
        for (final MapEntry(:key, :value) in notebooks.entries)
          if (value is String) key: value,
    },
  );

  /// The account's email address.
  final String account;
  final DateTime? lastBackup;

  /// The settings backed up, as JSON.
  final String? settings;

  /// When each notebook backed up had last changed, by ID.
  final Map<String, String> notebooks;

  Map<String, Object?> toJson() => {
    'account': account,
    'lastBackup': lastBackup == null ? null : jsonTime(lastBackup!),
    'settings': settings,
    'notebooks': notebooks,
  };
}

/// `backup.json`: what the backup holds, and where in Drive.
class _Manifest {
  _Manifest({
    required this.updatedAt,
    required this.folderId,
    required this.settingsFileId,
    required this.notebooks,
  });

  /// Throws [DriveBackupException] if [bytes] can't be read.
  factory _Manifest.read(Uint8List bytes) {
    try {
      final json = CheckedJson.decode(bytes);
      if (json.string('type') != DriveBackupRepository._type) {
        throw const FormatException('Not a backup');
      }
      final readable =
          json.integerOrNull('minReaderVersion') ?? json.integer('version');
      if (readable > DriveBackupRepository.version) {
        throw DriveBackupException(
          DriveBackupProblem.tooNew,
          'Needs format $readable',
        );
      }
      Map<String, String> files(CheckedJson notebook, String key) => {
        for (final file in notebook.objects(key))
          file.id('id'): _driveId(file, 'fileId'),
      };
      return _Manifest(
        updatedAt: json.time('updatedAt'),
        folderId: _driveId(json, 'folderId'),
        settingsFileId: _driveIdOrNull(json, 'settingsFileId'),
        notebooks: [
          for (final notebook in json.objects('notebooks'))
            _Entry(
              id: notebook.id('id'),
              title: notebook.string('title'),
              updatedAt: notebook.time('updatedAt'),
              dataFileId: _driveId(notebook, 'dataFileId'),
              folderId: _driveId(notebook, 'folderId'),
              recordingsFolderId: _driveIdOrNull(
                notebook,
                'recordingsFolderId',
              ),
              pdfs: files(notebook, 'pdfs'),
              recordings: files(notebook, 'recordings'),
            ),
        ],
      );
    } on FormatException catch (error) {
      throw DriveBackupException(DriveBackupProblem.failed, error);
    }
  }

  final DateTime updatedAt;
  final String? folderId;
  final String? settingsFileId;
  final List<_Entry> notebooks;

  Uint8List toJson() => utf8.encode(
    jsonEncode({
      'type': DriveBackupRepository._type,
      'version': DriveBackupRepository.version,
      'minReaderVersion': DriveBackupRepository.minReaderVersion,
      'updatedAt': jsonTime(updatedAt),
      'folderId': folderId,
      'settingsFileId': settingsFileId,
      'notebooks': [
        for (final notebook in notebooks)
          {
            'id': notebook.id,
            'title': notebook.title,
            'updatedAt': jsonTime(notebook.updatedAt),
            'dataFileId': notebook.dataFileId,
            'folderId': notebook.folderId,
            'recordingsFolderId': notebook.recordingsFolderId,
            'pdfs': [
              for (final MapEntry(:key, :value) in notebook.pdfs.entries)
                {'id': key, 'fileId': value},
            ],
            'recordings': [
              for (final MapEntry(:key, :value) in notebook.recordings.entries)
                {'id': key, 'fileId': value},
            ],
          },
      ],
    }),
  );

  static final _driveIdPattern = RegExp(r'^[A-Za-z0-9_-]+$');

  static String _driveId(CheckedJson json, String key) {
    final id = json.string(key);
    if (!_driveIdPattern.hasMatch(id)) throw FormatException('$key: $id');
    return id;
  }

  static String? _driveIdOrNull(CheckedJson json, String key) =>
      json.stringOrNull(key) == null ? null : _driveId(json, key);
}

/// A notebook in a backup.
class _Entry {
  _Entry({
    required this.id,
    required this.title,
    required this.updatedAt,
    required this.dataFileId,
    required this.folderId,
    required this.recordingsFolderId,
    required this.pdfs,
    required this.recordings,
  });

  final String id;
  final String title;

  /// When the notebook backed up had last changed.
  final DateTime updatedAt;
  final String dataFileId;
  final String folderId;
  final String? recordingsFolderId;

  /// The Drive IDs of its PDFs' and recordings' files, by their IDs.
  final Map<String, String> pdfs;
  final Map<String, String> recordings;
}
