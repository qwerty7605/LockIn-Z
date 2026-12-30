import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

/// A sound that plays over and over.
abstract interface class LoopingSound {
  /// Makes it [volume] loud, from 0 to 1, over [time].
  void fade(double volume, Duration time);

  /// Fades it out over [time], then lets go of it.
  void end(Duration time);
}

/// Plays sound files with the phone's own player, which knows more kinds of
/// them than the app's sound engine, and reads long ones bit by bit.
class SoundFilePlayer {
  SoundFilePlayer({this._longestWait = const Duration(seconds: 15)});

  /// How long a file gets to be ready to play. A damaged one may never be.
  final Duration _longestWait;

  /// Where in each file it stopped last, by its path.
  final _stoppedAt = <String, Duration>{};
  final _playing = <_FileLoop>{};

  /// Like the app's other sounds, it plays beside those of other apps, and
  /// doesn't stop them.
  static AudioPlayer _newPlayer() => AudioPlayer(
    handleInterruptions: false,
    handleAudioSessionActivation: false,
  );

  /// Whether the phone can play the file at [path].
  Future<bool> canPlay(String path) async {
    final player = _newPlayer();
    try {
      await player.setFilePath(path).timeout(_longestWait);
      return true;
    } on Exception {
      return false;
    } finally {
      unawaited(player.dispose().catchError(_report));
    }
  }

  /// Plays the file at [path] over and over, from where it stopped last. It
  /// can't be heard until it's faded in.
  Future<LoopingSound> loop(String path) async {
    final player = _newPlayer();
    try {
      await player.setVolume(0);
      await player.setLoopMode(LoopMode.one);
      await player
          .setFilePath(path, initialPosition: _stoppedAt[path])
          .timeout(_longestWait);
    } catch (_) {
      unawaited(player.dispose().catchError(_report));
      rethrow;
    }
    late final _FileLoop loop;
    loop = _FileLoop(
      player,
      onEnding: (position) => _stoppedAt[path] = position,
      onEnded: () => _playing.remove(loop),
    );
    _playing.add(loop);
    // Completes only once playback stops.
    unawaited(player.play().catchError(_report));
    return loop;
  }

  /// Stops every file at once.
  Future<void> close() async {
    for (final loop in _playing.toList()) {
      await loop.close();
    }
  }
}

class _FileLoop implements LoopingSound {
  _FileLoop(this._player, {required this.onEnding, required this.onEnded}) {
    _errors = _player.errorStream.listen(
      (error) => _report(error, StackTrace.current),
    );
  }

  final AudioPlayer _player;

  /// Called with where it is as it starts to end.
  final ValueChanged<Duration> onEnding;
  final VoidCallback onEnded;

  late final StreamSubscription<PlayerException> _errors;
  double _volume = 0;
  Timer? _fading;
  bool _isEnding = false;

  static const _step = Duration(milliseconds: 50);

  @override
  void fade(double volume, Duration time) {
    if (!_isEnding) _fade(volume, time);
  }

  @override
  void end(Duration time) {
    if (_isEnding) return;
    _isEnding = true;
    onEnding(_player.position);
    _fade(0, time, then: () => unawaited(close().catchError(_report)));
  }

  /// The phone's player has no fading of its own, so it's done step by step.
  void _fade(double volume, Duration time, {VoidCallback? then}) {
    _fading?.cancel();
    var steps = time.inMilliseconds ~/ _step.inMilliseconds;
    // At once while a finger drags the volume: the next one comes before a
    // step is over.
    if (steps < 2) {
      _setVolume(volume);
      then?.call();
      return;
    }
    final change = (volume - _volume) / steps;
    _fading = Timer.periodic(_step, (timer) {
      steps--;
      _setVolume(steps == 0 ? volume : _volume + change);
      if (steps > 0) return;
      timer.cancel();
      then?.call();
    });
  }

  void _setVolume(double volume) {
    _volume = volume;
    unawaited(_player.setVolume(volume).catchError(_report));
  }

  Future<void> close() async {
    _isEnding = true;
    _fading?.cancel();
    onEnded();
    await _errors.cancel();
    await _player.dispose();
  }
}

void _report(Object error, StackTrace stackTrace) => FlutterError.reportError(
  FlutterErrorDetails(
    exception: error,
    stack: stackTrace,
    library: 'study timer sounds',
  ),
);
