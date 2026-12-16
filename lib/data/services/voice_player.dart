import 'dart:async';

import 'package:audio_session/audio_session.dart';
import 'package:flutter/foundation.dart';
import 'package:just_audio/just_audio.dart';

/// Plays recordings.
class VoicePlayer {
  const VoicePlayer();

  /// Opens the audio file at [path] to play. Close it when done.
  Future<AudioPlayback> open(String path) async {
    // Set each time: on iOS, recording leaves the session set up to record.
    // Spoken audio pauses, rather than getting quieter, while other apps
    // speak, so no words are missed.
    final session = await AudioSession.instance;
    await session.configure(const AudioSessionConfiguration.speech());
    final player = AudioPlayer();
    try {
      final duration = await player.setFilePath(path);
      return _JustAudioPlayback(player, duration ?? Duration.zero);
    } catch (_) {
      await player.dispose();
      rethrow;
    }
  }
}

/// A recording, opened to play.
abstract interface class AudioPlayback {
  /// How long it is.
  Duration get duration;

  /// Where playback is, while it plays and after seeking.
  Stream<Duration> get positions;

  /// Whether it's playing, as that changes. It stops by itself at the end.
  Stream<bool> get playing;

  /// Plays from where it is, or from the start once it has ended.
  Future<void> play();

  Future<void> pause();
  Future<void> seek(Duration position);

  /// Plays faster or slower, at the same pitch.
  Future<void> setSpeed(double speed);

  Future<void> close();
}

class _JustAudioPlayback implements AudioPlayback {
  _JustAudioPlayback(this._player, this.duration) {
    // just_audio stays "playing" at the end until paused.
    _ends = _player.processingStateStream
        .where((state) => state == ProcessingState.completed)
        .listen((_) => _player.pause().catchError(_report));
    _errors = _player.errorStream.listen(
      (error) => _report(error, StackTrace.current),
    );
  }

  final AudioPlayer _player;
  late final StreamSubscription<ProcessingState> _ends;
  late final StreamSubscription<PlayerException> _errors;

  @override
  final Duration duration;

  @override
  Stream<Duration> get positions => _player.positionStream;

  @override
  Stream<bool> get playing => _player.playingStream;

  @override
  Future<void> play() async {
    if (_player.processingState == ProcessingState.completed) {
      await _player.seek(Duration.zero);
    }
    // Completes only once playback stops.
    unawaited(_player.play().catchError(_report));
  }

  @override
  Future<void> pause() => _player.pause();

  @override
  Future<void> seek(Duration position) => _player.seek(position);

  @override
  Future<void> setSpeed(double speed) => _player.setSpeed(speed);

  @override
  Future<void> close() async {
    await _ends.cancel();
    await _errors.cancel();
    await _player.dispose();
  }
}

void _report(Object error, StackTrace stackTrace) => FlutterError.reportError(
  FlutterErrorDetails(exception: error, stack: stackTrace, library: 'playback'),
);
