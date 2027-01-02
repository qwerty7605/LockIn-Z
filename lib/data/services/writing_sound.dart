import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_soloud/flutter_soloud.dart';

import '../../domain/models/writing_sound_kind.dart';
import 'pen_pace.dart';
import 'sound_engine.dart';

export '../../domain/models/writing_sound_kind.dart' show WritingSoundKind;

/// Plays the sound of writing on paper while a line is drawn: louder the
/// faster the pen moves, quiet when it rests.
abstract interface class WritingSound {
  /// Takes the phone's sound.
  Future<void> open();

  /// Gets [kinds] ready, so the first line of each sounds at once.
  Future<void> prepare(Iterable<WritingSoundKind> kinds);

  /// A line of [kind] starts, at [volume] from 0 to 1.
  void start(WritingSoundKind kind, {required double volume});

  /// The pen moves at [speed], in logical pixels a second.
  void move(double speed);

  /// The line ends.
  void stop();

  /// Plays [kind] as if someone wrote a short word with it, at [volume]
  /// from 0 to 1. Ends when [start] or [stop] is called.
  Future<void> preview(WritingSoundKind kind, {required double volume});

  /// Lets go of the phone's sound, until [open] is called again. Each
  /// [open] needs a [close].
  Future<void> close();
}

/// [WritingSound] with SoLoud, a sound engine for games, which starts and
/// changes sounds within a few milliseconds.
class SoloudWritingSound implements WritingSound {
  SoloudWritingSound({SoundEngine? engine, AssetBundle? assets})
    : _engine = engine ?? SoundEngine.shared,
      _assets = assets ?? rootBundle;

  final SoundEngine _engine;
  final AssetBundle _assets;

  /// Not touched until the sound opens.
  SoLoud get _soloud => _engine.soloud;

  /// How many editors have it open: it closes when the last one does.
  int _users = 0;
  Future<void>? _opening;
  var _loads = <WritingSoundKind, _Load>{};

  /// What's heard now.
  SoundHandle? _playing;
  double _volume = 1;

  /// How fast each is used: an eraser goes faster than a pen.
  final _paces = <WritingSoundKind, PenPace>{};
  PenPace? _pace;

  /// Goes up with everything that plays or stops, so a preview that took
  /// its time to load can tell it isn't wanted any more.
  int _turn = 0;
  Timer? _stillness;
  Timer? _sampleHand;
  final _clock = Stopwatch()..start();
  final _random = math.Random();
  Duration _movedAt = Duration.zero;

  /// Each recording is a loop of 4 seconds. Before it there's a bit of its
  /// own end and after it a bit of its start, as the very edges of an MP3
  /// aren't exact: those are never played.
  static const _rate = 44100;
  static const _loopStart = _rate ~/ 10;
  static const _loopLength = 4 * _rate;

  /// How often it's checked whether the pen still moves, and how long after
  /// its last move it has stopped.
  static const _checkEvery = Duration(milliseconds: 16);
  static const _stillAfter = Duration(milliseconds: 60);

  @override
  Future<void> open() {
    _users++;
    return _opening ??= _open();
  }

  Future<void> _open() async {
    try {
      await _engine.open();
    } catch (error, stackTrace) {
      // Writing works the same without its sound.
      _report(error, stackTrace);
    }
  }

  @override
  Future<void> prepare(Iterable<WritingSoundKind> kinds) async {
    if (_opening == null) return;
    final loads = _loads;
    await Future.wait([
      for (final kind in kinds)
        (loads[kind] ??= _Load(_read(kind, after: _opening!))).done,
    ]);
  }

  Future<AudioSource?> _read(
    WritingSoundKind kind, {
    required Future<void> after,
  }) async {
    try {
      await after;
      if (!_soloud.isInitialized) return null;
      final file = await _assets.load(kind.asset);
      return await _soloud.loadMem(
        'writing-${kind.name}.mp3',
        file.buffer.asUint8List(file.offsetInBytes, file.lengthInBytes),
      );
    } catch (error, stackTrace) {
      _report(error, stackTrace);
      return null;
    }
  }

