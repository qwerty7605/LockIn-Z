import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/models/page_image.dart';
import 'file_names.dart';
import 'move_file.dart';

/// The image files notebooks show, each named by its ID with its format's
/// extension, like `<id>.png`, in storage only the app can change.
class ImageStore {
  /// Keeps the files in [directory], or by default in the app's support
  /// folder.
  ImageStore({Future<Directory> Function()? directory})
    : _findDirectory = directory ?? _appDirectory;

  /// Keeps the pictures of stickers, apart from notebooks' in the app's
  /// support folder.
  ImageStore.stickers() : _findDirectory = _stickersDirectory;

  /// Keeps notebooks' cover pictures, apart from what's on their pages.
  ImageStore.covers() : _findDirectory = _coversDirectory;

  /// Keeps the photos behind class schedules' pictures.
  ImageStore.schedulePhotos() : _findDirectory = _schedulePhotosDirectory;

  static Future<Directory> _schedulePhotosDirectory() async => Directory(
    p.join((await getApplicationSupportDirectory()).path, 'schedule_photos'),
  );

  static Future<Directory> _coversDirectory() async => Directory(
    p.join((await getApplicationSupportDirectory()).path, 'covers'),
  );

  static Future<Directory> _appDirectory() async => Directory(
    p.join((await getApplicationSupportDirectory()).path, 'images'),
  );

  static Future<Directory> _stickersDirectory() async => Directory(
    p.join((await getApplicationSupportDirectory()).path, 'stickers'),
  );

  final Future<Directory> Function() _findDirectory;

  // Found on first use, so creating the store touches no files.
  late final Future<Directory> _directory = _findDirectory();

  Future<String> pathOf(String fileId, ImageFormat format) async =>
      p.join((await _directory).path, fileName(fileId, format));

  /// The name of the file kept for [fileId].
  static String fileName(String fileId, ImageFormat format) =>
      '${safeFileId(fileId)}.${format.extension}';

  /// Keeps [bytes] as [fileId].
  Future<void> write(String fileId, ImageFormat format, Uint8List bytes) async {
    final directory = await _directory;
    await directory.create(recursive: true);
    await File(await pathOf(fileId, format)).writeAsBytes(bytes, flush: true);
  }

  /// The bytes kept as [fileId].
  Future<Uint8List> read(String fileId, ImageFormat format) async =>
      File(await pathOf(fileId, format)).readAsBytes();

  /// Keeps the file at [sourcePath] as [fileId], moving it here.
  Future<void> moveIn(
    String fileId,
    ImageFormat format,
    String sourcePath,
  ) async => moveFileIn(sourcePath, await pathOf(fileId, format));

  /// Deletes the file kept for [fileId], whatever its format.
  Future<void> delete(String fileId) async {
    for (final format in ImageFormat.values) {
      final file = File(await pathOf(fileId, format));
      if (await file.exists()) await file.delete();
    }
  }

  /// The IDs of all the files kept.
  Future<Set<String>> fileIds() async {
    final directory = await _directory;
    if (!await directory.exists()) return {};
    final extensions = {
      for (final format in ImageFormat.values) '.${format.extension}',
    };
    return {
      await for (final entity in directory.list())
        if (entity is File && extensions.contains(p.extension(entity.path)))
          p.basenameWithoutExtension(entity.path),
    };
  }
}
