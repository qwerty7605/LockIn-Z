import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';

import '../../../data/repositories/notebook_repository.dart';
import '../../../data/repositories/scan_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../domain/models/page_look.dart';
import '../../../domain/models/photo_corners.dart';
import '../../../domain/models/scan.dart';

/// Photographs pages in one go: opens the camera again and again, makes a
/// picture of the page in each photo meanwhile, and lets the user change,
/// order and take out pages before they go in a notebook.
class ScanViewModel extends ChangeNotifier {
  ScanViewModel({
    required this._scanRepository,
    required this._notebookRepository,
    required this._settingsRepository,
  }) {
    _shared = _scanRepository.photosShared.listen((_) => _showShared());
    unawaited(_load());
  }

  final ScanRepository _scanRepository;
  final NotebookRepository _notebookRepository;
  final SettingsRepository _settingsRepository;

  /// As many pixels as a page is shown with on the screen.
  static const _shownPixels = 400 * 1000;

  Scan? _scan;
  bool _isTaking = false;
  bool _isFinishing = false;
  bool _isDisposed = false;
  final _unreadable = <String>{};
  Future<void>? _making;

  /// Pictures other apps share while the pages are being gone through.
  late final StreamSubscription<void> _shared;

  /// Whether the pages photographed before are still being read.
  bool get isLoading => _scan == null;

  /// The pages, in the order they'll have in the notebook.
  List<ScannedPage> get pages => _scan?.pages ?? const [];

  /// Those that can go in the notebook, so far as is known.
  int get goodPages => pages.length - pages.where(isUnreadable).length;

  /// Those whose picture is made.
  int get readyPages => pages.where((page) => page.pictureId != null).length;

  /// Whether the photo of [page] couldn't be read.
  bool isUnreadable(ScannedPage page) => _unreadable.contains(page.id);

  /// The look the pages taken next get.
  PageLook get look => _scan?.look ?? PageLook.whitePaper;

  /// Whether the pages make a new notebook.
  bool get isNewNotebook => _scan?.notebookId == null;

  /// Whether no more pages fit in one go.
  bool get isFull => pages.length >= Scan.mostPages;

  /// Whether the camera or the phone's pictures are open, or photos taken
  /// while Android had closed the app are being looked for.
  bool get isTaking => _isTaking;

  /// Whether the user is done, and the last pictures are being made.
  bool get isFinishing => _isFinishing;

