import 'dart:io';
import 'dart:isolate';

import 'package:path/path.dart' as p;

/// The size in bytes of every file in the folder at [root] and the folders
/// in it, by its path from there. Empty if there's no such folder. Runs on
/// another isolate, as there can be thousands.
Future<Map<String, int>> fileSizesIn(String root) => Isolate.run(() {
  final sizes = <String, int>{};
  void add(Directory folder) {
    for (final entity
        in _orNull(() => folder.listSync(followLinks: false)) ??
            const <FileSystemEntity>[]) {
      if (entity is Directory) {
        add(entity);
      } else if (entity is File) {
        if (_orNull(entity.lengthSync) case final size?) {
          sizes[p.relative(entity.path, from: root)] = size;
        }
      }
    }
  }

  add(Directory(root));
  return sizes;
});

/// What [read] gives, or null if it can't: a file may be gone by now, and
/// some folders the system keeps to itself.
T? _orNull<T>(T Function() read) {
  try {
    return read();
  } on FileSystemException {
    return null;
  }
}
