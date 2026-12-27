import 'dart:io';

import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Opens the phone's email app with a message written in it, by asking
/// EmailApp.kt. Whether it's sent is up to the user, there.
class EmailApp {
  const EmailApp({this._folder = getTemporaryDirectory, this._isAndroid});

  static const _channel = MethodChannel('lockin_z/email');

  /// Where files are that may be deleted at any time.
  final Future<Directory> Function() _folder;

  /// Null to ask the device; tests don't run on one.
  final bool? _isAndroid;

  /// Writes [text] to the address [to], with [pictures], each a file's name
  /// and bytes. False if the device has no email app.
  Future<bool> write({
    required String to,
    required String subject,
    required String text,
    List<(String, Uint8List)> pictures = const [],
  }) async {
    if (!(_isAndroid ?? Platform.isAndroid)) return false;
    // Email apps may read them long after they opened, so they stay until
    // the next ones.
    final folder = Directory(p.join((await _folder()).path, 'reports'));
    if (await folder.exists()) await folder.delete(recursive: true);
    final paths = <String>[];
    for (final (name, bytes) in pictures) {
      final file = File(p.join(folder.path, name));
      await file.create(recursive: true);
      await file.writeAsBytes(bytes, flush: true);
      paths.add(file.path);
    }
    return await _channel.invokeMethod<bool>('write', {
          'to': to,
          'subject': subject,
          'text': text,
          'pictures': paths,
        }) ??
        false;
  }
}
