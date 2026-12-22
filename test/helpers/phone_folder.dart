import 'dart:async';

import 'package:lockin_z/data/services/phone_folder.dart';

/// Stands in for the folder in the device's Documents folder.
class FakePhoneFolder implements PhoneFolder {
  /// Whether the user lets the app keep files in it.
  var isAllowed = true;

  /// The paths of the files in it.
  final files = <String>{};

  final _saved = Completer<void>();

  /// Completes when the first file is there.
  Future<void> get saved => _saved.future;

  @override
  bool isNew = true;

  @override
  Future<bool> open() async {
    if (isAllowed) isNew = false;
    return isAllowed;
  }

  /// What [size] gives.
  var bytes = 0;

  @override
  Future<int> size() async => bytes;

  @override
  Future<String> save(
    String source,
    String path, {
    required Set<String> taken,
  }) async {
    files.add(path);
    if (!_saved.isCompleted) _saved.complete();
    return path;
  }

  @override
  Future<String> move(
    String path,
    String target, {
    required Set<String> taken,
  }) async {
    files
      ..remove(path)
      ..add(target);
    return target;
  }

  @override
  Future<void> delete(String path) async => files.remove(path);
}
