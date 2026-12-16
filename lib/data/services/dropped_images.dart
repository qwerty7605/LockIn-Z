import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../domain/models/image_drop.dart';

/// Images dragged onto the app from other apps, such as a Smart Select
/// capture in split screen. Android copies them into the app's cache and
/// passes them on through MainActivity.kt; elsewhere there are none yet.
class DroppedImages {
  static const _channel = MethodChannel('lockin_z/dropped_images');

  final _hovering = StreamController<bool>.broadcast();
  final _drops = StreamController<ImageDrop>.broadcast();
  bool _listening = false;

  /// Whether images are being dragged over the app, as that changes.
  Stream<bool> get hovering {
    _listen();
    return _hovering.stream;
  }

  /// Images as they're dropped.
  Stream<ImageDrop> get drops {
    _listen();
    return _drops.stream;
  }

  /// Takes dropped images while [accept] is true; otherwise Android shows
  /// they can't be dropped here.
  Future<void> accept(bool accept) async {
    if (!_supported) return;
    await _channel.invokeMethod<void>('accept', accept);
  }

  void _listen() {
    if (_listening || !_supported) return;
    _listening = true;
    _channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'hovering':
          _hovering.add(call.arguments as bool);
        case 'dropped':
          _drops.add(dropFrom(call.arguments as Map<Object?, Object?>));
      }
    });
  }

  /// Reads what MainActivity.kt sends when images are dropped.
  @visibleForTesting
  static ImageDrop dropFrom(Map<Object?, Object?> arguments) => ImageDrop(
    x: arguments['x']! as double,
    y: arguments['y']! as double,
    files: [
      for (final image in arguments['images']! as List<Object?>)
        if (image case {'path': final String path, 'name': final String name})
          (path: path, name: name),
    ],
    failed: arguments['failed']! as int,
  );

  static bool get _supported => !kIsWeb && Platform.isAndroid;
}
