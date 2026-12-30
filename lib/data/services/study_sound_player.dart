import 'dart:async';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import '../../domain/models/study_timer.dart';
import 'calm_sounds.dart';
import 'headphones.dart';
import 'sound_engine.dart';
import 'sound_file_player.dart';
import 'sound_store.dart';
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

/// The study timer's sounds that play in the app: a calm sound or one of the
/// user's files while they focus, and each alarm sound once, to hear it.
/// Tests use a fake.
abstract interface class StudySoundPlayer {
  factory StudySoundPlayer({SoundStore? files}) = DeviceStudySoundPlayer;

  /// Plays [sound] over and over at [volume], from 0 to 1, fading in, in
  /// place of the one playing.
  Future<void> playCalm(BackgroundSound sound, double volume);

  /// Makes the sound that [playCalm] plays [volume] loud.
  void setCalmVolume(double volume);

  /// Fades the sound that [playCalm] plays out, or silences it [atOnce].
  Future<void> stopCalm({bool atOnce = false});

  /// Says when headphones come off, just before the sound would go on from
  /// the loudspeaker.
  Stream<void> get headphonesOff;

  /// Whether this phone can play the file kept of [sound].
  Future<bool> canPlay(OwnSound sound);

  /// Plays [alarm] once.
  Future<void> playAlarm(TimerAlarm alarm);

  /// Stops every sound and lets go of the phone's sound.
  Future<void> close();
}

/// [StudySoundPlayer] with SoLoud, the sound engine the writing sound uses,
/// for the app's own sounds, and with the phone's player for the user's files.
class DeviceStudySoundPlayer implements StudySoundPlayer {
  DeviceStudySoundPlayer({SoundStore? files, SoundEngine? engine})
    : _files = files ?? SoundStore(),
      _engine = engine ?? SoundEngine.shared;

  final SoundStore _files;
  final _filePlayer = SoundFilePlayer();
  final SoundEngine _engine;

  /// Not touched until a sound plays.
  SoLoud get _soloud => _engine.soloud;

  /// The sounds made so far, until the engine is let go.
  final _sources = <String, AudioSource>{};
  Future<void> _queue = Future.value();
  bool _isOpen = false;
  LoopingSound? _calm;
  BackgroundSound? _calmSound;
  double _calmVolume = StudyTimer.defaultCalmVolume;
  SoundHandle? _alarm;
  Timer? _closer;

  /// Runs [step] after the ones before it, so sounds start and stop in the
  /// order asked.
  Future<void> _then(Future<void> Function() step) =>
      _queue = _queue.then((_) => step()).catchError(_report);

  @override
  Future<void> playCalm(BackgroundSound sound, double volume) {
    _calmVolume = volume.clamp(0.0, 1.0);
    if (sound == CalmSound.none) return stopCalm();
    return _then(() async {
      _closer?.cancel();
      if (_calm case final playing? when _calmSound == sound) {
        playing.fade(_calmVolume, const Duration(milliseconds: 300));
        return;
      }
      _endCalm(_longFade);
      if (sound is OwnSound) _closeSoon(_afterFade);
      final playing = switch (sound) {
        final CalmSound sound => await _loop(sound),
        final OwnSound sound => await _filePlayer.loop(
          await _files.pathOf(sound),
        ),
      };
      playing.fade(_calmVolume, const Duration(milliseconds: 1500));
      _calm = playing;
      _calmSound = sound;
    });
  }

  /// Starts [sound], which can't be heard until it's faded in.
  Future<LoopingSound> _loop(CalmSound sound) async {
    final source = await _source(
      'calm-${sound.name}',
      () => makeCalmSoundAway(sound),
    );
    return _EngineLoop(this, _soloud.play(source, volume: 0, looping: true));
  }

  @override
  void setCalmVolume(double volume) {
    _calmVolume = volume.clamp(0.0, 1.0);
    _calm?.fade(_calmVolume, const Duration(milliseconds: 60));
  }

  @override
  Future<void> stopCalm({bool atOnce = false}) => _then(() async {
    _endCalm(atOnce ? _shortFade : _longFade);
    _closeSoon(_afterFade);
  });

  @override
  Stream<void> get headphonesOff => const Headphones().cameOff;

  @override
  Future<bool> canPlay(OwnSound sound) async =>
      _filePlayer.canPlay(await _files.pathOf(sound));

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
    await _filePlayer.close();
    await _letGo();
  });

  /// Too short to hear, but it keeps the end of a sound from clicking.
  static const _shortFade = Duration(milliseconds: 40);
  static const _longFade = Duration(milliseconds: 900);

  /// When a sound that's fading out is over for sure.
  static const _afterFade = Duration(seconds: 3);

  void _endCalm(Duration fade) {
    _calm?.end(fade);
    _calm = null;
    _calmSound = null;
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

  /// Lets go of the engine after [wait], unless it plays a calm sound by
  /// then.
  void _closeSoon(Duration wait) {
    if (_calm is _EngineLoop) return;
    _closer?.cancel();
    _closer = Timer(wait, () {
      _closer = null;
      unawaited(
        _then(() async {
          if (_calm is! _EngineLoop && _closer == null) await _letGo();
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

/// One of the app's calm sounds, playing in the engine.
class _EngineLoop implements LoopingSound {
  _EngineLoop(this._player, this._handle);

  final DeviceStudySoundPlayer _player;
  final SoundHandle _handle;

  @override
  void fade(double volume, Duration time) =>
      _player._fade(_handle, volume, time);

  @override
  void end(Duration time) => _player._fade(_handle, 0, time, stop: true);
}
