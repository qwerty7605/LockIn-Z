import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../data/repositories/settings_repository.dart';
import '../../../data/services/phone_voice.dart';
import '../../../domain/models/reading_preferences.dart';

/// What's to be read: parts, such as the points of a summary or the pages of
/// a notebook, whose words are asked for as reading gets to them.
abstract interface class ReadingSource {
  int get length;

  /// The words of the part at [index]; empty if it has none.
  Future<String> textOf(int index);
}

/// Texts that are there already.
class ReadyTexts implements ReadingSource {
  const ReadyTexts(this.texts);

  final List<String> texts;

  @override
  int get length => texts.length;

  @override
  Future<String> textOf(int index) async => texts[index];
}

/// Why reading ended by itself.
enum ReadingEnd { finished, nothingToRead, noVoice, failed }

/// Reads something aloud, a sentence at a time, and pauses, goes back and on.
class ReadingViewModel extends ChangeNotifier {
  ReadingViewModel({
    required this._voice,
    required this._settings,
    required this._source,
    int from = 0,
    this.onPart,
    required this.onEnd,
    this._now = DateTime.now,
  }) : _part = from {
    _voice.take(_onEvent);
    unawaited(_start());
  }

  final PhoneVoice _voice;
  final SettingsRepository _settings;
  final ReadingSource _source;

  /// Called as reading gets to the part at an index.
  final void Function(int index)? onPart;

  /// Called once when it ends by itself or by the notification's Stop, null.
  final void Function(ReadingEnd? why) onEnd;
  final DateTime Function() _now;

  /// How long the sleep timer can be set to.
  static const sleepTimes = [
    Duration(minutes: 5),
    Duration(minutes: 15),
    Duration(minutes: 30),
    Duration(minutes: 45),
    Duration(minutes: 60),
  ];

  Duration? _sleepsAfter;
  DateTime? _sleepsAt;

  ReadingPreferences _preferences = const ReadingPreferences();
  int _part;
  List<String> _sentences = const [];
  int _sentence = 0;
  bool _isPlaying = true;
  bool _isLoading = true;
  bool _hasRead = false;
  bool _isOver = false;
  bool _isDisposed = false;

  /// Goes up with each thing asked for, so what was asked for before it and
  /// comes late is left.
  int _asked = 0;

  /// When the phone was last asked to go on with the screen off.
  final _kept = Stopwatch();

  /// How long that holds for less than; see ReadingService.kt.
  static const _keepAgain = Duration(minutes: 3);

  bool get isPlaying => _isPlaying;

  /// Whether the words of a part are being read off its page.
  bool get isLoading => _isLoading;

  /// What the sleep timer was set to; null while it's off.
  Duration? get sleepsAfter => _sleepsAfter;

  /// How many minutes are left until it pauses, the last one counted whole;
  /// null while it's off.
  int? get sleepsIn => switch (_sleepsAt) {
    final at? => math.max(1, (at.difference(_now()).inSeconds / 60).ceil()),
    null => null,
  };

  /// Pauses once [after] is over and the sentence being read then ends.
  /// Null turns that off.
  void setSleep(Duration? after) {
    _sleepsAfter = after;
    _sleepsAt = after == null ? null : _now().add(after);
    _notify();
  }

  bool get _isBedtime => switch (_sleepsAt) {
    final at? => !_now().isBefore(at),
    null => false,
  };

  double get speed => _preferences.speed;
  String? get language => _preferences.language;

  /// The part being read.
  int get part => _part;

  /// The sentence being read; empty while there's none yet.
  String get sentence =>
      _sentence < _sentences.length ? _sentences[_sentence] : '';

  Future<List<String>> languages() => _voice.languages();

  Future<void> _start() async {
    _preferences = await _settings.readingPreferences();
    if (_isDisposed) return;
    await _open(_part, forward: true);
  }

  /// Goes to the first part with words from [part] on, or back from it, at
  /// its first sentence or its last.
  Future<void> _open(int part, {required bool forward}) async {
    final asked = ++_asked;
    _isLoading = true;
    _notify();
    for (var i = part; i >= 0 && i < _source.length; i += forward ? 1 : -1) {
      final List<String> sentences;
      try {
        sentences = sentencesIn(await _source.textOf(i));
      } on Exception {
        if (asked == _asked) _end(ReadingEnd.failed);
        return;
      }
      if (asked != _asked || _isDisposed) return;
      if (sentences.isEmpty) continue;
      _part = i;
      _sentences = sentences;
      _sentence = forward ? 0 : sentences.length - 1;
      _isLoading = false;
      onPart?.call(i);
      return _say();
    }
    if (forward) {
      return _end(_hasRead ? ReadingEnd.finished : ReadingEnd.nothingToRead);
    }
    // Nothing before it: from its start again.
    _isLoading = false;
    _sentence = 0;
    return _say();
  }

  Future<void> _say() async {
    final asked = ++_asked;
    _notify();
    if (!_isPlaying) return;
    if (!_kept.isRunning || _kept.elapsed > _keepAgain) {
      _kept
        ..reset()
        ..start();
      await _voice.keepOn(isReading: true);
      if (asked != _asked || _isDisposed) return;
    }
    final heard = await _voice.speak(
      sentence,
      speed: speed,
      language: language,
    );
    if (asked != _asked || _isDisposed) return;
    if (!heard) return _end(ReadingEnd.noVoice);
    _hasRead = true;
  }

  void _onEvent(VoiceEvent event) {
    if (_isDisposed || _isOver) return;
    switch (event) {
      case VoiceEvent.done:
        if (!_isPlaying) return;
        if (_isBedtime) toggle();
        // Paused, that's the sentence to go on from.
        unawaited(next());
      case VoiceEvent.failed:
        _end(ReadingEnd.failed);
      case VoiceEvent.pause:
        if (_isPlaying) toggle();
      case VoiceEvent.toggle:
        toggle();
      case VoiceEvent.stop || VoiceEvent.taken:
        _end(null);
    }
  }

  /// Pauses, or goes on from the start of the sentence.
  void toggle() {
    // Its time came, or ran out while paused: going on isn't cut short.
    if (_isBedtime) _sleepsAfter = _sleepsAt = null;
    _isPlaying = !_isPlaying;
    if (_isPlaying) {
      _kept.stop();
      if (!_isLoading) unawaited(_say());
    } else {
      _kept.stop();
      // What's being read off a page still is, to go on from.
      if (!_isLoading) _asked++;
      unawaited(_voice.stop());
      unawaited(_voice.keepOn(isReading: false));
    }
    _notify();
  }

  Future<void> next() {
    if (_isLoading) return Future.value();
    if (_sentence + 1 >= _sentences.length) {
      return _open(_part + 1, forward: true);
    }
    _sentence++;
    return _say();
  }

  Future<void> previous() {
    if (_isLoading) return Future.value();
    if (_sentence == 0) return _open(_part - 1, forward: false);
    _sentence--;
    return _say();
  }

  Future<void> setSpeed(double speed) => _set(_preferences.withSpeed(speed));

  Future<void> setLanguage(String? language) =>
      _set(_preferences.withLanguage(language));

  /// The sentence starts again with it, so it's heard at once.
  Future<void> _set(ReadingPreferences preferences) async {
    _preferences = preferences;
    await _settings.setReadingPreferences(preferences);
    if (!_isDisposed && !_isLoading) await _say();
  }

  void _end(ReadingEnd? why) {
    if (_isOver || _isDisposed) return;
    _isOver = true;
    onEnd(why);
  }

  void _notify() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    unawaited(_voice.release(_onEvent));
    super.dispose();
  }
}
