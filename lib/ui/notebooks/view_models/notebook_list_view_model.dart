import 'dart:async';
import 'dart:collection';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../../../data/repositories/drive_backup_repository.dart';
import '../../../data/repositories/image_repository.dart';
import '../../../data/repositories/notebook_file_repository.dart';
import '../../../data/repositories/notebook_repository.dart';
import '../../../data/repositories/opened_file_repository.dart';
import '../../../data/repositories/page_design_repository.dart';
import '../../../data/repositories/pdf_repository.dart';
import '../../../data/repositories/phone_backup_repository.dart';
import '../../../data/repositories/phone_folder_repository.dart';
import '../../../data/repositories/planner_repository.dart';
import '../../../data/repositories/recording_repository.dart';
import '../../../data/repositories/scan_repository.dart';
import '../../../data/repositories/cover_repository.dart';
import '../../../data/repositories/reminder_repository.dart';
import '../../../data/repositories/schedule_photo_repository.dart';
import '../../../data/repositories/search_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../domain/models/drive_backup.dart';
import '../../../domain/models/guide_part.dart';
import '../../../domain/models/library.dart';
import '../../../domain/models/notebook.dart';
import '../../../domain/models/notebook_file.dart';
import '../../../domain/models/notebook_start.dart';
import '../../../domain/models/opened_file.dart';
import '../../../domain/models/page_design.dart';
import '../../../domain/models/note_match.dart';
import '../../../domain/models/phone_backup.dart';
import '../../../domain/models/picture_place.dart';
import '../../core/scan_reading.dart';
import '../../editor/notebook_pdf.dart';
import '../practice_notebook.dart';

/// The folder each of some notebooks and folders is in, by their IDs; null
/// for the home screen.
typedef Places = ({
  Map<String, String?> notebooks,
  Map<String, String?> folders,
});

