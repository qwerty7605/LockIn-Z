import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Takes a photo with the camera, or picks one from the phone's pictures,
/// for the app to read. Either way the app gets a copy of its own in its
/// temporary files, which [forget] deletes once it's read. A picture picked
/// from the phone's pictures stays where it is.
class PhotoPicker {
  PhotoPicker([
    ImagePicker? picker,
    Future<List<Directory>> Function()? temporaryFolders,
  ]) : _picker = picker ?? ImagePicker(),
       _temporaryFolders = temporaryFolders ?? _appTemporaryFolders;

  final ImagePicker _picker;
  final Future<List<Directory>> Function() _temporaryFolders;

  /// The path of a photo taken now, or null if the user didn't take one.
  Future<String?> takePhoto() async => (await _picker.pickImage(
    source: ImageSource.camera,
    maxWidth: _largest,
    maxHeight: _largest,
  ))?.path;

  /// The path of a picture the user picked, or null.
  Future<String?> choosePhoto() async => (await _picker.pickImage(
    source: ImageSource.gallery,
    maxWidth: _largest,
    maxHeight: _largest,
  ))?.path;

  /// The path of the photo taken last, if Android closed the app to give
  /// the camera its memory, so [takePhoto] couldn't return it; null if that
  /// didn't happen. It's given once.
  Future<String?> lostPhoto() async =>
      defaultTargetPlatform == TargetPlatform.android
      ? (await _picker.retrieveLostData()).file?.path
      : null;

  /// Deletes the app's copy of the photo at [path], which [takePhoto] or
  /// [choosePhoto] gave, with the other copies the picker left of it and
  /// of photos before it. Only files in the app's temporary folders are
  /// deleted, so a picture in the phone's pictures is never touched.
  Future<void> forget(String path) async {
    final folders = await _temporaryFolders();
    bool isTemporary(String path) =>
        folders.any((folder) => p.isWithin(folder.path, path));
    for (final folder in folders) {
      await _forgetLeftovers(folder);
    }
    if (!isTemporary(path)) return;
    await _delete(File(path));
    final folder = File(path).parent;
    if (_isPickerFolder(folder) && isTemporary(folder.path)) {
      await _deleteIfEmpty(folder);
    }
  }

  /// Android's picker copies a picture picked from the phone's pictures
  /// into a folder of its own, named like a UUID, then makes a smaller copy
  /// beside that folder, named `scaled_` and the picture's name, and keeps
  /// both. A photo taken leaves only its smaller copy.
  static Future<void> _forgetLeftovers(Directory folder) async {
    final List<FileSystemEntity> entries;
    try {
      entries = await folder.list().toList();
    } on FileSystemException {
      return;
    }
    final names = <String>{};
    for (final entry in entries) {
      final name = p.basename(entry.path);
      if (entry is File && name.startsWith(_smaller)) {
        names.add(name.substring(_smaller.length));
        await _delete(entry);
      }
    }
    if (names.isEmpty) return;
    for (final entry in entries) {
      if (entry is! Directory || !_isPickerFolder(entry)) continue;
      var deleted = false;
      for (final name in names) {
        deleted = await _delete(File(p.join(entry.path, name))) || deleted;
      }
      if (deleted) await _deleteIfEmpty(entry);
    }
  }

  static bool _isPickerFolder(Directory folder) =>
      _uuid.hasMatch(p.basename(folder.path));

  /// Deletes [file] if it's there. Returns whether it was.
  static Future<bool> _delete(File file) async {
    try {
      if (!await file.exists()) return false;
      await file.delete();
      return true;
    } on FileSystemException {
      return false;
    }
  }

  static Future<void> _deleteIfEmpty(Directory folder) async {
    try {
      if (await folder.list().isEmpty) await folder.delete();
    } on FileSystemException {
      // Gone already, or something else is in it.
    }
  }

  /// Android's picker keeps its copies in the app's cache folder, which
  /// path_provider calls temporary; iOS's in the app's own temporary
  /// folder, which Dart calls the system's.
  static Future<List<Directory>> _appTemporaryFolders() async => [
    await getTemporaryDirectory(),
    if (Platform.isIOS) Directory.systemTemp,
  ];

  /// Big enough for small print to read, small enough to read quickly.
  static const _largest = 3000.0;

  static const _smaller = 'scaled_';

  static final _uuid = RegExp(
    r'^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$',
  );
}
