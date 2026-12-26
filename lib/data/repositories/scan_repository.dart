import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:uuid/uuid.dart';

import '../../domain/models/page_look.dart';
import '../../domain/models/photo_corners.dart';
import '../../domain/models/scan.dart';
import '../services/photo_picker.dart';
import '../services/picture_decoder.dart';
import '../services/scan_store.dart';
import 'photo_repository.dart';
import 'settings_repository.dart';

/// Pages photographed in one go, on their way to a notebook. Each photo is
/// kept at once where only the app can use it, with what's picked of it, and
/// goes when its page is in the notebook. So none is lost if Android closes
/// the app, as it may while the camera is open.
class ScanRepository {
  ScanRepository(
    this._photos,
    this._settings, {
    PhotoPicker? picker,
    ScanStore? store,
    this._decoder = const PictureDecoder(),
    this._uuid = const Uuid(),
    this._lostPhotoPause = const Duration(milliseconds: 500),
  }) : _picker = picker ?? PhotoPicker(),
       _store = store ?? ScanStore();

  final PhotoRepository _photos;
  final SettingsRepository _settings;
  final PhotoPicker _picker;
  final ScanStore _store;
  final PictureDecoder _decoder;
  final Uuid _uuid;

  /// How long to wait before looking for lost photos again.
  final Duration _lostPhotoPause;

  /// How often to look for them: for 10 seconds, on slow phones.
  static const _lostPhotoLooks = 20;

  /// How often the app may close while it opens a photo before it leaves that
  /// one alone. The first time may be chance.
  static const _mostCloses = 2;

  Scan? _scan;
  late final Future<void> _read = _readList();
  Future<void> _written = Future.value();

  /// The page whose photo is being opened, if that's noted.
  String? _opening;

  /// Whether the camera or the phone's pictures are in front of the app.
  bool _isBehind = false;

  /// The pages photographed and not in a notebook yet; null if there are
  /// none. Those from before the app was closed too.
  Future<Scan?> current() async {
    await _read;
    return _scan;
  }

  Future<void> _readList() async {
    final Scan scan;
    try {
      final list = await _store.readList();
      if (list == null) return;
      scan = Scan.fromJson(jsonDecode(list));
    } on FormatException {
      return _store.clear();
    }
    if (!scan.isUnderWay) return _store.clear();
    _scan = scan;
  }

  Future<void> _save(Scan scan) {
    _scan = scan;
    return _written = _written
        .catchError((_) {})
        .then((_) => _store.writeList(jsonEncode(scan.toJson())));
  }

  /// Starts photographing pages for the notebook [notebookId], to go after
  /// [afterPageId], or for a new one in [folderId]. Pages that aren't in a
  /// notebook yet go along.
  Future<Scan> start({
    String? notebookId,
    String? afterPageId,
    String? folderId,
  }) async {
    final before = await current();
    final scan = (before ?? Scan(look: (await _settings.pageLooks()).scan))
        .goingTo(notebookId, afterPageId: afterPageId, folderId: folderId)
        .copyWith(isFinished: false);
    if (before == null) {
      // It's saved with its first photo.
      _scan = scan;
    } else {
      await _save(scan);
    }
    return scan;
  }

  /// Lets the user take a photo, and adds its page. Returns whether they
  /// took one.
  Future<bool> takePhoto() async =>
      await _add(() => _behind(() async => [?await _picker.takeFullPhoto()])) >
      0;

  /// Lets the user pick some of the phone's pictures, and adds a page for
  /// each. Returns how many they picked.
  Future<int> choosePhotos() => _add(
    () => _behind(
      () => _picker.choosePhotos(
        most: Scan.mostPages - (_scan?.pages.length ?? 0),
      ),
    ),
  );

  /// Fires when [addShared] added pages.
  Stream<void> get photosShared => _shared.stream;
  final _shared = StreamController<void>.broadcast();

  /// Adds a page for each of [photos], copies of pictures another app shared
  /// with this one. Returns how many: those there's no room for are deleted.
  Future<int> addShared(List<String> photos) async {
    try {
      return await _add(() async => photos);
    } finally {
      _shared.add(null);
    }
  }