/// State and actions for the notebook list. Follows the database, so the list
/// updates by itself after every change.
class NotebookListViewModel extends ChangeNotifier {
  NotebookListViewModel({
    required this._notebookRepository,
    required this._pdfRepository,
    required this._recordingRepository,
    required this._imageRepository,
    required this._notebookFileRepository,
    required this._openedFileRepository,
    required this._settingsRepository,
    required this._plannerRepository,
    required this._reminderRepository,
    required this._driveBackupRepository,
    required this._phoneFolderRepository,
    this._phoneBackupRepository,
    this._searchRepository,
    this._coverRepository,
    this._schedulePhotoRepository,
    this._scanRepository,
    this._designRepository,
    this._notebookPdf,
    this._practiceNotebook,
    this._uuid = const Uuid(),
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc()) {
    _librarySubscription = _settingsRepository.watchLibrary().listen((library) {
      _library = library;
      // The folder being shown may have been deleted.
      if (!library.folders.containsKey(_folderId)) _folderId = null;
      _selectedFolders.removeWhere((id) => !library.folders.containsKey(id));
      // The notebooks loading tell when they're there.
      if (!_isLoading) notifyListeners();
    }, onError: _report);
    _guideSubscription = _settingsRepository.watchGuide().listen((parts) {
      final isDue = parts.contains(GuidePart.home);
      if (isDue == _isGuideDue) return;
      _isGuideDue = isDue;
      notifyListeners();
    }, onError: _report);
    _subscription = _notebookRepository.watchNotebooks().listen(
      (notebooks) {
        // The first load checks at once for what changed while away.
        _scheduleBackupCheck(_isLoading ? Duration.zero : backupDelay);
        _scheduleFolderUpdate(_isLoading ? Duration.zero : folderDelay);
        _schedulePhoneBackup(_isLoading ? firstPhoneBackup : backupDelay);
        _notebooks = notebooks;
        final ids = {for (final notebook in notebooks) notebook.id};
        _selectedNotebooks.removeWhere((id) => !ids.contains(id));
        _isLoading = false;
        _hasError = false;
        if (!_loaded.isCompleted) _loaded.complete();
        notifyListeners();
      },
      onError: (Object error, StackTrace stackTrace) {
        _report(error, stackTrace);
        _isLoading = false;
        _hasError = true;
        if (!_loaded.isCompleted) _loaded.complete();
        notifyListeners();
      },
    );
    unawaited(_emptyOldBin().then((_) => _deleteUnusedCovers()));
    _openedSubscription = _openedFileRepository.opened.listen((_) {
      _filesWaiting = true;
      notifyListeners();
    });
    // The mode may have changed, or a backup started or ended.
    _backupSubscription = _driveBackupRepository.changes.listen((_) {
      notifyListeners();
      unawaited(_checkBackup(mayBackUp: false));
    });
    _phoneBackupSubscription = _phoneBackupRepository?.changes.listen(
      (_) => _checkPhoneBackup(),
    );
    unawaited(_checkPhoneBackup());
  }

  /// How long an automatic backup waits after the last change, so it
  /// doesn't run while the user writes.
  static const backupDelay = Duration(minutes: 1);

  /// How long the copies in the phone's folder wait after the last change.
  static const folderDelay = Duration(seconds: 3);

  /// How long the first backup on this device waits, so the app starts
  /// smoothly. It's for what changed right before the app was closed.
  static const firstPhoneBackup = Duration(seconds: 20);

  /// The least time between two backups on this device while the app is
  /// used.
  static const phoneBackupGap = Duration(minutes: 5);

  final NotebookRepository _notebookRepository;
  final PdfRepository _pdfRepository;
  final RecordingRepository _recordingRepository;
  final ImageRepository _imageRepository;
  final SearchRepository? _searchRepository;
  late final ScanReading? _scans = switch (_searchRepository) {
    null => null,
    final search => ScanReading(
      search,
      onRead: _addFound,
    )..addListener(notifyListeners),
  };
  final CoverRepository? _coverRepository;
  final SchedulePhotoRepository? _schedulePhotoRepository;
  final ScanRepository? _scanRepository;

  /// Makes PDFs to share; none in some tests.
  final NotebookPdf? _notebookPdf;

  /// The notebook new people try things in; none in some tests.
  final PracticeNotebook? _practiceNotebook;
  final PageDesignRepository? _designRepository;

  /// Where each cover picture is kept, by picture ID, once known.
  final Map<String, String> _coverPaths = {};

  /// The photo the user is placing on a cover, which isn't on it yet.
  String? _newCover;

  /// The label whose notebooks are shown, from every folder; null for none.
  String? _labelId;
  final NotebookFileRepository _notebookFileRepository;
  final OpenedFileRepository _openedFileRepository;
  final SettingsRepository _settingsRepository;
  final PlannerRepository _plannerRepository;
  final ReminderRepository _reminderRepository;
  final DriveBackupRepository _driveBackupRepository;
  final PhoneFolderRepository _phoneFolderRepository;
  final PhoneBackupRepository? _phoneBackupRepository;
  final Uuid _uuid;
  final DateTime Function() _clock;
  late final StreamSubscription<List<Notebook>> _subscription;
  late final StreamSubscription<Set<GuidePart>> _guideSubscription;
  late final StreamSubscription<Library> _librarySubscription;
  Library _library = const Library();
  String? _folderId;
  String _search = '';
  List<NoteMatch> _noteMatches = const [];
  Timer? _noteSearch;
  ({int done, int total})? _reading;
  bool _handwritingUnread = false;
  late final StreamSubscription<void> _openedSubscription;
  late final StreamSubscription<void> _backupSubscription;
  late final StreamSubscription<void>? _phoneBackupSubscription;
  Timer? _backupTimer;
  Timer? _folderTimer;
  Timer? _phoneBackupTimer;
  DateTime? _lastPhoneBackup;
  bool _phoneBackupFails = false;
  bool _offersBackup = false;
  bool _backupOfferDismissed = false;

  List<Notebook> _notebooks = const [];
  bool _isLoading = true;
  bool _hasError = false;
  bool _isImporting = false;
  bool _isExporting = false;

  // The app may have been opened with a file.
  bool _filesWaiting = true;
  bool _isDisposed = false;

  /// Every notebook, in every folder, most recently edited first.
  List<Notebook> get notebooks => _notebooks;

  /// The folders, and how notebooks are kept in them.
  Library get library => _library;

  /// The folder being shown, or null for the home screen.
  Folder? get folder => _library.folders[_folderId];

  /// The folders from the home screen down to the one being shown.
  List<Folder> get path => _library.pathTo(_folderId);

  /// The folders in the one being shown, A to Z.
  List<Folder> get folders => _library.foldersIn(_folderId);

  /// The notebooks in the folder being shown: pinned ones first, then in
  /// the order the user picked.
  List<Notebook> get shownNotebooks => _sorted([
    for (final notebook in _notebooks)
      if (_library.folderOf(notebook.id) == _folderId) notebook,
  ]);

  /// What's being searched for; empty when nothing is.
  String get search => _search;

  bool get isSearching => _search.trim().isNotEmpty;

  /// Notebooks in any folder whose names contain [search], in the same
  /// order as [shownNotebooks].
  List<Notebook> get searchResults {
    final words = _search.trim().toLowerCase();
    if (words.isEmpty) return const [];
    return _sorted([
      for (final notebook in _notebooks)
        if (notebook.title.toLowerCase().contains(words)) notebook,
    ]);
  }

  /// How many notebooks are right inside folder [id].
  int notebookCountIn(String id) =>
      _notebooks.where((n) => _library.folderOf(n.id) == id).length;

  List<Notebook> _sorted(List<Notebook> notebooks) {
    int byOrder(Notebook a, Notebook b) => switch (_library.sort) {
      NotebookSort.edited => b.updatedAt.compareTo(a.updatedAt),
      NotebookSort.created => b.createdAt.compareTo(a.createdAt),
      NotebookSort.name => a.title.toLowerCase().compareTo(
        b.title.toLowerCase(),
      ),
    };
    return notebooks..sort((a, b) {
      final pinned = (_library.isPinned(b.id) ? 1 : 0).compareTo(
        _library.isPinned(a.id) ? 1 : 0,
      );
      return pinned != 0 ? pinned : byOrder(a, b);
    });
  }

  /// Shows what's in folder [id], or the home screen for null.
  void openFolder(String? id) {
    if (id != null && !_library.folders.containsKey(id)) return;
    _folderId = id;
    _clearSelected();
    notifyListeners();
  }

  /// Shows the folder the one being shown is in. Returns false if the home
  /// screen is showing already.
  bool goUp() {
    final folder = this.folder;
    if (folder == null) return false;
    openFolder(folder.parentId);
    return true;
  }

  void setSearch(String value) {
    if (value != _search) _clearSelected();
    _search = value;
    notifyListeners();
    _noteSearch?.cancel();
    // Waits for a pause in typing.
    _noteSearch = Timer(noteSearchDelay, () => unawaited(_searchNotes()));
  }

  /// How long searching notes waits after the last letter typed.
  static const noteSearchDelay = Duration(milliseconds: 300);

  /// Pages whose words have what's searched for.
  List<NoteMatch> get noteMatches => isSearching ? _noteMatches : const [];

  /// How far reading the notes' words has come, while it's reading.
  ({int done, int total})? get readingNotes => _reading;

  /// Whether some handwriting isn't searched, because its language isn't
  /// on the phone.
  bool get handwritingUnread => _handwritingUnread;

  /// How far reading the scanned pages has come, while it's reading. What's
  /// found on them joins [noteMatches] meanwhile.
  ({int done, int total})? get readingScans => _scans?.progress;

  /// Whether the search is open, and nothing's open over it.
  bool _searchShows = false;

  /// Reads scanned pages only while the user looks at the search: each takes
  /// a second or two, and work for the phone.
  void setSearchShows(bool value) {
    if (value == _searchShows) return;
    _searchShows = value;
    if (!value) {
      _scans?.stop();
    } else if (_reading == null) {
      unawaited(_scans?.start());
    }
  }

  /// Gets the notes ready to search: reads the words of pages that changed
  /// since the last search. After those come the scanned pages, if
  /// [setSearchShows] says so.
  Future<void> startSearching() async {
    final search = _searchRepository;
    if (search == null || _reading != null) return;
    _reading = (done: 0, total: 0);
    notifyListeners();
    try {
      _handwritingUnread = await search.readChangedPages(
        onProgress: (done, total) {
          if (_isDisposed) return;
          _reading = (done: done, total: total);
          notifyListeners();
        },
      );
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    } finally {
      _reading = null;
      if (!_isDisposed) notifyListeners();
    }
    await _searchNotes();
    if (_searchShows && !_isDisposed) unawaited(_scans?.start());
  }

  Future<void> _searchNotes() async {
    final search = _searchRepository;
    if (search == null || _isDisposed) return;
    final query = _search;
    try {
      final matches = await search.search(query);
      if (_isDisposed || query != _search) return;
      _noteMatches = matches;
      notifyListeners();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  /// Adds what was found since, below the rest: the list may not move under
  /// the user's finger.
  Future<void> _addFound() async {
    final search = _searchRepository;
    final query = _search;
    if (search == null || !isSearching) return;
    try {
      final matches = await search.search(query);
      if (_isDisposed || query != _search) return;
      final known = {
        for (final match in _noteMatches) (match.notebookId, match.pageIndex),
      };
      final found = [
        for (final match in matches)
          if (!known.contains((match.notebookId, match.pageIndex))) match,
      ];
      if (found.isEmpty) return;
      _noteMatches = [
        ..._noteMatches,
        ...found,
      ].take(SearchRepository.maxMatches).toList();
      notifyListeners();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  /// Makes a folder in the one being shown.
  Future<Folder> createFolder(String name, {int? color}) async {
    final folder = Folder(
      id: _uuid.v7(),
      name: _cleanName(name),
      createdAt: _clock(),
      parentId: _folderId,
      color: color,
    );
    await _changeLibrary((library) => library.withFolder(folder));
    return folder;
  }

  Future<void> renameFolder(String id, String name) =>
      _changeFolder(id, (folder) => folder.copyWith(name: _cleanName(name)));

  Future<void> setFolderColor(String id, int color) =>
      _changeFolder(id, (folder) => folder.copyWith(color: color));

  /// Deletes folder [id]. Its notebooks and folders move to the folder it
  /// was in; nothing is deleted with it.
  Future<void> deleteFolder(String id) =>
      _changeLibrary((library) => library.withoutFolder(id));

  /// Moves folder [id] into [parentId], or to the home screen for null.
  Future<void> moveFolder(String id, String? parentId) =>
      _changeLibrary((library) => library.withFolderMoved(id, parentId));

  /// Moves notebook [id] into [folderId], or to the home screen for null.
  Future<void> moveNotebook(String id, String? folderId) =>
      _changeLibrary((library) => library.withNotebookIn(id, folderId));

  // Picking many notebooks and folders, to move or delete them together.

  final _selectedNotebooks = <String>{};
  final _selectedFolders = <String>{};

  /// Whether notebooks or folders are picked: a tap then picks one or lets
  /// it go, instead of opening it.
  bool get isSelecting =>
      _selectedNotebooks.isNotEmpty || _selectedFolders.isNotEmpty;

  /// The notebooks and folders picked.
  Set<String> get selectedNotebooks => UnmodifiableSetView(_selectedNotebooks);
  Set<String> get selectedFolders => UnmodifiableSetView(_selectedFolders);

  int get selectedCount => _selectedNotebooks.length + _selectedFolders.length;

  bool isNotebookSelected(String id) => _selectedNotebooks.contains(id);

  bool isFolderSelected(String id) => _selectedFolders.contains(id);

  /// Picks notebook [id], if it isn't yet, to drag it with the others.
  void pickNotebook(String id) {
    if (_selectedNotebooks.add(id)) notifyListeners();
  }

  /// Picks folder [id], if it isn't yet, to drag it with the others.
  void pickFolder(String id) {
    if (_selectedFolders.add(id)) notifyListeners();
  }

  /// Picks notebook [id], or lets it go if it's picked.
  void toggleNotebook(String id) {
    if (!_selectedNotebooks.remove(id)) _selectedNotebooks.add(id);
    notifyListeners();
  }

  /// Picks folder [id], or lets it go if it's picked.
  void toggleFolder(String id) {
    if (!_selectedFolders.remove(id)) _selectedFolders.add(id);
    notifyListeners();
  }

  /// What's shown: the notebooks found, those with the label picked, or
  /// the folders and notebooks in the folder being shown.
  ({List<Folder> folders, List<Notebook> notebooks}) get shown => isSearching
      ? (folders: const [], notebooks: searchResults)
      : label != null
      ? (folders: const [], notebooks: labelledNotebooks)
      : (folders: folders, notebooks: shownNotebooks);

  /// Whether everything shown is picked.
  bool get allSelected {
    final (:folders, :notebooks) = shown;
    return folders.every((folder) => _selectedFolders.contains(folder.id)) &&
        notebooks.every((notebook) => _selectedNotebooks.contains(notebook.id));
  }

  /// Picks everything shown.
  void selectAll() {
    final (:folders, :notebooks) = shown;
    _selectedFolders.addAll([for (final folder in folders) folder.id]);
    _selectedNotebooks.addAll([for (final notebook in notebooks) notebook.id]);
    notifyListeners();
  }

  /// Lets go of everything picked.
  void clearSelection() {
    if (!isSelecting) return;
    _clearSelected();
    notifyListeners();
  }

  void _clearSelected() {
    _selectedNotebooks.clear();
    _selectedFolders.clear();
  }

  /// Where what's picked is: the home screen, a folder, or null if it's
  /// in different places.
  ({String? folderId})? get selectedFrom {
    final places = {
      for (final id in _selectedNotebooks) _library.folderOf(id),
      for (final id in _selectedFolders) _library.folders[id]?.parentId,
    };
    return places.length == 1 ? (folderId: places.single) : null;
  }

  /// Moves what's picked into [folderId], or to the home screen for null,
  /// then lets go of it. A folder can't go inside itself, so a folder
  /// picked is left where it is when [folderId] is in it. Returns where
  /// each was, to bring them back with [putBack].
  Future<Places> moveSelected(String? folderId) async {
    final were = (
      notebooks: {
        for (final id in _selectedNotebooks) id: _library.folderOf(id),
      },
      folders: {
        for (final id in _selectedFolders) id: _library.folders[id]?.parentId,
      },
    );
    clearSelection();
    await _place((
      notebooks: {for (final id in were.notebooks.keys) id: folderId},
      folders: {for (final id in were.folders.keys) id: folderId},
    ));
    return were;
  }

  /// Puts notebooks and folders back where they [were] before
  /// [moveSelected].
  Future<void> putBack(Places were) => _place(were);

  Future<void> _place(Places places) => _changeLibrary((library) {
    var moved = library;
    for (final MapEntry(key: id, value: parent) in places.folders.entries) {
      moved = moved.withFolderMoved(id, parent);
    }
    for (final MapEntry(key: id, value: folder) in places.notebooks.entries) {
      moved = moved.withNotebookIn(id, folder);
    }
    return moved;
  });

  /// Puts the notebooks picked in Recently deleted, and deletes the folders
  /// picked, whose notebooks and folders move to the folder they were in.
  /// Returns the notebooks, to bring them back with [restoreAllFromBin].
  Future<List<String>> deleteSelected() async {
    final notebooks = [..._selectedNotebooks];
    final folders = [..._selectedFolders];
    clearSelection();
    for (final id in notebooks) {
      await moveToBin(id);
    }
    if (folders.isNotEmpty) {
      await _changeLibrary(
        (library) =>
            folders.fold(library, (library, id) => library.withoutFolder(id)),
      );
    }
    return notebooks;
  }

  Future<void> restoreAllFromBin(Iterable<String> ids) async {
    for (final id in ids) {
      await restoreFromBin(id);
    }
  }

  /// Keeps notebook [id] at the top of its folder, or stops.
  Future<void> setPinned(String id, bool value) =>
      _changeLibrary((library) => library.withPinned(id, value));

  Future<void> setSort(NotebookSort sort) =>
      _changeLibrary((library) => library.withSort(sort));

  /// The label whose notebooks are shown, from every folder, if one is
  /// picked.
  NotebookLabel? get label => _library.labels[_labelId];

  /// Shows the notebooks with label [id] from every folder, or stops for
  /// null.
  void showLabel(String? id) {
    _labelId = id;
    _clearSelected();
    notifyListeners();
  }

  /// The notebooks with the picked label, in the folder's order.
  List<Notebook> get labelledNotebooks {
    final id = label?.id;
    if (id == null) return const [];
    return _sorted([
      for (final notebook in _notebooks)
        if (_library.notebookLabels[notebook.id]?.contains(id) ?? false)
          notebook,
    ]);
  }

  /// Makes a label, and gives it to [notebookId] if given.
  Future<NotebookLabel> createLabel(
    String name, {
    int? color,
    String? notebookId,
  }) async {
    final used = {for (final label in _library.labels.values) label.color};
    final label = NotebookLabel(
      id: _uuid.v7(),
      name: _cleanName(name, fallback: 'Label'),
      color:
          color ??
          NotebookLabel.colors.firstWhere(
            (color) => !used.contains(color),
            orElse: () => NotebookLabel.colors.first,
          ),
    );
    await _changeLibrary((library) {
      final withLabel = library.withLabel(label);
      return notebookId == null
          ? withLabel
          : withLabel.withNotebookLabel(notebookId, label.id, true);
    });
    return label;
  }

  Future<void> changeLabel(String id, {String? name, int? color}) =>
      _changeLibrary((library) {
        final label = library.labels[id];
        if (label == null) return library;
        return library.withLabel(
          label.copyWith(
            name: name == null ? null : _cleanName(name, fallback: label.name),
            color: color,
          ),
        );
      });

  /// Deletes label [id]; the notebooks stay.
  Future<void> deleteLabel(String id) async {
    if (_labelId == id) _labelId = null;
    await _changeLibrary((library) => library.withoutLabel(id));
  }

  /// Gives notebook [notebookId] label [labelId], or takes it away.
  Future<void> setNotebookLabel(
    String notebookId,
    String labelId,
    bool value,
  ) => _changeLibrary(
    (library) => library.withNotebookLabel(notebookId, labelId, value),
  );

  /// Where cover picture [id] is kept, or null until that's known.
  String? coverPath(String id) {
    final path = _coverPaths[id];
    if (path == null) unawaited(_findCoverPath(id));
    return path;
  }

  final Set<String> _findingCovers = {};

  Future<void> _findCoverPath(String id) async {
    final covers = _coverRepository;
    if (covers == null || !_findingCovers.add(id)) return;
    try {
      _coverPaths[id] = await covers.pathOf(id);
      if (!_isDisposed) notifyListeners();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  /// Gives notebook [notebookId]'s cover [color], or the default for null.
  /// It's instead of a photo there, or beside one that shows whole.
  Future<void> setCoverColor(String notebookId, int? color) =>
      _changeLibrary((library) {
        final CoverLook(:pictureId, :place) = library.coverOf(notebookId);
        return library.withCover(
          notebookId,
          pictureId != null && place.whole
              ? CoverLook(color: color, pictureId: pictureId, place: place)
              : CoverLook(color: color),
        );
      });

  /// Whether covers can have a photo.
  bool get canHaveCoverPhotos => _coverRepository != null;

  /// Has the user pick a photo for a cover, and returns where it is; null if
  /// they didn't.
  Future<String?> chooseCoverPhoto() => _coverRepository!.choosePicture();

  /// Keeps a small copy of the photo at [path] for a cover, and returns its
  /// ID. Either [setCoverPhoto] or [forgetCoverPhoto] comes after it. Throws
  /// [NotAPictureException] if it isn't a picture.
  Future<String> keepCoverPhoto(String path) async =>
      _newCover = await _coverRepository!.keepChosen(path);

  /// Where cover photo [id] is kept.
  Future<String> findCover(String id) async =>
      _coverPaths[id] ??= await _coverRepository!.pathOf(id);

  /// Cover photo [id], to draw.
  Future<ui.Image> openCover(String id) => _coverRepository!.open(id);

  /// Puts photo [id], from [keepCoverPhoto], on notebook [notebookId]'s
  /// cover, with the part of it showing that [place] says.
  Future<void> setCoverPhoto(
    String notebookId,
    String id,
    PicturePlace place,
  ) async {
    await _changeLibrary(
      (library) => library.withCover(
        notebookId,
        CoverLook(
          color: library.coverOf(notebookId).color,
          pictureId: id,
          place: place,
        ),
      ),
    );
    await forgetCoverPhoto();
  }

  /// Deletes photos from [keepCoverPhoto] that are on no cover.
  Future<void> forgetCoverPhoto() {
    _newCover = null;
    return _deleteUnusedCovers();
  }

  /// Takes the photo off notebook [notebookId]'s cover.
  Future<void> removeCoverPhoto(String notebookId) async {
    await _changeLibrary(
      (library) => library.withCover(
        notebookId,
        CoverLook(color: library.coverOf(notebookId).color),
      ),
    );
    unawaited(_deleteUnusedCovers());
  }

  Future<void> _deleteUnusedCovers() async {
    try {
      final library = await _settingsRepository.library();
      await _coverRepository?.deleteUnused({
        for (final look in library.covers.values) ?look.pictureId,
        ?_newCover,
      });
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  Future<void> _changeFolder(String id, Folder Function(Folder) change) =>
      _changeLibrary((library) {
        final folder = library.folders[id];
        return folder == null ? library : library.withFolder(change(folder));
      });

  /// Saves [change] made to the library. Shows it at once, before the
  /// database says so.
  Future<void> _changeLibrary(Library Function(Library) change) async {
    final library = change(await _settingsRepository.library());
    _library = library;
    notifyListeners();
    await _settingsRepository.setLibrary(library);
  }

  /// Puts new [notebooks] in the folder being shown.
  Future<void> _placeHere(Iterable<Notebook> notebooks) async {
    final folderId = _folderId;
    if (folderId == null) return;
    await _changeLibrary(
      (library) => notebooks.fold(
        library,
        (library, notebook) => library.withNotebookIn(notebook.id, folderId),
      ),
    );
  }

  static String _cleanName(
    String name, {
    String fallback = Folder.defaultName,
  }) {
    final trimmed = name.trim();
    return trimmed.isEmpty ? fallback : trimmed;
  }

  bool get isLoading => _isLoading;

  /// Done once the notebooks are there, or couldn't be loaded.
  Future<void> get loaded => _loaded.future;
  final _loaded = Completer<void>();
  bool get hasError => _hasError;

  /// Whether a PDF or notebook file is being imported.
  bool get isImporting => _isImporting;

  /// Whether a notebook file is being made.
  bool get isExporting => _isExporting;

  /// How the last notebook made started: its paper, size and way up, for
  /// the next one to start the same.
  Future<NotebookStart> notebookStart() => _settingsRepository.notebookStart();

  /// Makes a notebook in the folder being shown, its pages as [start] says,
  /// and keeps [start] for the next one.
  /// The pages the user saved as designs, to start notebooks from.
  Future<List<PageDesign>> designs() async =>
      await _designRepository?.designs() ?? const [];

  /// What's on design [id], to show it.
  Future<PageDesignContent> designContent(String id) async =>
      await _designRepository?.content(id) ?? const PageDesignContent();

  Future<Notebook> createNotebook(
    String title, {
    NotebookStart start = const NotebookStart(),
  }) async {
    final designs = _designRepository;
    final design = start.design == null || designs == null
        ? null
        : (await designs.designs())
              .where((design) => design.id == start.design)
              .firstOrNull;
    final notebook = await _notebookRepository.createNotebook(
      title,
      start: start,
      design: design,
    );
    if (design != null) {
      try {
        await designs!.fillFirstPage(
          notebook.id,
          design,
          images: _imageRepository,
        );
      } on Object catch (error, stackTrace) {
        // The notebook is made all the same, with the design's paper.
        _report(error, stackTrace);
      }
    }
    await _placeHere([notebook]);
    if (start != await _settingsRepository.notebookStart()) {
      await _settingsRepository.setNotebookStart(start);
    }
    return notebook;
  }

  /// Makes a planner notebook with [pages] in the folder being shown, its
  /// cover in its color.
  Future<Notebook> createPlanner(
    String title,
    List<PlannerTemplate> pages,
  ) async {
    final notebook = await _notebookRepository.createNotebook(
      title,
      planner: pages,
    );
    await _placeHere([notebook]);
    return notebook;
  }

  Future<void> renameNotebook(String id, String title) =>
      _notebookRepository.renameNotebook(id, title);

  /// Starts photographing pages for a new notebook in the folder being shown.
  Future<void> startScan() async => _scanRepository?.start(folderId: _folderId);

  /// Makes a notebook from the PDF at [path], named after [fileName], with
  /// one page per PDF page, in the folder being shown. Returns null if the
  /// file isn't a PDF the app can read: damaged, or locked with a password.
  Future<Notebook?> importPdf(String path, {required String fileName}) async {
    _isImporting = true;
    notifyListeners();
    try {
      final notebook = await _pdfRepository.importPdf(path, fileName: fileName);
      await _placeHere([notebook]);
      return notebook;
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
  Future<String?> exportNotebook(String id) => _exporting(() async {
    try {
      await _recordingRepository.finishCutOff(id);
    } catch (error, stackTrace) {
      // The finished recordings still go with it.
      _report(error, stackTrace);
    }
    return _notebookFileRepository.exportNotebook(id);
  });

  /// Writes [notebook] to a PDF to share, and returns its path. Returns null
  /// while another file is being made.
  Future<String?> exportPdf(Notebook notebook) => _exporting(() {
    final pdf = _notebookPdf;
    if (pdf == null) throw StateError('No PDFs here');
    return pdf.write(notebook.id, title: notebook.title);
  });

  Future<String?> _exporting(Future<String> Function() make) async {
    if (_isExporting) return null;
    _isExporting = true;
    notifyListeners();
    try {
      return await make();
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

  /// The app was opened for the first time. Once the first questions are
  /// over, [addPracticeNotebook] puts something in the list, and the user is
  /// shown around.
  Future<void> appIsNew() async {
    await _tryPractice((it) => it.appIsNew());
    await _tryGuide(_settingsRepository.startGuide);
  }

  /// Whether to show the user around the home screen: when the app is new,
  /// and when Help was asked to.
  bool get isGuideDue => _isGuideDue;
  bool _isGuideDue = false;

  /// The same, once: it isn't due anymore after this.
  Future<bool> takeGuide() async =>
      await _tryGuide(
        () => _settingsRepository.takeGuidePart(GuidePart.home),
      ) ??
      false;

  /// The user doesn't want to see the rest of the guide.
  Future<void> skipGuide() async => _tryGuide(_settingsRepository.endGuide);

  /// The app works as well without it.
  Future<T?> _tryGuide<T>(Future<T> Function() act) async {
    try {
      return await act();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      return null;
    }
  }

  /// The notebook to try things in, if there ever was one.
  Future<String?> practiceNotebookId() async =>
      (await _tryGuide(_settingsRepository.practice))?.notebookId;

  /// Puts the notebook to try things in in the list, if the app is new and
  /// the list is empty.
  Future<void> addPracticeNotebook() async =>
      _tryPractice((it) => it.addIfNew());

  /// The app works as well without it.
  Future<void> _tryPractice(
    Future<void> Function(PracticeNotebook practice) act,
  ) async {
    final practice = _practiceNotebook;
    if (practice == null) return;
    try {
      await act(practice);
    } catch (error, stackTrace) {
      _report(error, stackTrace);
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
      settings: await _settingsRepository.userSettings(
        covers: _coverRepository,
        schedulePhotos: _schedulePhotoRepository,
      ),
    );
  }

  /// Stops offering to back up until the app starts again.
  void dismissBackupOffer() {
    _backupOfferDismissed = true;
    _offersBackup = false;
    notifyListeners();
  }

  /// The user left the app: copies what changed to the phone's folder and
  /// backs it up there at once, as they may delete the app next, and to
  /// Google Drive if that's automatic.
  Future<void> appPaused() async {
    _backupTimer?.cancel();
    await updatePhoneFolder();
    await _backUpToPhone();
    await _checkBackup();
  }

  /// Whether the last backup on this device failed, for the menu to show.
  bool get phoneBackupFails => _phoneBackupFails;

  Future<void> _checkPhoneBackup() async {
    final backups = _phoneBackupRepository;
    if (backups == null || !backups.isAvailable) return;
    try {
      final fails = (await backups.status()).fails;
      if (_isDisposed || fails == _phoneBackupFails) return;
      _phoneBackupFails = fails;
      notifyListeners();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  /// The backup on this device from before the app was installed, to ask
  /// whether to bring it back: only once, and only while there's nothing in
  /// the app. Null if there's none.
  Future<EarlierBackup?> takeEarlierBackup() async {
    final backups = _phoneBackupRepository;
    if (backups == null || !backups.isAvailable) return null;
    try {
      return await backups.takeEarlier();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      return null;
    }
  }

  void _schedulePhoneBackup(Duration delay) {
    _phoneBackupTimer?.cancel();
    _phoneBackupTimer = Timer(delay, () {
      final last = _lastPhoneBackup;
      final since = last == null ? null : _clock().difference(last);
      if (since != null && since >= Duration.zero && since < phoneBackupGap) {
        _schedulePhoneBackup(phoneBackupGap - since);
      } else {
        unawaited(_backUpToPhone());
      }
    });
  }

  /// Backs up on this device what changed since the last time.
  Future<void> _backUpToPhone() async {
    _phoneBackupTimer?.cancel();
    final backups = _phoneBackupRepository;
    if (_isDisposed || backups == null || !backups.isAvailable) return;
    _lastPhoneBackup = _clock();
    try {
      await backups.backUp(
        settings: await _settingsRepository.userSettings(
          covers: _coverRepository,
          schedulePhotos: _schedulePhotoRepository,
        ),
      );
    } on PhoneBackupException catch (error, stackTrace) {
      // The menu and the backup screen say so. It's tried again after the
      // next change.
      if (error.problem == PhoneBackupProblem.failed) {
        _report(error, stackTrace);
      }
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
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
      final settings = await _settingsRepository.userSettings(
        covers: _coverRepository,
        schedulePhotos: _schedulePhotoRepository,
      );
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

  /// Whether another app opened or shared files with this one. Take them
  /// with [takeOpenedFiles].
  bool get hasOpenedFiles => _filesWaiting;

  /// The copies of the files another app sent; null if there are none. Waits
  /// for them if they're still being copied, until [giveUpOpenedFiles]. Say
  /// [doneWithOpenedFiles] once they're where they should be.
  Future<SentFiles?> takeOpenedFiles() async {
    SentFiles? sent;
    try {
      return sent = await _openedFileRepository.take();
    } finally {
      // Several may have come in a row, so there may be more after these.
      _filesWaiting = sent != null;
    }
  }

  Future<void> giveUpOpenedFiles() => _openedFileRepository.giveUp();

  Future<void> doneWithOpenedFiles() => _openedFileRepository.done();

  /// Whether the open notebook is recording, which closing it ends.
  bool get isRecording => _recordingRepository.isRecording;

  /// The notebook made from the same PDF as the one at [path], and where the
  /// app keeps that PDF; null if there's none.
  Future<({Notebook notebook, String path})?> notebookWithPdf(
    String path,
  ) async {
    final found = await _pdfRepository.notebookWith(path);
    if (found == null) return null;
    return (
      notebook: found.notebook,
      path: await _pdfRepository.pathOf(found.fileId),
    );
  }

  /// The open notebook that has a page to put pictures on, the one the user
  /// was in last if two are open; null if none is.
  Notebook? get notebookInUse {
    final id = _openedFileRepository.inUse;
    return notebooks.where((notebook) => notebook.id == id).firstOrNull;
  }

  /// Puts [pictures] on the page in view of the open notebook [id].
  Future<void> putOnPage(String id, List<OpenedFile> pictures) =>
      _openedFileRepository.putOnPage(id, pictures);

  /// Starts making pages of [pictures], for a new notebook in the folder
  /// being shown, or for the end of notebook [notebookId]. Returns how many
  /// there was room for.
  Future<int> startScanWith(
    List<OpenedFile> pictures, {
    String? notebookId,
  }) async =>
      await _scanRepository?.startWith(
        [for (final picture in pictures) picture.path],
        notebookId: notebookId,
        afterPageId: notebookId == null
            ? null
            : await _notebookRepository.lastPageOf(notebookId),
        folderId: notebookId == null ? _folderId : null,
      ) ??
      0;

  /// Makes pages of [pictures] too, with those being gone through now.
  /// Returns how many there was room for.
  Future<int> addToScan(List<OpenedFile> pictures) async =>
      await _scanRepository?.addShared([
        for (final picture in pictures) picture.path,
      ]) ??
      0;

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
        await _settingsRepository.restoreUserSettings(
          settings,
          covers: _coverRepository,
          schedulePhotos: _schedulePhotoRepository,
        );
        _reminderRepository.moveOn(_plannerRepository, restored: true);
      } else {
        await _placeHere(notebooks);
      }
      // Replaced notebooks leave their files behind.
      await _deleteUnusedFiles();
      return notebooks;
    } finally {
      _isImporting = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  /// Puts the notebook in Recently deleted. It keeps its folder and pin, for
  /// when it comes back.
  Future<void> moveToBin(String id) => _notebookRepository.moveToBin(id);

  Future<void> restoreFromBin(String id) =>
      _notebookRepository.restoreFromBin(id);

  /// Deletes for good what's been in Recently deleted long enough.
  Future<void> _emptyOldBin() async {
    try {
      final deleted = await _notebookRepository.emptyBin();
      if (deleted.isEmpty || _isDisposed) return;
      await _changeLibrary((library) {
        for (final id in deleted) {
          library = library.forgetting(id);
        }
        return library;
      });
      await _deleteUnusedFiles();
    } catch (error, stackTrace) {
      // It's tried again the next time the list opens.
      _report(error, stackTrace);
    }
  }

  /// Deletes the notebook for good, then the PDFs, recordings and images no
  /// notebook uses any more.
  Future<void> deleteNotebook(String id) async {
    await _notebookRepository.deleteNotebook(id);
    await _changeLibrary((library) => library.forgetting(id));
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
    _librarySubscription.cancel();
    _guideSubscription.cancel();
    _openedSubscription.cancel();
    _backupSubscription.cancel();
    _phoneBackupSubscription?.cancel();
    _backupTimer?.cancel();
    _folderTimer?.cancel();
    _phoneBackupTimer?.cancel();
    _noteSearch?.cancel();
    _scans?.dispose();
    super.dispose();
  }
}
