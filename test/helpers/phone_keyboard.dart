import 'package:lockin_z/data/services/phone_keyboard.dart';

/// Stands in for the phone's keyboard.
class FakePhoneKeyboard implements PhoneKeyboard {
  FakePhoneKeyboard({this.hasPen = false});

  /// Whether the phone comes with a pen to write with.
  final bool hasPen;

  /// How often it started over.
  int timesStarted = 0;

  @override
  Future<bool> takesPens() async => hasPen;

  @override
  Future<void> startOver() async => timesStarted++;
}
