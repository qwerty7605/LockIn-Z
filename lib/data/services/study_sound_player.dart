import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import '../../domain/models/study_timer.dart';
import 'calm_sounds.dart';
import 'sound_engine.dart';
import 'timer_sounds.dart';

// Made in top-level functions, as a function sent to another isolate takes
// along everything around it, which mustn't be the player.

/// [sound] as [makeCalmSound] makes it, away from the screen's thread, as
/// it takes a moment.
Future<Uint8List> makeCalmSoundAway(CalmSound sound) =>
    Isolate.run(() => makeCalmSound(sound)!);

/// [alarm] as [makeTimerAlarm] makes it, away from the screen's thread.
Future<Uint8List> makeTimerAlarmAway(TimerAlarm alarm) =>
    Isolate.run(() => makeTimerAlarm(alarm)!);

/// The study timer's sounds that play in the app: a calm sound while the
/// user focuses, and each alarm sound once, to hear it. Tests use a fake.
abstract interface class StudySoundPlayer {
  factory StudySoundPlayer() = SoloudStudySoundPlayer;

  /// Plays [sound] over and over at [volume], from 0 to 1, fading in, in
  /// place of the one playing.
  Future<void> playCalm(CalmSound sound, double volume);

  /// Makes the calm sound playing [volume] loud.
  void setCalmVolume(double volume);

  /// Fades the calm sound out.
  Future<void> stopCalm();

  /// Plays [alarm] once.
  Future<void> playAlarm(TimerAlarm alarm);

  /// Stops every sound and lets go of the phone's sound.
  Future<void> close();
}

/// [StudySoundPlayer] with SoLoud, the sound engine the writing sound uses.
class SoloudStudySoundPlayer implements StudySoundPlayer {
  SoloudStudySoundPlayer({SoundEngine? engine})
    : _engine = engine ?? SoundEngine.shared;

  final SoundEngine _engine;

  /// Not touched until a sound plays.
  SoLoud get _soloud => _engine.soloud;

  /// The sounds made so far, until the engine is let go.
  final _sources = <String, AudioSource>{};
  Future<void> _queue = Future.value();
  bool _isOpen = false;
  SoundHandle? _calm;
  CalmSound? _calmSound;
  double _calmVolume = StudyTimer.defaultCalmVolume;
  SoundHandle? _alarm;
  Timer? _closer;

  /// Runs [step] after the ones before it, so sounds start and stop in the
  /// order asked.
  Future<void> _then(Future<void> Function() step) =>
      _queue = _queue.then((_) => step()).catchError(_report);

  @override
  Future<void> playCalm(CalmSound sound, double volume) {
    _calmVolume = volume.clamp(0.0, 1.0);
    if (sound == CalmSound.none) return stopCalm();
    return _then(() async {
      _closer?.cancel();
      if (_calmSound == sound && _calm != null) {
        _fade(_calm!, _calmVolume, const Duration(milliseconds: 300));
        return;
      }
      _fadeOutCalm();
      final source = await _source(
        'calm-${sound.name}',
        () => makeCalmSoundAway(sound),
      );
      final handle = _soloud.play(source, volume: 0, looping: true);
      _fade(handle, _calmVolume, const Duration(milliseconds: 1500));
      _calm = handle;
      _calmSound = sound;
    });
  }

  @override
  void setCalmVolume(double volume) {
    _calmVolume = volume.clamp(0.0, 1.0);
    final handle = _calm;
    if (handle == null) return;
    _fade(handle, _calmVolume, const Duration(milliseconds: 60));
  }

  @override
  Future<void> stopCalm() => _then(() async {
    _fadeOutCalm();
    _closeSoon(const Duration(seconds: 3));
  });

  @override
  Future<void> playAlarm(TimerAlarm alarm) => _then(() async {
    if (makeTimerAlarm(alarm) == null) return;
    _closer?.cancel();
    final source = await _source(
      'alarm-${alarm.name}',
      () => makeTimerAlarmAway(alarm),
    );
    // One at a time, when tapped one after another.
    if (_alarm case final playing?) _fade(playing, 0, _shortFade, stop: true);
    _alarm = _soloud.play(source, volume: 0.9);
    _closeSoon(_soloud.getLength(source) + const Duration(seconds: 2));
  });

  @override
  Future<void> close() => _then(() async {
    _closer?.cancel();
    _calm = null;
    _calmSound = null;
    _alarm = null;
    await _letGo();
  });

  static const _shortFade = Duration(milliseconds: 40);

  void _fadeOutCalm() {
    final handle = _calm;
    _calm = null;
    _calmSound = null;
    if (handle != null) {
      _fade(handle, 0, const Duration(milliseconds: 900), stop: true);
    }
  }

  void _fade(
    SoundHandle handle,
    double volume,
    Duration time, {
    bool stop = false,
  }) {
    if (!_soloud.isInitialized) return;
    try {
      _soloud.fadeVolume(handle, volume, time, thenStop: stop);
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  /// The sound called [name], made by [make] the first time.
  Future<AudioSource> _source(
    String name,
    Future<Uint8List> Function() make,
  ) async {
    if (_sources[name] case final source?) return source;
    if (!_isOpen) {
      _isOpen = true;
      await _engine.open();
    }
    final bytes = await make();
    return _sources[name] = await _soloud.loadMem('$name.wav', bytes);
  }

  /// Lets go of the engine after [wait], unless a calm sound plays by then.
  void _closeSoon(Duration wait) {
    if (_calm != null) return;
    _closer?.cancel();
    _closer = Timer(wait, () {
      _closer = null;
      unawaited(
        _then(() async {
          if (_calm == null && _closer == null) await _letGo();
        }),
      );
    });
  }

  Future<void> _letGo() async {
    if (!_isOpen) return;
    _isOpen = false;
    _alarm = null;
    if (_soloud.isInitialized) {
      for (final source in _sources.values) {
        await _soloud.disposeSource(source);
      }
    }
    _sources.clear();
    await _engine.close();
  }

  static void _report(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'study timer sounds',
      ),
    );
  }
}
