import 'dart:async';

import 'package:lockin_z/data/services/opened_files.dart';
import 'package:lockin_z/domain/models/opened_file.dart';

/// Files "sent" by other apps, which tests add to [waiting].
class FakeOpenedFiles implements OpenedFiles {
  final waiting = <SentFiles>[];
  final _opened = StreamController<void>.broadcast();

  /// How often the copies taken last weren't needed any more.
  int timesDone = 0;

  /// What [take] waits for while a file is still being copied, if one is.
  Completer<SentFiles?>? copying;

  /// Another app opens or shares [files].
  void open(SentFiles files) {
    waiting.add(files);
    _opened.add(null);
  }

  /// Another app sends files that take a while to copy: until [copying] is
  /// completed.
  void openSlowly() {
    copying = Completer();
    _opened.add(null);
  }

  @override
  Stream<void> get opened => _opened.stream;

  @override
  Future<SentFiles?> take() async {
    final slow = copying;
    if (slow == null) return waiting.isEmpty ? null : waiting.removeAt(0);
    final sent = await slow.future;
    if (copying == slow) copying = null;
    return sent;
  }

  @override
  Future<void> giveUp() async {
    copying?.complete(null);
    copying = null;
  }

  @override
  Future<void> done() async => timesDone++;
}

/// One file sent by itself, called [name], which is [kind].
SentFiles sentFile(String path, FileKind kind, {String? name}) => SentFiles([
  OpenedFile(path: path, name: name ?? path.split('/').last, kind: kind),
]);