  /// Does [start], then [addShared].
  Future<int> startWith(
    List<String> photos, {
    String? notebookId,
    String? afterPageId,
    String? folderId,
  }) async {
    await start(
      notebookId: notebookId,
      afterPageId: afterPageId,
      folderId: folderId,
    );
    return addShared(photos);
  }

  /// Does [take], which opens something in front of the app. Android may
  /// close the app meanwhile, which says nothing about the photo it's opening.
  Future<List<String>> _behind(Future<List<String>> Function() take) async {
    _isBehind = true;
    if (_opening case final id?) {
      _opening = null;
      await _store.opened(id);
    }
    try {
      return await take();
    } finally {
      _isBehind = false;
    }
  }

  /// Adds pages for the photos taken while Android had closed the app, if it
  /// had. Returns how many.
  Future<int> addLostPhotos() async {
    if (!(_scan?.isTaking ?? false)) return 0;
    return _add(() async {
      // They come in a moment after the app starts.
      for (var looks = 0; looks < _lostPhotoLooks; looks++) {
        final lost = await _picker.lostPhotos();
        if (lost.isNotEmpty) return lost;
        await Future<void>.delayed(_lostPhotoPause);
      }
      return const [];
    });
  }

  Future<int> _add(Future<List<String>> Function() take) async {
    final before = _scan;
    if (before == null) return 0;
    await _save(before.copyWith(isTaking: true));
    final added = <ScannedPage>[];
    try {
      final room = Scan.mostPages - before.pages.length;
      for (final path in await take()) {
        if (added.length == room) {
          await _picker.forget(path);
          continue;
        }
        final page = ScannedPage(id: _uuid.v7(), look: before.look);
        await _picker.keep(path, await _store.photoPath(page.id));
        added.add(page);
      }
    } finally {
      final scan = _scan;
      // The user may have thrown them all away meanwhile.
      if (scan != null) {
        await _save(
          scan.copyWith(pages: [...scan.pages, ...added], isTaking: false),
        );
      }
    }
    return added.length;
  }

  /// The photo of page [id], decoded, the right way up.
  Future<ui.Image> loadPhoto(String id) async =>
      _photos.load(await _store.photoPath(id));

  /// The picture made of a page, to draw, with at most [maxPixels] pixels.
  Future<ui.Image> loadPicture(String pictureId, {required int maxPixels}) =>
      _store
          .picturePath(pictureId)
          .then((path) => _decoder.decode(path, maxPixels: maxPixels));

  /// The picture made of a page, as a JPEG file.
  Future<Uint8List> readPicture(String pictureId) =>
      _store.readPicture(pictureId);

  /// Makes the picture of [page], looking for the page in its photo first if
  /// that isn't done. If something else was picked of it meanwhile, or it's
  /// gone, the picture is left out.
  ///
  /// Throws for a photo that closed the app each time. The app goes back to
  /// the pages when it starts, so it would never get to anything else.
  Future<void> makePicture(ScannedPage page) async {
    if (!_isBehind) {
      _opening = page.id;
      if (await _store.opening(page.id) >= _mostCloses) {
        _opening = null;
        throw StateError('Opening a photo closed the app');
      }
    }
    try {
      await _makePicture(page);
    } finally {
      if (_opening == page.id) {
        _opening = null;
        await _store.opened(page.id);
      }
    }
  }

  Future<void> _makePicture(ScannedPage page) async {
    final photo = await loadPhoto(page.id);
    final PhotoCorners corners;
    final Uint8List jpeg;
    try {
      corners =
          page.corners ?? await _photos.findPage(photo) ?? PhotoCorners.whole;
      if (!_isWanted(page)) return;
      jpeg = await _photos.straighten(
        photo,
        corners.beforeTurning(page.turns),
        look: page.look,
      );
    } finally {
      photo.dispose();
    }
    if (!_isWanted(page)) return;
    final pictureId = _uuid.v4();
    await _store.writePicture(pictureId, jpeg);
    if (_isWanted(page)) {
      await _replace(page, page.withPicture(pictureId, corners));
    } else {
      await _store.deletePicture(pictureId);
    }
  }

