import 'dart:io';
import 'dart:typed_data';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// The font files the user downloaded or imported, each named by its key,
/// in storage only the app can change. They're installed in the app only:
/// Android doesn't let apps install fonts for the whole phone.
class FontStore {
  /// Keeps the files in [directory], or by default in the app's support
  /// folder.
  FontStore({Future<Directory> Function()? directory})
    : _findDirectory =
          directory ??
          (() async => Directory(
            p.join((await getApplicationSupportDirectory()).path, 'fonts'),
          ));

  final Future<Directory> Function() _findDirectory;

  // Found on first use, so creating the store touches no files.
  late final Future<Directory> _directory = _findDirectory();

  static const _extension = '.font';

  /// Keys can hold anything, such as slashes, so file names are encoded.
  Future<File> _file(String key) async => File(
    p.join((await _directory).path, '${Uri.encodeComponent(key)}$_extension'),
  );

  /// The keys of the fonts kept.
  Future<List<String>> keys() async {
    final directory = await _directory;
    if (!await directory.exists()) return [];
    return [
      await for (final entity in directory.list())
        if (entity is File && p.extension(entity.path) == _extension)
          Uri.decodeComponent(p.basenameWithoutExtension(entity.path)),
    ];
  }

  /// The path of the file of the font with [key], or null if it isn't
  /// kept.
  Future<String?> pathOf(String key) async {
    final file = await _file(key);
    return await file.exists() ? file.path : null;
  }

  Future<Uint8List?> read(String key) async {
    final file = await _file(key);
    return await file.exists() ? file.readAsBytes() : null;
  }

  Future<void> write(String key, Uint8List bytes) async {
    final file = await _file(key);
    await file.parent.create(recursive: true);
    // Under its own name only once it's whole.
    final part = await File('${file.path}.part').writeAsBytes(bytes);
    await part.rename(file.path);
  }

  Future<void> delete(String key) async {
    final file = await _file(key);
    if (await file.exists()) await file.delete();
  }
}
