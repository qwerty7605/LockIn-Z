import 'package:flutter/foundation.dart';

import '../../../data/repositories/cover_repository.dart';
import '../../../data/repositories/image_repository.dart';
import '../../../data/repositories/pdf_repository.dart';
import '../../../data/repositories/planner_repository.dart';
import '../../../data/repositories/recording_repository.dart';
import '../../../data/repositories/reminder_repository.dart';
import '../../../data/repositories/schedule_photo_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../domain/models/notebook_file.dart';
import '../../../domain/models/restored_backup.dart';

/// A restore screen: what a backup holds, and bringing what's picked onto
/// this device. The screens differ in where the backup is, and [P] says what
/// can go wrong there.
abstract class RestoreViewModel<P extends Object> extends ChangeNotifier {
  RestoreViewModel({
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

  final SettingsRepository _settingsRepository;
  final PlannerRepository _plannerRepository;
  final ReminderRepository _reminderRepository;
  final CoverRepository? _coverRepository;
  final SchedulePhotoRepository? _schedulePhotoRepository;
  final PdfRepository _pdfRepository;
  final RecordingRepository _recordingRepository;
  final ImageRepository _imageRepository;

  bool _isLoading = true;
  P? _problem;
  NotebookFileSummary _contents = const NotebookFileSummary([]);
  List<NotebookFileEntry> _notebooks = const [];
  final _selected = <String>{};
  bool _withSettings = false;
  bool _isRestoring = false;
  int _done = 0;
  int _total = 0;

  /// Whether the screen is gone.
  @protected
  bool get isDisposed => _isDisposed;
  bool _isDisposed = false;

  /// Reads what the backup holds.
  @protected
  Future<NotebookFileSummary> readContents();

  /// Brings back the notebooks [ids] from the backup, and its settings if
  /// [withSettings].
  @protected
  Future<RestoredBackup> bringBack(
    Set<String> ids, {
    required ExistingNotebooks existing,
    required bool withSettings,
    required void Function(int done) onProgress,
  });

  /// What [error] is; null if it shouldn't happen.
  @protected
  P? problemOf(Object error);

  /// What to call an error that shouldn't happen.
  @protected
  P get unknownProblem;

  bool get isLoading => _isLoading;

  /// Why the backup couldn't be read; null if it could.
  P? get problem => _problem;

  /// What the backup holds.
  NotebookFileSummary get contents => _contents;

  /// The notebooks in the backup, newest first, and those that were in
  /// Recently deleted last.
  List<NotebookFileEntry> get notebooks => _notebooks;

  /// Whether the backup holds the settings, with the planner and folders.
  bool get hasSettings => _contents.hasSettings;

  bool isSelected(String id) => _selected.contains(id);

  /// How many notebooks are picked.
  int get selectedCount => _selected.length;

  /// Whether the settings are picked too.
  bool get withSettings => _withSettings;

  /// The notebooks picked that are on this phone already, but for those in
  /// Recently deleted.
  List<NotebookFileEntry> get selectedHere => [
    for (final notebook in _contents.existing)
      if (_selected.contains(notebook.id)) notebook,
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
  /// newer in the backup, unless it was deleted.
  Future<void> load() async {
    if (_isDisposed) return;
    _isLoading = true;
    _problem = null;
    notifyListeners();
    try {
      final contents = await readContents();
      if (_isDisposed) return;
      _contents = contents;
      _notebooks = [...contents.notebooks]
        ..sort(
          (a, b) => a.isDeleted == b.isDeleted
              ? b.updatedAt.compareTo(a.updatedAt)
              : a.isDeleted
              ? 1
              : -1,
        );
      _selected
        ..clear()
        ..addAll([
          for (final notebook in contents.notebooks)
            if (!notebook.isDeleted && _isNewer(notebook)) notebook.id,
        ]);
      // A phone with none of the backup's notebooks is likely a new one.
      _withSettings =
          contents.hasSettings &&
          contents.notebooks.every((notebook) => notebook.existing == null);
    } catch (error, stackTrace) {
      _problem = problemFor(error, stackTrace);
      _contents = const NotebookFileSummary([]);
      _notebooks = const [];
    }
    if (_isDisposed) return;
    _isLoading = false;
    notifyListeners();
  }

  /// What to tell the user about [error], which is reported too if it
  /// shouldn't happen.
  P problemFor(Object error, StackTrace stackTrace) {
    if (problemOf(error) case final problem?) return problem;
    _report(error, stackTrace);
    return unknownProblem;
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
  /// Throws if it fails; what was restored by then stays.
  Future<RestoredBackup> restore({required ExistingNotebooks existing}) async {
    _isRestoring = true;
    _done = 0;
    _total = _selected.length;
    notifyListeners();
    try {
      final restored = await bringBack(
        {..._selected},
        existing: existing,
        withSettings: hasSettings && _withSettings,
        onProgress: (done) {
          _done = done;
          if (!_isDisposed) notifyListeners();
        },
      );
      if (restored.settings case final settings?) {
        await _settingsRepository.restoreUserSettings(
          settings,
          covers: _coverRepository,
          schedulePhotos: _schedulePhotoRepository,
        );
        _reminderRepository.moveOn(_plannerRepository, restored: true);
      }
      // Whoever made this knows the app.
      await _settingsRepository.endGuide();
      return restored;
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
