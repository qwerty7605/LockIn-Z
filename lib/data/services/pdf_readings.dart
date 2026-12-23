import 'dart:io';

import 'package:path/path.dart' as p;

import 'file_names.dart';

/// Remembers which PDF was being read when the app closed by itself.
///
/// A PDF can be made so that reading it takes more memory than there is, or
/// never ends. The app would then close, or hang until the user closes it,
/// each time: whenever the notes are searched, for one. So a small file says
/// which PDF is being read. If it's still there when the app starts again,
/// that PDF is left out until the user asks for it.
class PdfReadings {
  /// Keeps its files in [folder], with the PDFs; if that's null, it keeps
  /// nothing.
  PdfReadings(this._folder, {this.endless = const Duration(seconds: 20)});

  final Future<Directory> Function()? _folder;

  /// How long a reading takes that may never end.
  final Duration endless;

  /// The PDFs being read, the first asked for in front: it's the one the
  /// others wait for.
  final _reading = <({String fileId, Stopwatch time})>[];

  /// The one the file says is being read.
  String? _noted;

  bool _inFront = true;

  /// Where the files are, once [_leftOut] is known.
  Directory? _found;

  /// The PDFs left out, once they're known.
  Set<String>? _leftOut;

  late final Future<Set<String>> _loading = _load();

  /// Whether the user is in the app. Elsewhere, they or the device may close
  /// it at any time, which says nothing about the PDF being read, unless
  /// that takes so long that it may never end.
  set inFront(bool value) {
    if (_inFront == value) return;
    _inFront = value;
    _note();
  }

  /// Whether the app closed while it read the PDF [fileId].
  Future<bool> isLeftOut(String fileId) async =>
      (_leftOut ?? await _loading).contains(fileId);

  /// Doesn't leave [fileId] out any more.
  Future<void> allow(String fileId) async {
    if (!(_leftOut ?? await _loading).remove(fileId)) return;
    if (_found case final folder?) {
      _try(_leftOutFile(folder, fileId).deleteSync);
    }
  }

  /// Does [read], which reads the PDF [fileId].
  Future<T> during<T>(String fileId, Future<T> Function() read) async {
    // What was noted last time is read before anything is noted now.
    if (_leftOut == null) await _loading;
    final reading = (fileId: fileId, time: Stopwatch()..start());
    _reading.add(reading);
    _note();
    try {
      return await read();
    } finally {
      _reading.remove(reading);
      _note();
    }
  }

  /// Has the file say what's read now. At once, not when the device gets to
  /// it: the app may close any moment.
  void _note() {
    final folder = _found;
    if (folder == null) return;
    final first = _reading.firstOrNull;
    final noted = first != null && (_inFront || first.time.elapsed >= endless)
        ? first.fileId
        : null;
    if (noted == _noted) return;
    _noted = noted;
    _try(() {
      final file = _readingFile(folder);
      if (noted == null) {
        file.deleteSync();
      } else {
        file.writeAsStringSync(noted);
      }
    });
  }

  Future<Set<String>> _load() async {
    final leftOut = <String>{};
    if (await _folder?.call() case final folder?) {
      _try(() {
        if (!folder.existsSync()) return;
        final reading = _readingFile(folder);
        if (reading.existsSync()) {
          final fileId = reading.readAsStringSync();
          reading.deleteSync();
          _leftOutFile(folder, fileId).createSync();
        }
      });
      _try(() {
        if (!folder.existsSync()) return;
        for (final file in folder.listSync()) {
          if (p.extension(file.path) != _leftOutExtension) continue;
          final fileId = p.basenameWithoutExtension(file.path);
          if (File(p.join(folder.path, '$fileId.pdf')).existsSync()) {
            leftOut.add(fileId);
          } else {
            // Its PDF is gone, as when the app closed while importing it.
            file.deleteSync();
          }
        }
      });
      _found = folder;
    }
    return _leftOut = leftOut;
  }

  static const _leftOutExtension = '.leftout';

  static File _readingFile(Directory folder) =>
      File(p.join(folder.path, 'reading'));

  static File _leftOutFile(Directory folder, String fileId) =>
      File(p.join(folder.path, '${safeFileId(fileId)}$_leftOutExtension'));

  /// Goes on if a file can't be written, as on a full device: PDFs can be
  /// read without this.
  static void _try(void Function() write) {
    try {
      write();
    } on FileSystemException {
      // Not noted, then.
    } on ArgumentError {
      // Nor is what can't be the name of one of the app's own files.
    }
  }
}
