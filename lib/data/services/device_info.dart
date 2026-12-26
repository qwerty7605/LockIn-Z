import 'dart:io';

import 'package:flutter/services.dart';

import '../../domain/models/noted_error.dart';
import '../../domain/models/problem_report.dart';

/// What device this is, which version of the app is on it, and how Android
/// closed the app lately. Asks DeviceFacts.kt.
class DeviceInfo {
  const DeviceInfo();

  static const _channel = MethodChannel('lockin_z/device');

  /// More than the system only on Android, for now.
  Future<DeviceFacts> facts() async {
    if (!Platform.isAndroid) {
      return DeviceFacts(
        system:
            '${Platform.operatingSystem} ${Platform.operatingSystemVersion}',
      );
    }
    final facts = await _channel.invokeMapMethod<String, Object?>('facts');
    return read(facts ?? const {});
  }

  /// The facts as DeviceFacts.kt answers them.
  static DeviceFacts read(Map<String, Object?> facts) {
    final maker = NotedError.codeName(facts['maker']);
    final model = NotedError.codeName(facts['model']);
    final version = NotedError.codeName(facts['version']);
    final build = facts['build'];
    return DeviceFacts(
      system: 'Android ${NotedError.codeName(facts['android']) ?? '?'}',
      model: maker == null || model == null
          ? model ?? maker
          // Some makers put their name in the model's.
          : model.toLowerCase().startsWith(maker.toLowerCase())
          ? model
          : '$maker $model',
      appVersion: version == null
          ? null
          : build is int
          ? '$version ($build)'
          : version,
      updatedAt: _time(facts['updatedAt']),
      memory: _bytes(facts['memory']),
      freeRoom: _bytes(facts['freeRoom']),
      closings: [
        for (final closing in _maps(facts['closings']))
          if ((_time(closing['at']), _reasons[closing['reason']])
              case (final at?, final reason?)
              // Android closes apps nobody looks at whenever it needs their
              // memory. That's no problem.
              when reason != ClosingReason.noMemory || closing['inUse'] == true)
            (at: at, reason: reason),
      ],
      crashes: [
        for (final crash in _maps(facts['crashes']))
          ?NotedError.fromJson(crash),
      ],
    );
  }

  /// Android's numbers for them, in `ApplicationExitInfo`.
  static const _reasons = {
    3: ClosingReason.noMemory,
    4: ClosingReason.crash,
    5: ClosingReason.nativeCrash,
    6: ClosingReason.stuck,
    7: ClosingReason.couldNotStart,
    9: ClosingReason.usedTooMuch,
  };

  static Iterable<Map<String, Object?>> _maps(Object? list) => [
    if (list is List)
      for (final each in list)
        if (each is Map)
          {
            for (final MapEntry(:key, :value) in each.entries)
              if (key is String) key: value,
          },
  ];

  static DateTime? _time(Object? milliseconds) =>
      milliseconds is int && milliseconds > 0 && milliseconds < 1 << 43
      ? DateTime.fromMillisecondsSinceEpoch(milliseconds)
      : null;

  static int? _bytes(Object? value) =>
      value is int && value >= 0 ? value : null;
}
