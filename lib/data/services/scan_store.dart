import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/models/outside_values.dart';

/// The folder pages being photographed wait in, where only the app can use
/// it: their photos, the pictures made of them, and a list of them. The
/// system doesn't clear it, unlike the folder the camera's photos come in.
class ScanStore {
  /// Uses [directory], by default a folder in the app's own.
  ScanStore({Future<Directory> Function()? directory})
    : _findDirectory = directory ?? _appDirectory;

  static Future<Directory> _appDirectory() async =>
      Directory(p.join((await getApplicationSupportDirectory()).path, 'scan'));

  static const _list = 'pages.json';

  final Future<Directory> Function() _findDirectory;
  late final Future<Directory> _directory = _findDirectory();

  /// The list as it was written last, or null if there's none. A damaged one
  /// is given as it is.
  Future<String?> readList() async {
    final file = File(await _pathOf(_list));
    if (!await file.exists()) return null;
    return utf8.decode(await file.readAsBytes(), allowMalformed: true);
  }

  /// Writes the list. If the app is closed meanwhile, the one before stays.
  Future<void> writeList(String list) async {
    final path = await _pathOf(_list);
    await Directory(p.dirname(path)).create(recursive: true);
    final file = File('$path.new');
    await file.writeAsString(list, flush: true);
    await file.rename(path);
  }

  /// Where the photo with [id] is.
  Future<String> photoPath(String id) async => _pathOf('${_checked(id)}.photo');

  /// Where the picture with [id] is.
  Future<String> picturePath(String id) async => _pathOf('${_checked(id)}.jpg');

  Future<void> writePicture(String id, Uint8List jpeg) async =>
      File(await picturePath(id)).writeAsBytes(jpeg, flush: true);

  Future<Uint8List> readPicture(String id) async =>
      File(await picturePath(id)).readAsBytes();

  Future<void> deletePhoto(String id) async {
    await _delete(await photoPath(id));
    await opened(id);
  }

  /// Notes that the photo with [id] is being opened, until it's [opened].
  /// Returns how often that was noted before, and the app closed meanwhile.
  Future<int> opening(String id) async {
    final file = File(await _openingPath(id));
    final before = await file.exists() ? await file.length() : 0;
    // A byte each time.
    await file.writeAsBytes(const [0], mode: FileMode.append);
    return before;
  }

  /// Opening the photo with [id] didn't close the app.
  Future<void> opened(String id) async => _delete(await _openingPath(id));

  Future<String> _openingPath(String id) async =>
      _pathOf('${_checked(id)}.opening');

  Future<void> deletePicture(String id) async => _delete(await picturePath(id));

  /// Deletes all that's in it, the list first: without it, nothing else
  /// counts.
  Future<void> clear() async {
    final directory = await _directory;
    await _delete(await _pathOf(_list));
    if (await directory.exists()) await directory.delete(recursive: true);
  }

  Future<String> _pathOf(String name) async =>
      p.join((await _directory).path, name);

  static Future<void> _delete(String path) async {
    final file = File(path);
    if (await file.exists()) await file.delete();
  }

  static String _checked(String id) =>
      isId(id) ? id : throw ArgumentError.value(id, 'id', 'Not an ID');
}
