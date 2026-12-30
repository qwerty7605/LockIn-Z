import 'dart:typed_data';
import 'dart:ui' as ui;

import '../../domain/models/page_look.dart';
import '../../domain/models/photo_corners.dart';
import '../services/photo_picker.dart';
import '../services/photo_straightener.dart';
import '../services/picture_decoder.dart';
import 'settings_repository.dart';

/// Photos of handouts and boards on their way to a notebook's page: takes
/// them, finds the page or board in them, and makes it straight. It's all
/// done on the device. The app's copy of a photo goes once what's wanted of
/// it is on the page.
class PhotoRepository {
  PhotoRepository(
    this._settings, {
    PhotoPicker? picker,
    this._decoder = const PictureDecoder(),
    this._straightener = const PhotoStraightener(),
    this._lostPhotoPause = const Duration(milliseconds: 500),
  }) : _picker = picker ?? PhotoPicker();

  /// The most pixels a photo is worked on with, so small print stays
  /// readable: about 8 million, 32 MB of memory.
  static const maxPixels = 8 << 20;

  final SettingsRepository _settings;
  final PhotoPicker _picker;
  final PictureDecoder _decoder;
  final PhotoStraightener _straightener;

  /// How long to wait before looking for a lost photo again.
  final Duration _lostPhotoPause;

  /// How often to look for one: for 10 seconds, on slow phones.
  static const _lostPhotoLooks = 20;

  Future<void>? _lookingForLost;
  ({String notebookId, String path})? _lost;

  /// The path of a photo taken now, for notebook [notebookId], or null if
  /// the user didn't take one.
  Future<String?> takePhoto(String notebookId) async {
    // Android may close the app to give the camera its memory. The photo is
    // found with [notebookOfLostPhoto] then.
    await _settings.setPhotoNotebook(notebookId);
    try {
      return await _picker.takePhoto();
    } finally {
      await _settings.setPhotoNotebook(null);
    }
  }

  /// The notebook a photo was taken for while Android had closed the app;
  /// null if there's none. Asked as the app starts, so it can go back to the
  /// notebook, which then takes the photo with [lostPhoto].
  Future<String?> notebookOfLostPhoto() async {
    await (_lookingForLost ??= _lookForLost());
    return _lost?.notebookId;
  }

  Future<void> _lookForLost() async {
    final notebookId = await _settings.photoNotebook();
    if (notebookId == null) return;
    await _settings.setPhotoNotebook(null);
    // The camera's photo comes in a moment after the app starts.
    for (var looks = 0; looks < _lostPhotoLooks; looks++) {
      if (await _picker.lostPhoto() case final path?) {
        _lost = (notebookId: notebookId, path: path);
        return;
      }
      await Future<void>.delayed(_lostPhotoPause);
    }
  }

  /// The path of the photo taken for notebook [notebookId] while Android
  /// had closed the app, once; null if there's none.
  Future<String?> lostPhoto(String notebookId) async {
    await _lookingForLost;
    final lost = _lost;
    if (lost == null || lost.notebookId != notebookId) return null;
    _lost = null;
    return lost.path;
  }

  /// The photo at [path], decoded, the right way up.
  Future<ui.Image> load(String path) =>
      _decoder.decode(path, maxPixels: maxPixels);

  /// Where the paper or board in [photo] is; null if none is clear.
  Future<PhotoCorners?> findPage(ui.Image photo) =>
      _straightener.findPage(photo);

  /// What's between [corners] in [photo] seen straight on, with [look], as a
  /// JPEG file.
  Future<Uint8List> straighten(
    ui.Image photo,
    PhotoCorners corners, {
    PageLook look = PageLook.photo,
  }) => _straightener.straighten(photo, corners, look: look);

  /// What [straighten] makes, small, to show while the user picks.
  Future<ui.Image> preview(
    ui.Image photo,
    PhotoCorners corners, {
    PageLook look = PageLook.photo,
  }) => _straightener.preview(photo, corners, look: look);

  /// The look picked last for a photo that went on a page.
  Future<PageLook> look() async => (await _settings.pageLooks()).photo;

  Future<void> setLook(PageLook look) async => _settings.setPageLooks(
    (await _settings.pageLooks()).copyWith(photo: look),
  );

  /// Deletes the app's copy of the photo at [path].
  Future<void> forget(String path) => _picker.forget(path);
}
