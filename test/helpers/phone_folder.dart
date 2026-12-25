import 'dart:async';

import 'package:lockin_z/data/services/phone_folder.dart';

/// Stands in for the folder in the device's Documents folder.
class FakePhoneFolder implements PhoneFolder {
  @override
  var isAvailable = true;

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

  /// The folder's path on the computer the tests run on; null if it's only
  /// pretended to be there.
  String? root;

  @override
  Future<String?> path() async => isAllowed ? root : null;

  /// How much room the device has left.
  var free = 1 << 40;

  @override
  Future<int> freeBytes() async => free;

  @override
  Future<bool> has(String path) async => files.contains(path);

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
