import 'package:flutter/foundation.dart';

import '../../../data/repositories/cover_repository.dart';
import '../../../data/repositories/drive_backup_repository.dart';
import '../../../data/repositories/image_repository.dart';
import '../../../data/repositories/pdf_repository.dart';
import '../../../data/repositories/planner_repository.dart';
import '../../../data/repositories/recording_repository.dart';
import '../../../data/repositories/reminder_repository.dart';
import '../../../data/repositories/schedule_photo_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../domain/models/drive_backup.dart';
import '../../../domain/models/notebook_file.dart';

/// The restore screen: what the Google Drive backup holds, and bringing
/// the notebooks picked onto this phone.
class DriveRestoreViewModel extends ChangeNotifier {
  DriveRestoreViewModel({
    required this._driveBackupRepository,
    required this._settingsRepository,
    required this._plannerRepository,
    required this._reminderRepository,
    this._coverRepository,
    this._schedulePhotoRepository,
    required this._pdfRepository,
    required this._recordingRepository,
    required this._imageRepository,
  }) {
    load();
  }

  final DriveBackupRepository _driveBackupRepository;
  final SettingsRepository _settingsRepository;
  final PlannerRepository _plannerRepository;
  final ReminderRepository _reminderRepository;
  final CoverRepository? _coverRepository;
  final SchedulePhotoRepository? _schedulePhotoRepository;
  final PdfRepository _pdfRepository;
  final RecordingRepository _recordingRepository;
  final ImageRepository _imageRepository;
  bool _isDisposed = false;

  bool _isLoading = true;
  DriveBackupProblem? _problem;
  NotebookFileSummary _contents = const NotebookFileSummary([]);
  final _selected = <String>{};
  bool _withSettings = false;
  bool _isRestoring = false;
  int _done = 0;
  int _total = 0;

  bool get isLoading => _isLoading;

  /// Why the backup couldn't be read; null if it could.
  DriveBackupProblem? get problem => _problem;

  /// The notebooks in the backup, newest first.
  List<NotebookFileEntry> get notebooks => _contents.notebooks;

  /// Whether the backup holds the pen and color settings.
  bool get hasSettings => _contents.hasSettings;

  bool isSelected(String id) => _selected.contains(id);

  /// How many notebooks are picked.
  int get selectedCount => _selected.length;

  /// Whether the settings are picked too.
  bool get withSettings => _withSettings;

  /// The notebooks picked that are on this phone already.
  List<NotebookFileEntry> get selectedHere => [
    for (final notebook in notebooks)
      if (notebook.existing != null && _selected.contains(notebook.id))
        notebook,
  ];

  bool get isRestoring => _isRestoring;

  /// How many notebooks the restore running has brought, of [total].
  int get done => _done;

  int get total => _total;

  bool get canRestore =>
      !_isLoading &&
      !_isRestoring &&
      (_selected.isNotEmpty || (hasSettings && _withSettings));

  /// Reads what the backup holds. Picks what isn't on this phone, or is
  /// newer in the backup.
  Future<void> load() async {
    if (_isDisposed) return;
    _isLoading = true;
    _problem = null;
    notifyListeners();
    try {
      final contents = await _driveBackupRepository.contents();
      if (_isDisposed) return;
      _contents = contents;
      _selected
        ..clear()
        ..addAll([
          for (final notebook in contents.notebooks)
            if (_isNewer(notebook)) notebook.id,
        ]);
      // A phone with none of the backup's notebooks is likely a new one.
      _withSettings =
          contents.hasSettings &&
          contents.notebooks.every((notebook) => notebook.existing == null);
    } on DriveBackupException catch (error) {
      _problem = error.problem;
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      _problem = DriveBackupProblem.failed;
    }
    if (_isDisposed) return;
    _isLoading = false;
    notifyListeners();
  }

  /// Whether [notebook] isn't on this phone, or the backup's copy is newer.
  static bool _isNewer(NotebookFileEntry notebook) =>
      switch (notebook.existing) {
        final here? => notebook.updatedAt.isAfter(here.updatedAt),
        null => true,
      };

  void toggle(String id) {
    if (!_selected.remove(id)) _selected.add(id);
    notifyListeners();
  }

  void setWithSettings(bool withSettings) {
    _withSettings = withSettings;
    notifyListeners();
  }

  /// Restores the notebooks picked, and the settings if picked, and adds
  /// the backup's stickers that aren't here. Notebooks on this phone
  /// already are replaced, or kept along with them, as [existing] says.
  /// Returns how many notebooks were restored, whether the settings were,
  /// and how many stickers were added. Throws [DriveBackupException] if it
  /// fails; what was restored by then stays.
  Future<({int notebooks, bool settings, int stickers})> restore({
    required ExistingNotebooks existing,
  }) async {
    _isRestoring = true;
    _done = 0;
    _total = _selected.length;
    notifyListeners();
    try {
      final restored = await _driveBackupRepository.restore(
        {..._selected},
        existing: existing,
        withSettings: hasSettings && _withSettings,
        onProgress: (done) {
          _done = done;
          if (!_isDisposed) notifyListeners();
        },
      );
      final settings = restored.settings;
      if (settings != null) {
        await _settingsRepository.restoreUserSettings(
          settings,
          covers: _coverRepository,
          schedulePhotos: _schedulePhotoRepository,
        );
        _reminderRepository.moveOn(_plannerRepository, restored: true);
      }
      return (
        notebooks: restored.notebooks.length,
        settings: settings != null,
        stickers: restored.stickers,
      );
    } finally {
      // Replaced notebooks leave their files behind.
      await _deleteUnusedFiles();
      _isRestoring = false;
      if (!_isDisposed) notifyListeners();
    }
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
        library: 'backup',
      ),
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    super.dispose();
  }
}
