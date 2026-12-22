import 'package:flutter_soloud/flutter_soloud.dart';

/// SoLoud, the sound engine, shared by the app's sounds: the writing
/// sound, and the study timer's. It starts with the first that needs it,
/// and stops when the last lets go, so one closing doesn't cut off another.
class SoundEngine {
  SoundEngine._();

  static final shared = SoundEngine._();

  SoLoud get soloud => SoLoud.instance;

  int _users = 0;
  Future<void>? _starting;

  /// Starts the engine if it isn't running. Each [open] needs a [close].
  Future<SoLoud> open() async {
    _users++;
    await (_starting ??= _start());
    return soloud;
  }

  Future<void> _start() async {
    // A small buffer, so the writing sound keeps up with the pen.
    if (!soloud.isInitialized) {
      await soloud.init(bufferSize: 1024, channels: Channels.mono);
    }
  }

  /// Stops the engine, and lets go of all its sounds, once nothing uses it.
  Future<void> close() async {
    if (_users == 0 || --_users > 0) return;
    final starting = _starting;
    _starting = null;
    if (starting == null) return;
    try {
      await starting;
    } on Object {
      // It never started.
      return;
    }
    if (soloud.isInitialized) soloud.deinit();
  }
}