  @override
  void start(WritingSoundKind kind, {required double volume}) {
    stop();
    _pace = _paces.putIfAbsent(kind, PenPace.new);
    _play(kind, volume);
  }

  void _play(WritingSoundKind kind, double volume) {
    final source = _loads[kind]?.source;
    if (source == null || !_soloud.isInitialized) {
      // This line goes without, but the next one won't.
      unawaited(prepare([kind]));
      return;
    }
    _volume = volume.clamp(0.0, 1.0);
    _movedAt = _clock.elapsed;
    try {
      final handle = _soloud.play(
        source,
        volume: 0,
        paused: true,
        looping: true,
        loopingStartOffsetAt: _loopStart,
        loopingEndOffsetAt: _loopStart + _loopLength,
      );
      // Each line starts somewhere else in the sound, so they don't all
      // begin alike.
      final from = _loopStart + _random.nextInt(_loopLength);
      unawaited(
        _soloud.seek(handle, Duration(microseconds: from * 1000000 ~/ _rate)),
      );
      _soloud.setPause(handle, false);
      _playing = handle;
      _stillness = Timer.periodic(_checkEvery, (_) {
        if (_clock.elapsed - _movedAt >= _stillAfter) _setLoudness(0);
      });
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  @override
  void move(double speed) {
    _movedAt = _clock.elapsed;
    _setLoudness(_pace?.loudnessAt(speed) ?? 0);
  }

  /// The engine goes there smoothly over the next bit it plays, about a
  /// hundredth of a second, so it follows the pen closely without a click.
  void _setLoudness(double loudness) {
    final handle = _playing;
    if (handle == null || !_soloud.isInitialized) return;
    try {
      _soloud.setVolume(handle, _volume * loudness);
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  @override
  void stop() {
    _turn++;
    _pace?.endLine();
    _pace = null;
    _sampleHand?.cancel();
    _sampleHand = null;
    _lift();
  }

  /// The pen leaves the paper.
  void _lift() {
    _stillness?.cancel();
    _stillness = null;
    final handle = _playing;
    _playing = null;
    if (handle == null || !_soloud.isInitialized) return;
    try {
      // A short fade, so it doesn't click.
      _soloud.fadeVolume(
        handle,
        0,
        const Duration(milliseconds: 30),
        thenStop: true,
      );
    } catch (error, stackTrace) {
      _report(error, stackTrace);
    }
  }

  @override
  Future<void> preview(WritingSoundKind kind, {required double volume}) async {
    stop();
    final turn = _turn;
    await prepare([kind]);
    // Another was picked meanwhile, or the user writes.
    if (turn != _turn || _loads[kind]?.source == null) return;
    final from = _clock.elapsed;
    _sampleHand = Timer.periodic(const Duration(milliseconds: 8), (_) {
      final since = _clock.elapsed - from;
      if (since >= SampleWord.length) return stop();
      final speed = SampleWord.speedAt(since);
      if (speed == null) return _lift();
      if (_playing == null) _play(kind, volume);
      _movedAt = _clock.elapsed;
      _setLoudness(math.pow(speed, 1.5).toDouble());
    });
  }

  @override
  Future<void> close() async {
    if (_users == 0 || --_users > 0) return;
    stop();
    final opening = _opening;
    final loads = _loads;
    _opening = null;
    _loads = {};
    if (opening == null) return;
    await opening;
    for (final load in loads.values) {
      await load.done;
      final source = load.source;
      if (source == null || !_soloud.isInitialized) continue;
      try {
        await _soloud.disposeSource(source);
      } catch (error, stackTrace) {
        _report(error, stackTrace);
      }
    }
    await _engine.close();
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

/// A recording being read, and what came of it.
class _Load {
  _Load(Future<AudioSource?> reading) {
    done = reading.then((source) => this.source = source);
  }

  late final Future<void> done;

  /// Null until it's read, and if it can't be.
  AudioSource? source;
}
