import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import 'writing_sounds.dart';

export 'writing_sounds.dart' show WritingSoundKind;

/// Plays the sound of writing on paper while a line is drawn: louder and a
/// little higher the faster the pen moves, quiet when it rests.
abstract interface class WritingSound {
  /// Gets the sounds ready, so the first line sounds at once.
  Future<void> open();

  /// A line of [kind] starts, at [volume] from 0 to 1.
  void start(WritingSoundKind kind, {required double volume});

  /// The pen moves at [speed], in logical pixels a second.
  void move(double speed);

  /// The line ends.
  void stop();

  /// Lets go of the phone's sound, until [open] is called again. Each
  /// [open] needs a [close].
  Future<void> close();
}

/// [WritingSound] with SoLoud, a sound engine for games, which starts and
/// changes sounds within a few milliseconds.
class SoloudWritingSound implements WritingSound {
  SoloudWritingSound({SoLoud? soloud}) : _given = soloud;

  final SoLoud? _given;

  /// Not touched until the sound opens.
  late final SoLoud _soloud = _given ?? SoLoud.instance;

  /// How many editors have it open: it closes when the last one does.
  int _users = 0;
  final _sources = <WritingSoundKind, AudioSource>{};
  Future<void>? _opening;
  SoundHandle? _playing;
  Timer? _follower;
  final _clock = Stopwatch()..start();
  final _random = math.Random();
  Duration _movedAt = Duration.zero;
  double _speed = 0;
  double _loudness = 0;
  double _volume = 1;

  /// How fast the pen goes, in logical pixels a second, when the sound is
  /// at its loudest.
  static const fullSpeed = 600.0;

  /// Slower than this makes no sound, as when the pen nearly rests.
  static const quietSpeed = 12.0;

  /// How often the sound follows the pen.
  static const _followEvery = Duration(milliseconds: 16);

  /// A pen that hasn't moved for this long has stopped.
  static const _stillAfter = Duration(milliseconds: 60);

  @override
  Future<void> open() {
    _users++;
    return _opening ??= _open();
  }

  Future<void> _open() async {
    try {
      if (!_soloud.isInitialized) {
        // A small buffer, so the sound keeps up with the pen.
        await _soloud.init(bufferSize: 1024, channels: Channels.mono);
      }
      for (final kind in WritingSoundKind.values) {
        _sources[kind] = await _soloud.loadMem(
          'writing-${kind.name}.wav',
          makeWritingSound(kind),
        );
      }
    } catch (error, stackTrace) {
      // Writing works the same without its sound.
      _report(error, stackTrace);
    }
  }

  @override
  void start(WritingSoundKind kind, {required double volume}) {
    stop();
    // Not ready yet: this line goes without.
    final source = _sources[kind];
    if (source == null || !_soloud.isInitialized) return;
    _volume = volume.clamp(0.0, 1.0);
    _speed = 0;
    _loudness = 0;
    _movedAt = _clock.elapsed;
    try {
      final handle = _soloud.play(
        source,
        volume: 0,
        looping: true,
        paused: true,
      );
      // Each line starts somewhere else in the sound, so they don't all
      // begin alike.
      unawaited(
        _soloud.seek(handle, Duration(milliseconds: _random.nextInt(1500))),
      );
      _soloud.setPause(handle, false);
      _playing = handle;
      _follower = Timer.periodic(_followEvery, (_) => _follow());
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  @override
  void move(double speed) {
    _speed = speed;
    _movedAt = _clock.elapsed;
  }

  void _follow() {
    final handle = _playing;
    if (handle == null) return;
    final moving = _clock.elapsed - _movedAt < _stillAfter;
    final speed = moving ? _speed : 0.0;
    final wanted = ((speed - quietSpeed) / (fullSpeed - quietSpeed)).clamp(
      0.0,
      1.0,
    );
    // Quick to start, a little slower to fade, as a tip catches the paper
    // and lets go.
    _loudness += (wanted - _loudness) * (wanted > _loudness ? 0.6 : 0.35);
    try {
      _soloud
        ..fadeVolume(
          handle,
          _volume * math.pow(_loudness, 0.6),
          const Duration(milliseconds: 20),
        )
        ..setRelativePlaySpeed(handle, 0.8 + 0.4 * _loudness);
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  @override
  void stop() {
    _follower?.cancel();
    _follower = null;
    final handle = _playing;
    _playing = null;
    if (handle == null || !_soloud.isInitialized) return;
    try {
      // A short fade, so it doesn't click.
      _soloud.fadeVolume(
        handle,
        0,
        const Duration(milliseconds: 40),
        thenStop: true,
      );
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  @override
  Future<void> close() async {
    if (_users == 0 || --_users > 0) return;
    stop();
    final opening = _opening;
    _opening = null;
    if (opening == null) return;
    await opening;
    _sources.clear();
    try {
      // Also lets go of the sounds.
      if (_soloud.isInitialized) _soloud.deinit();
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  static void _report(Object error, StackTrace stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'writing sound',
      ),
    );
  }
}
