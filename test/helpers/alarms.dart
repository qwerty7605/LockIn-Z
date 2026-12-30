import 'package:lockin_z/data/services/alarms.dart';

/// Keeps alarms in memory instead of ringing.
class FakeAlarms implements Alarms {
  /// The alarms set last, soonest first.
  var ringing = <Alarm>[];

  /// What the phone lets alarms do.
  var phone = const AlarmState(sound: 'Default (Argon)');

  /// The sound the user picks next; null when they pick none.
  String? pick;

  /// Whether the app may not open [pick].
  bool isPickUnusable = false;
  int tests = 0;
  int askedForFullScreen = 0;
  int turnedUp = 0;

  @override
  bool areSupported = true;

  /// Whether the phone won't take the next ones.
  bool failsOnce = false;

  @override
  Future<void> set(List<Alarm> alarms) async {
    if (failsOnce) {
      failsOnce = false;
      throw StateError('Too many alarms');
    }
    ringing = [...alarms];
  }

  @override
  Future<AlarmState> state() async => phone;

  @override
  Future<void> test() async => tests++;

  @override
  Future<SoundPick> pickSound() async {
    final sound = pick;
    if (sound == null) return SoundPick.none;
    if (isPickUnusable) return SoundPick.unusable;
    phone = _with(sound: sound);
    return SoundPick.picked;
  }

  @override
  Future<void> askForFullScreen() async {
    askedForFullScreen++;
    phone = _with(fullScreen: true);
  }

  @override
  Future<void> turnUp() async {
    turnedUp++;
    phone = _with(volume: 0.75);
  }

  @override
  Future<void> forgetSilenced() async => phone = _with();

  /// [phone] with these changes, and nothing silenced.
  AlarmState _with({String? sound, bool? fullScreen, double? volume}) =>
      AlarmState(
        canRing: phone.canRing,
        onTime: phone.onTime,
        fullScreen: fullScreen ?? phone.fullScreen,
        volume: volume ?? phone.volume,
        sound: sound ?? phone.sound,
        maker: phone.maker,
      );
}
