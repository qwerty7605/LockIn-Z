import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/models/notebook_file.dart';

/// Files other apps open with this one, such as a notebook file tapped in
/// Files, Gmail or Drive. Android passes them on through MainActivity.kt;
/// elsewhere there are none yet.
class OpenedFiles {
  static const _channel = MethodChannel('lockin_z/opened_files');

  /// Fires when a file was opened, once it's copied into the app. Take it
  /// with [take].
  late final Stream<void> opened = _listen();

  /// The copy of the file opened last; null if there's none, not yet, or it
  /// was taken already.
  Future<OpenedFile?> take() async {
    if (!_supported) return null;
    final file = await _channel.invokeMapMethod<String, String>('take');
    if (file == null) return null;
    return OpenedFile(path: file['path']!, name: file['name']!);
  }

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
