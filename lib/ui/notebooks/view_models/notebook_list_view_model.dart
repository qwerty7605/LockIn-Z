import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/drive_backup_repository.dart';
import '../../../data/repositories/image_repository.dart';
import '../../../data/repositories/notebook_file_repository.dart';
import '../../../data/repositories/notebook_repository.dart';
import '../../../data/repositories/pdf_repository.dart';
import '../../../data/repositories/phone_folder_repository.dart';
import '../../../data/repositories/recording_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../domain/models/drive_backup.dart';
import '../../../domain/models/notebook.dart';
import '../../../domain/models/notebook_file.dart';

/// State and actions for the notebook list. Follows the database, so the list
/// updates by itself after every change.
class NotebookListViewModel extends ChangeNotifier {
  NotebookListViewModel({
    required this._notebookRepository,
    required this._pdfRepository,
    required this._recordingRepository,
    required this._imageRepository,
    required this._notebookFileRepository,
    required this._settingsRepository,
    required this._driveBackupRepository,
    required this._phoneFolderRepository,
  }) {
    _subscription = _notebookRepository.watchNotebooks().listen(
      (notebooks) {
        // The first load checks at once for what changed while away.
        _scheduleBackupCheck(_isLoading ? Duration.zero : backupDelay);
        _scheduleFolderUpdate(_isLoading ? Duration.zero : folderDelay);
        _notebooks = notebooks;
        _isLoading = false;
        _hasError = false;
        notifyListeners();
      },
      onError: (Object error, StackTrace stackTrace) {
        _report(error, stackTrace);
        _isLoading = false;
        _hasError = true;
        notifyListeners();
      },
    );
    _openedSubscription = _notebookFileRepository.filesOpened.listen((_) {
      _fileWaiting = true;
      notifyListeners();
    });
    // The mode may have changed, or a backup started or ended.
    _backupSubscription = _driveBackupRepository.changes.listen((_) {
      notifyListeners();
      unawaited(_checkBackup(mayBackUp: false));
    });
  }

  /// How long an automatic backup waits after the last change, so it
  /// doesn't run while the user writes.
  static const backupDelay = Duration(minutes: 1);

  /// How long the copies in the phone's folder wait after the last change.
  static const folderDelay = Duration(seconds: 3);

  final NotebookRepository _notebookRepository;
  final PdfRepository _pdfRepository;
  final RecordingRepository _recordingRepository;
  final ImageRepository _imageRepository;
  final NotebookFileRepository _notebookFileRepository;
  final SettingsRepository _settingsRepository;
  final DriveBackupRepository _driveBackupRepository;
  final PhoneFolderRepository _phoneFolderRepository;
  late final StreamSubscription<List<Notebook>> _subscription;
  late final StreamSubscription<void> _openedSubscription;
  late final StreamSubscription<void> _backupSubscription;
  Timer? _backupTimer;
  Timer? _folderTimer;
  bool _offersBackup = false;
  bool _backupOfferDismissed = false;

  List<Notebook> _notebooks = const [];
  bool _isLoading = true;
  bool _hasError = false;
  bool _isImporting = false;
  bool _isExporting = false;

  // The app may have been opened with a file.
  bool _fileWaiting = true;
  bool _isDisposed = false;

  /// Most recently edited first.
  List<Notebook> get notebooks => _notebooks;
  bool get isLoading => _isLoading;
  bool get hasError => _hasError;

  /// Whether a PDF or notebook file is being imported.
  bool get isImporting => _isImporting;

  /// Whether a notebook file is being made.
  bool get isExporting => _isExporting;

  Future<Notebook> createNotebook(String title) =>
      _notebookRepository.createNotebook(title);

  Future<void> renameNotebook(String id, String title) =>
      _notebookRepository.renameNotebook(id, title);