  bool _isWanted(ScannedPage page) => _scan?.pages.contains(page) ?? false;

  Future<void> _replace(ScannedPage page, ScannedPage after) => _save(
    _scan!.copyWith(
      pages: [for (final each in _scan!.pages) each == page ? after : each],
    ),
  );

  /// Picks something else of page [id].
  Future<void> pick(
    String id, {
    required PhotoCorners corners,
    required int turns,
    required PageLook look,
  }) async {
    final page = _scan?.pages.where((page) => page.id == id).firstOrNull;
    if (page == null) return;
    if (page.corners == corners && page.turns == turns && page.look == look) {
      return;
    }
    await _replace(
      page,
      page.picking(corners: corners, turns: turns, look: look),
    );
    await _forgetPicture(page);
  }

  /// Gives all pages [look], and those photographed next, also another time.
  Future<void> setLook(PageLook look) async {
    final scan = _scan;
    if (scan == null) return;
    final changed = [
      for (final page in scan.pages)
        if (page.look != look) page,
    ];
    await _save(
      scan.copyWith(
        look: look,
        pages: [
          for (final page in scan.pages)
            page.look == look ? page : page.picking(look: look),
        ],
      ),
    );
    await _settings.setPageLooks(
      (await _settings.pageLooks()).copyWith(scan: look),
    );
    for (final page in changed) {
      await _forgetPicture(page);
    }
  }

  Future<void> _forgetPicture(ScannedPage page) async {
    if (page.pictureId case final picture?) await _store.deletePicture(picture);
  }

  /// Moves the page at [from] to [to].
  Future<void> move(int from, int to) async {
    final scan = _scan;
    if (scan == null || from == to) return;
    final pages = [...scan.pages];
    pages.insert(to, pages.removeAt(from));
    await _save(scan.copyWith(pages: pages));
  }

  /// Takes page [id] out. Its photo stays until all is done, for [putBack].
  Future<void> remove(String id) async {
    final scan = _scan;
    if (scan == null) return;
    await _save(
      scan.copyWith(
        pages: [
          for (final page in scan.pages)
            if (page.id != id) page,
        ],
      ),
    );
  }

  /// Puts [page], which was taken out, back at [index].
  Future<void> putBack(ScannedPage page, int index) async {
    final scan = _scan;
    if (scan == null || scan.pages.any((each) => each.id == page.id)) return;
    await _save(
      scan.copyWith(
        pages: [...scan.pages]..insert(index.clamp(0, scan.pages.length), page),
      ),
    );
  }

  /// The user is done: the pages go in the notebook [newNotebookId], made for
  /// them, or in the one they were taken for. Those whose photos couldn't be
  /// read are left out.
  Future<void> finish({String? newNotebookId}) async {
    final scan = _scan;
    if (scan == null) return;
    await _save(
      (newNotebookId == null
              ? scan
              : scan.goingTo(newNotebookId, isNewNotebook: true))
          .copyWith(
            pages: [
              for (final page in scan.pages)
                if (page.pictureId != null) page,
            ],
            isFinished: true,
          ),
    );
  }

  /// Page [id] is in the notebook. Those left go after it, so none is put in
  /// twice if the app is closed in between.
  Future<void> added(String id) async {
    final scan = _scan;
    final page = scan?.pages.where((page) => page.id == id).firstOrNull;
    if (scan == null || page == null) return;
    final left = [
      for (final each in scan.pages)
        if (each != page) each,
    ];
    if (left.isEmpty) return clear();
    await _save(
      scan
          .goingTo(
            scan.notebookId,
            afterPageId: id,
            isNewNotebook: scan.isNewNotebook,
          )
          .copyWith(pages: left),
    );
    await _forgetPicture(page);
    await _store.deletePhoto(id);
  }

  /// Does [clear], unless there are pages to go on with.
  Future<void> clearIfDone() async {
    if (!(_scan?.isUnderWay ?? false)) await clear();
  }

  /// Deletes the photos and pictures of all the pages. What's photographed
  /// next is kept after that.
  Future<void> clear() {
    _scan = null;
    return _written = _written.catchError((_) {}).then((_) => _store.clear());
  }
}
