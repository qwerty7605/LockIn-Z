import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// One time the phone rings: [at], for what [title] says, which [starts]
/// then. What lasts [allDay] starts with the day.
@immutable
class Alarm {
  const Alarm({
    required this.at,
    required this.title,
    required this.starts,
    this.allDay = false,
  });

  final DateTime at;
  final String title;
  final DateTime starts;
  final bool allDay;

  @override
  bool operator ==(Object other) =>
      other is Alarm &&
      other.at == at &&
      other.title == title &&
      other.starts == starts &&
      other.allDay == allDay;

  @override
  int get hashCode => Object.hash(at, title, starts, allDay);

  @override
  String toString() => 'Alarm($at, $title, $starts)';
}

/// What the user did in the phone's list of sounds: pick one, pick none, or
/// pick one the app may not open, as it's a file they added themselves.
enum SoundPick { picked, none, unusable }

/// How alarms sound, and what the phone lets them do.
@immutable
class AlarmState {
  const AlarmState({
    this.canRing = true,
    this.onTime = true,
    this.fullScreen = true,
    this.volume = 1,
    this.sound = '',
    this.maker = '',
    this.silenced,
  });

  /// Whether they ring at all: the notification to stop one by has to show.
  final bool canRing;

  /// Whether they ring on the minute, not some minutes late.
  final bool onTime;

  /// Whether one fills the screen when the phone is locked.
  final bool fullScreen;

  /// How loud the phone's alarms are, from 0 to 1. The buttons on its side
  /// often don't change this.
  final double volume;

  /// Whether that's too soft to hear in another room.
  bool get isSoft => volume < 0.3;

  /// What the phone calls their sound.
  final String sound;

  /// Who made the phone, in small letters.
  final String maker;

  /// The last alarm the phone kept from ringing while it was on, until
  /// [Alarms.forgetSilenced].
  final ({String title, DateTime at})? silenced;

  /// Whether it's one of Xiaomi's phones, which stop apps that are closed
  /// unless they're allowed not to be.
  bool get isXiaomi => const {'xiaomi', 'redmi', 'poco'}.contains(maker);

  @override
  bool operator ==(Object other) =>
      other is AlarmState &&
      other.canRing == canRing &&
      other.onTime == onTime &&
      other.fullScreen == fullScreen &&
      other.volume == volume &&
      other.sound == sound &&
      other.maker == maker &&
      other.silenced == silenced;

  @override
  int get hashCode =>
      Object.hash(canRing, onTime, fullScreen, volume, sound, maker, silenced);
}

/// Alarms that ring on the phone until they're stopped, with the app closed
/// too. Tests use a fake.
abstract interface class Alarms {
  factory Alarms() = _PhoneAlarms;

  /// Whether the app can ring on this device: on Android only, for now.
  bool get areSupported;

  /// Rings for each of [alarms] from now on, and for none set before.
  Future<void> set(List<Alarm> alarms);

  Future<AlarmState> state();

  /// Rings once, [testDelay] from now.
  Future<void> test();

  static const testDelay = Duration(seconds: 10);

  /// Has the user pick a sound from the phone's own.
  Future<SoundPick> pickSound();

  /// Opens the phone's setting that lets an alarm fill the screen of a
  /// locked phone.
  Future<void> askForFullScreen();

  /// Makes the phone's alarms easy to hear, and shows how loud they are.
  Future<void> turnUp();

  /// Forgets [AlarmState.silenced], once the user has seen it.
  Future<void> forgetSilenced();
}

/// Set and rung by the Android app itself; see Alarms.kt.
class _PhoneAlarms implements Alarms {
  static const _channel = MethodChannel('lockin_z/alarms');

  @override
  bool get areSupported => Platform.isAndroid;

  @override
  Future<void> set(List<Alarm> alarms) => _channel.invokeMethod<void>('set', [
    for (final alarm in alarms)
      {
        'at': alarm.at.millisecondsSinceEpoch,
        'title': alarm.title,
        'starts': alarm.starts.millisecondsSinceEpoch,
        'allDay': alarm.allDay,
      },
  ]);

  @override
  Future<AlarmState> state() async {
    final state = await _channel.invokeMapMethod<String, Object?>('state');
    return AlarmState(
      canRing: state?['canRing'] != false,
      onTime: state?['onTime'] != false,
      fullScreen: state?['fullScreen'] != false,
      volume: (state?['volume'] as num?)?.toDouble() ?? 1,
      sound: state?['sound'] as String? ?? '',
      maker: (state?['maker'] as String? ?? '').toLowerCase(),
      silenced: switch (state) {
        {'silencedTitle': final String title, 'silencedAt': final int at} => (
          title: title,
          at: DateTime.fromMillisecondsSinceEpoch(at, isUtc: true),
        ),
        _ => null,
      },
    );
  }

  @override
  Future<void> test() =>
      _channel.invokeMethod<void>('test', Alarms.testDelay.inMilliseconds);

  @override
  Future<SoundPick> pickSound() async =>
      SoundPick.values.asNameMap()[await _channel.invokeMethod<String>(
        'pickSound',
      )] ??
      SoundPick.none;

  @override
  Future<void> askForFullScreen() =>
      _channel.invokeMethod<void>('askForFullScreen');

  @override
  Future<void> turnUp() => _channel.invokeMethod<void>('turnUp');

  @override
  Future<void> forgetSilenced() =>
      _channel.invokeMethod<void>('forgetSilenced');
}