  Future<void> _load() async {
    try {
      final scan =
          await _scanRepository.current() ?? await _scanRepository.start();
      _isTaking = scan.isTaking;
      await _reread();
      unawaited(_makePictures());
      if (scan.isTaking) await _scanRepository.addLostPhotos();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
    _isTaking = false;
    await _reread();
    unawaited(_makePictures());
  }

  Future<void> _showShared() async {
    await _reread();
    unawaited(_makePictures());
  }

  /// Shows the pages as they are now.
  Future<void> _reread() async {
    final scan = await _scanRepository.current() ?? const Scan();
    if (_isDisposed) return;
    _scan = scan;
    notifyListeners();
  }

  /// Makes the pictures that are missing, until none is.
  Future<void> _makePictures() => _making ??= Future.microtask(_makeMissing);

  /// One at a time: each needs a lot of memory.
  Future<void> _makeMissing() async {
    try {
      while (!_isDisposed) {
        final page = _next;
        if (page == null) return;
        try {
          await _scanRepository.makePicture(page);
        } catch (error, stackTrace) {
          _unreadable.add(page.id);
          _report(error, stackTrace);
        }
        await _reread();
      }
    } finally {
      _making = null;
    }
  }

  /// The page whose picture is made now, or next.
  ScannedPage? get _next => pages
      .where((page) => page.pictureId == null && !isUnreadable(page))
      .firstOrNull;

  /// Whether the picture of [page] is being made.
  bool isBeingMade(ScannedPage page) => page == _next;

  /// Opens the camera, again after each photo, until the user goes back or no
  /// more fit. Returns false if that didn't work.
  Future<bool> takePhotos() => _take(() async {
    while (!_isDisposed && !isFull && await _scanRepository.takePhoto()) {
      await _reread();
      unawaited(_makePictures());
    }
  });

  /// Lets the user pick some of the phone's pictures. Returns false if that
  /// didn't work.
  Future<bool> choosePictures() => _take(_scanRepository.choosePhotos);

  Future<bool> _take(Future<void> Function() take) async {
    if (_isTaking || _isFinishing || isLoading || isFull) return true;
    _isTaking = true;
    notifyListeners();
    var worked = true;
    try {
      await take();
    } catch (error, stackTrace) {
      worked = false;
      _report(error, stackTrace);
    }
    _isTaking = false;
    // There may not have been enough memory with the camera open.
    _unreadable.clear();
    await _reread();
    unawaited(_makePictures());
    return worked;
  }

  /// The photo of [page], to pick something else of it.
  Future<ui.Image> loadPhoto(ScannedPage page) =>
      _scanRepository.loadPhoto(page.id);

  /// The picture made of a page, to show.
  Future<ui.Image> loadPicture(String pictureId) =>
      _scanRepository.loadPicture(pictureId, maxPixels: _shownPixels);

  /// Picks something else of [page]'s photo.
  Future<void> pick(
    ScannedPage page, {
    required PhotoCorners corners,
    required int turns,
    required PageLook look,
  }) => _change(
    () => _scanRepository.pick(
      page.id,
      corners: corners,
      turns: turns,
      look: look,
    ),
  );

  /// Gives all pages [look].
  Future<void> setLook(PageLook look) {
    _unreadable.clear();
    return _change(() => _scanRepository.setLook(look));
  }

  /// Moves the page at [from] to [to].
  Future<void> move(int from, int to) =>
      _change(() => _scanRepository.move(from, to));

  /// Takes [page] out. [putBack] undoes it.
  Future<void> remove(ScannedPage page) =>
      _change(() => _scanRepository.remove(page.id));

  Future<void> putBack(ScannedPage page, int index) =>
      _change(() => _scanRepository.putBack(page, index));

  Future<void> _change(Future<void> Function() change) async {
    if (_isFinishing || _isDisposed) return;
    try {
      await change();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
    await _reread();
    unawaited(_makePictures());
  }

  /// The user is done: waits for the last pictures, makes a notebook called
  /// [name] if the pages are for a new one, and returns the ID of the notebook
  /// that takes them. Null if that didn't work, or if another photo turns out
  /// to be unreadable, so none is left out without the user knowing.
  Future<String?> finish({String name = ''}) async {
    if (_isFinishing || _isTaking || goodPages == 0) return null;
    _isFinishing = true;
    notifyListeners();
    try {
      await _reread();
      final expected = goodPages;
      await _makePictures();
      final scan = _scan;
      if (_isDisposed || scan == null || readyPages < expected) return null;
      if (scan.notebookId case final notebookId?) {
        await _scanRepository.finish();
        return notebookId;
      }
      final notebook = await _notebookRepository.createNotebook(name);
      await _scanRepository.finish(newNotebookId: notebook.id);
      if (scan.folderId case final folderId?) {
        final library = await _settingsRepository.library();
        if (library.folders.containsKey(folderId)) {
          await _settingsRepository.setLibrary(
            library.withNotebookIn(notebook.id, folderId),
          );
        }
      }
      return notebook.id;
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      return null;
    } finally {
      _isFinishing = false;
      if (!_isDisposed) notifyListeners();
    }
  }

  /// Deletes the photos and what was made of them.
  Future<void> throwAway() => _delete(_scanRepository.clear);

  /// Deletes what's left once there are no pages to go on with. Another app
  /// may have shared some just now.
  Future<void> _cleanUp() => _delete(_scanRepository.clearIfDone);

  Future<void> _delete(Future<void> Function() delete) async {
    try {
      await delete();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  static void _report(Object error, StackTrace stackTrace) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'scan',
        ),
      );

  @override
  void dispose() {
    _isDisposed = true;
    unawaited(_shared.cancel());
    if (_scan != null) unawaited(_cleanUp());
    super.dispose();
  }
}
