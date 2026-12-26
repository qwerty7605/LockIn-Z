import 'dart:convert';
import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Keeps the errors the app notes in a small file only the app can open. It
/// isn't in the database, whose own errors are noted too, nor in backups.
class ErrorLog {
  ErrorLog({Future<Directory> Function()? folder})
    : _findFolder = folder ?? getApplicationSupportDirectory;

  final Future<Directory> Function() _findFolder;

  /// What's written is far smaller.
  static const _biggest = 1 << 20;

  Future<File> _file() async =>
      File(p.join((await _findFolder()).path, 'errors.json'));

  /// What [write] wrote last; null if there's nothing that can be read.
  Future<Object?> read() async {
    final file = await _file();
    if (!await file.exists() || await file.length() > _biggest) return null;
    try {
      return jsonDecode(
        utf8.decode(await file.readAsBytes(), allowMalformed: true),
      );
    } on FormatException {
      return null;
    }
  }

  Future<void> write(Object? json) async {
    final file = await _file();
    // In a file beside it first, so the phone going off in between leaves
    // the old one.
    final next = File('${file.path}.new');
    await next.parent.create(recursive: true);
    await next.writeAsString(jsonEncode(json), flush: true);
    await next.rename(file.path);
  }
}
