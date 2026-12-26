import 'dart:async';
import 'dart:ui';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/notebook_repository.dart';
import '../../../data/repositories/opened_file_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../domain/models/library.dart';
import '../../../domain/models/notebook.dart';
import '../../../domain/models/side_by_side.dart';

/// How two open notebooks share the screen, and which one the user is in.
/// Which ones are open is in the app's current place, not here.
class SideBySideViewModel extends ChangeNotifier {
  SideBySideViewModel({
    required this._notebookRepository,
    required this._settingsRepository,
    this._openedFileRepository,
  }) {
    unawaited(_load());
  }

  final NotebookRepository _notebookRepository;
  final SettingsRepository _settingsRepository;

  /// Brings pictures other apps share, which go to the notebook the user is
  /// in; none in some tests.
  final OpenedFileRepository? _openedFileRepository;

  bool _disposed = false;
  bool _isLoaded = false;

  /// Whether [settings] are the user's, not only the default.
  bool get isLoaded => _isLoaded;

  SideBySideSettings _settings = const SideBySideSettings();

  /// How they share the screen now, also while the line between them moves.
  SideBySideSettings get settings => switch (_lineAt) {
    null => _settings,
    final share => _settings.copyWith(share: share),
  };

  Future<void> _load() async {
    try {
      _settings = await _settingsRepository.sideBySide();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
    _isLoaded = true;
    if (!_disposed) notifyListeners();
  }

  void _change(SideBySideSettings value) {
    _settings = value;
    notifyListeners();
    unawaited(_settingsRepository.setSideBySide(value).catchError(_report));
  }

  /// The ID of the notebook the user touched last.
  String? get inUse => _inUse;
  String? _inUse;

  /// Notes that the user is in the notebook [id] now.
  void use(String id) {
    if (id == _inUse) return;
    _inUse = id;
    _openedFileRepository?.use(id);
  }

  /// Shows the notebook [id] where there's room for one only.
  void show(String id) {
    use(id);
    notifyListeners();
  }

  /// Where the line between them has been dragged to, as a share of the
  /// room, also past the least each gets; null while it's not dragged.
  double? get lineAt => _lineAt;
  double? _lineAt;

  void dragLine(double share) {
    _lineAt = share;
    notifyListeners();
  }

  /// Leaves the line where it was dragged to, unless [keep] is false.
  void letLineGo({bool keep = true}) {
    final share = _lineAt;
    if (share == null) return;
    _lineAt = null;
    keep ? _change(_settings.copyWith(share: share)) : notifyListeners();
  }

  /// Gives both the same room.
  void evenOut() => _change(_settings.copyWith(share: 0.5));

  /// Puts them one above the other, or side by side if [stacked] is false,
  /// on screens that are as [room] is.
  void setStacked(bool stacked, {required Size room}) =>
      _change(_settings.withStacked(stacked, room: room));

  /// The notebooks that can open beside the notebook [id], the ones changed
  /// last first, and the folders they're in.
  Future<({List<Notebook> notebooks, Library library})> othersThan(
    String id,
  ) async {
    final notebooks = await _notebookRepository.watchNotebooks().first;
    return (
      notebooks: [
        for (final notebook in notebooks)
          if (notebook.id != id) notebook,
      ],
      library: await _settingsRepository.library(),
    );
  }

  /// Makes a notebook to write in beside the notebook [id]: named after it,
  /// in the same folder, on the paper picked last for a new one.
  Future<Notebook> createNotesFor(String id) async {
    final title = (await _notebookRepository.watchNotebook(id).first)?.title;
    final start = await _settingsRepository.notebookStart();
    final notebook = await _notebookRepository.createNotebook(
      title == null || title.isEmpty ? 'Notes' : 'Notes on $title',
      start: start.withDesign(null),
    );
    final library = await _settingsRepository.library();
    if (library.folderOf(id) case final folder?) {
      await _settingsRepository.setLibrary(
        library.withNotebookIn(notebook.id, folder),
      );
    }
    return notebook;
  }

  void _report(Object error, StackTrace stackTrace) => FlutterError.reportError(
    FlutterErrorDetails(
      exception: error,
      stack: stackTrace,
      library: 'side by side',
    ),
  );

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