  /// Makes a notebook from the PDF at [path], named after [fileName], with
  /// one page per PDF page. Returns null if the file isn't a PDF the app
  /// can read: damaged, or locked with a password.
  Future<Notebook?> importPdf(String path, {required String fileName}) async {
    _isImporting = true;
    notifyListeners();
    try {
      return await _pdfRepository.importPdf(path, fileName: fileName);
    } on PdfImportException {
      return null;
    } finally {
      _isImporting = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  /// Writes notebook [id] to a notebook file to share, and returns the
  /// file's path. Recordings cut off by a crash are finished first, so
  /// they go with it. Returns null while another file is being made.
  Future<String?> exportNotebook(String id) async {
    if (_isExporting) return null;
    _isExporting = true;
    notifyListeners();
    try {
      try {
        await _recordingRepository.finishCutOff(id);
      } catch (error, stackTrace) {
        // The finished recordings still go with it.
        _report(error, stackTrace);
      }
      return await _notebookFileRepository.exportNotebook(id);
    } finally {
      _isExporting = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  /// Writes every notebook and the user's settings to a backup file to
  /// share, and returns its path. Recordings cut off by a crash are
  /// finished first, so they go with it. Returns null while another file
  /// is being made.
  Future<String?> backUpEverything() async {
    if (_isExporting) return null;
    _isExporting = true;
    notifyListeners();
    try {
      try {
        await _recordingRepository.finishCutOff();
      } catch (error, stackTrace) {
        // The finished recordings still go with it.
        _report(error, stackTrace);
      }
      return await _notebookFileRepository.exportEverything(
        settings: await _settingsRepository.userSettings(),
      );
    } finally {
      _isExporting = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  /// Whether the user still has to be asked for what the app uses on their
  /// device.
  Future<bool> needsPermissions() async {
    try {
      return !await _settingsRepository.askedForPermissions();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      return false;
    }
  }

  /// Whether to ask now if the user wants Google Drive backup at all. True
  /// only once, and only if this build of the app can sign in to Google and
  /// no account is connected yet.
  Future<bool> takeDriveQuestion() async {
    if (!_driveBackupRepository.isAvailable) return false;
    try {
      if (await _settingsRepository.askedAboutDrive()) return false;
      await _settingsRepository.setAskedAboutDrive();
      return await _driveBackupRepository.account() == null;
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      return false;
    }
  }

  /// Whether to offer backing up to Google Drive: the user asked to be
  /// asked, and notebooks changed since the last backup.
  bool get offersBackup => _offersBackup;

  /// Whether a Google Drive backup is running.
  bool get isBackingUp => _driveBackupRepository.isBackingUp;

  /// Backs up to Google Drive now, as offered. Throws
  /// [DriveBackupException] if it fails.
  Future<void> backUpNow() async {
    _offersBackup = false;
    notifyListeners();
    await _driveBackupRepository.backUp(
      settings: await _settingsRepository.userSettings(),
    );
  }

  /// Stops offering to back up until the app starts again.
  void dismissBackupOffer() {
    _backupOfferDismissed = true;
    _offersBackup = false;
    notifyListeners();
  }

  /// The user left the app: copies what changed to the phone's folder at
  /// once, and backs it up if backups are automatic.
  Future<void> appPaused() async {
    _backupTimer?.cancel();
    await updatePhoneFolder();
    await _checkBackup();
  }

  void _scheduleFolderUpdate(Duration delay) {
    _folderTimer?.cancel();
    _folderTimer = Timer(delay, updatePhoneFolder);
  }

  /// Brings the copies in the phone's folder up to date.
  Future<void> updatePhoneFolder() async {
    _folderTimer?.cancel();
    if (_isDisposed) return;
    try {
      await _phoneFolderRepository.update();
    } catch (error, stackTrace) {
      // Tried again after the next change.
      _report(error, stackTrace);
    }
  }

  void _scheduleBackupCheck(Duration delay) {
    _backupTimer?.cancel();
    _backupTimer = Timer(delay, _checkBackup);
  }

  /// Offers to back up what changed, or backs it up if backups are
  /// automatic, the network allows, and [mayBackUp].
  Future<void> _checkBackup({bool mayBackUp = true}) async {
    if (_isDisposed || _driveBackupRepository.isBackingUp) return;
    try {
      final mode = await _driveBackupRepository.mode();
      final settings = await _settingsRepository.userSettings();
      final changed =
          mode != DriveBackupMode.off &&
          await _driveBackupRepository.hasChanges(settings: settings);
      if (_isDisposed) return;
      final offers =
          changed && mode == DriveBackupMode.ask && !_backupOfferDismissed;
      if (offers != _offersBackup) {
        _offersBackup = offers;
        notifyListeners();
      }
      if (mayBackUp &&
          changed &&
          mode == DriveBackupMode.automatic &&
          await _driveBackupRepository.isOnUnmeteredNetwork()) {
        await _driveBackupRepository.backUp(settings: settings);
      }
    } on DriveBackupException {
      // Offline, or the account needs connecting again: tried again after
      // the next change, and the backup screen shows when it last worked.
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  /// Whether another app opened a file with this one, to import. Take it
  /// with [takeOpenedFile].
  bool get hasOpenedFile => _fileWaiting;

  /// Copies the file another app opened with this one into the app, and
  /// returns it; null if there's none.
  Future<OpenedFile?> takeOpenedFile() {
    _fileWaiting = false;
    return _notebookFileRepository.takeOpenedFile();
  }

  /// Reads which notebooks the notebook file at [path] holds, and which of
  /// them are here already. Throws [NotebookFileException] if it can't be
  /// imported.
  Future<NotebookFileSummary> readNotebookFile(String path) =>
      _notebookFileRepository.readSummary(path);

  /// Imports the notebooks in the notebook file at [path], and returns
  /// them. Those here already are replaced, or kept along with the copies,
  /// as [existing] says. A backup's settings are restored too. Throws
  /// [NotebookFileException] if the file can't be imported.
  Future<List<Notebook>> importNotebookFile(
    String path, {
    required ExistingNotebooks existing,
  }) async {
    _isImporting = true;
    notifyListeners();
    try {
      // Read first, so damaged settings stop the import before it starts.
      final settings = await _notebookFileRepository.readSettings(path);
      final notebooks = await _notebookFileRepository.importFile(
        path,
        existing: existing,
      );
      if (settings != null) {
        await _settingsRepository.restoreUserSettings(settings);
      }
      // Replaced notebooks leave their files behind.
      await _deleteUnusedFiles();
      return notebooks;
    } finally {
      _isImporting = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  /// Deletes the notebook, then the PDFs, recordings and images no notebook
  /// uses any more.
  Future<void> deleteNotebook(String id) async {
    await _notebookRepository.deleteNotebook(id);
    await _deleteUnusedFiles();
  }

  Future<void> _deleteUnusedFiles() async {
    for (final deleteUnusedFiles in [
      _pdfRepository.deleteUnusedFiles,
      _recordingRepository.deleteUnusedFiles,
      _imageRepository.deleteUnusedFiles,
    ]) {
      try {
        await deleteUnusedFiles();
      } catch (error, stackTrace) {
        // The next cleanup will try the files again.
        _report(error, stackTrace);
      }
    }
  }

  static void _report(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'notebooks',
      ),
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    _subscription.cancel();
    _openedSubscription.cancel();
    _backupSubscription.cancel();
    _backupTimer?.cancel();
    _folderTimer?.cancel();
    super.dispose();
  }
}
