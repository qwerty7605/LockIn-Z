import 'dart:convert';

import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/problem_repository.dart';
import 'package:lockin_z/data/services/device_info.dart';
import 'package:lockin_z/data/services/error_log.dart';
import 'package:lockin_z/data/services/photo_picker.dart';
import 'package:lockin_z/domain/models/problem_report.dart';

import 'photos.dart';

/// Notes errors in memory only, on a [FakeDeviceInfo].
ProblemRepository someProblems(
  AppDatabase db, {
  MemoryErrorLog? log,
  FakeDeviceInfo? device,
  PhotoPicker? picker,
}) => ProblemRepository(
  db,
  log: log ?? MemoryErrorLog(),
  device: device ?? FakeDeviceInfo(),
  picker: picker ?? FakePhotoPicker(),
);

/// Keeps the errors noted in memory, as the file would have them.
class MemoryErrorLog implements ErrorLog {
  MemoryErrorLog([this.text]);

  /// What's in the file; null if there's none.
  String? text;

  /// How often it was written, and what reading and writing it throw.
  int writes = 0;
  Object? error;

  @override
  Future<Object?> read() async {
    if (error case final error?) throw error;
    return text == null ? null : jsonDecode(text!);
  }

  @override
  Future<void> write(Object? json) async {
    if (error case final error?) throw error;
    writes++;
    text = jsonEncode(json);
  }
}

/// A phone that's the same wherever the tests run.
class FakeDeviceInfo implements DeviceInfo {
  FakeDeviceInfo([this.device = somePhone]);

  static const somePhone = DeviceFacts(
    system: 'Android 16',
    model: 'Xiaomi 2412DPC0AG',
    appVersion: '1.0.0 (2001)',
    memory: 8000000000,
    freeRoom: 23400000000,
  );

  DeviceFacts device;

  /// What asking the phone throws, if anything.
  Object? error;

  @override
  Future<DeviceFacts> facts() async {
    if (error case final error?) throw error;
    return device;
  }
}
