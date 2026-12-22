import 'package:lockin_z/data/services/app_files.dart';

/// Stands in for the files the app keeps on the device.
class FakeAppFiles implements AppFiles {
  /// The files' sizes, by path.
  final files = <String, int>{};

  /// How much the files made to share take.
  var shared = 0;

  @override
  Future<Map<String, int>> sizes() async => {
    ...files,
    if (shared > 0) 'cache/exports/Biology.pdf': shared,
  };

  @override
  Future<int> sharedSize() async => shared;

  @override
  Future<void> deleteShared() async => shared = 0;
}
