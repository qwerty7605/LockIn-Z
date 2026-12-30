import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/models/opened_file.dart';
import 'file_kind.dart';

/// Files other apps open or share with this one, such as a PDF tapped in
/// Gmail or photos from Messenger. Android copies them into the app's cache
/// and passes them on through OpenedFiles.kt; elsewhere there are none yet.
class OpenedFiles {
  static const _channel = MethodChannel('lockin_z/opened_files');

  /// Fires when another app sends files while this one runs. Take them with
  /// [take].
  late final Stream<void> opened = _listen();

  /// The copies of the files sent first; null if there are none. Waits for
  /// them if they're still being copied, which can take minutes: an app may
  /// only download them now. [giveUp] ends that.
  Future<SentFiles?> take() async {
    if (!_supported) return null;
    final sent = await _channel.invokeMapMethod<String, Object?>('take');
    return sent == null ? null : sentFrom(sent);
  }

  /// Forgets the files that are still being copied.
  Future<void> giveUp() async {
    if (_supported) await _channel.invokeMethod<void>('giveUp');
  }

  /// Deletes the copies taken last: they aren't needed any more.
  Future<void> done() async {
    if (_supported) await _channel.invokeMethod<void>('done');
  }

  /// Reads what OpenedFiles.kt answers.
  @visibleForTesting
  static Future<SentFiles> sentFrom(Map<String, Object?> sent) async =>
      SentFiles(
        [
          for (final file in sent['files'] as List<Object?>? ?? const [])
            if (file case {
              'path': final String path,
              'name': final String name,
            })
              OpenedFile(
                path: path,
                name: name,
                kind: await kindOfFile(path, name: name),
              ),
        ],
        failed: sent['failed'] as int? ?? 0,
        noRoom: sent['noRoom'] as bool? ?? false,
        leftOut: sent['leftOut'] as int? ?? 0,
      );

  Stream<void> _listen() {
    final controller = StreamController<void>.broadcast();
    if (_supported) {
      _channel.setMethodCallHandler((call) async {
        if (call.method == 'opened') controller.add(null);
      });
    }
    return controller.stream;
  }

  static bool get _supported => !kIsWeb && Platform.isAndroid;
}
