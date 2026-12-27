import 'package:lockin_z/data/services/phone_voice.dart';

/// A voice that keeps what it's given to read, and says when it's done only
/// when told to.
class FakeVoice implements PhoneVoice {
  final said = <({String text, double speed, String? language})>[];

  /// What it was told about going on with the screen off: whether it reads,
  /// or null for letting go.
  final kept = <bool?>[];
  int stops = 0;

  /// Whether the phone has a voice.
  bool hasVoice = true;

  @override
  bool isAvailable = true;

  void Function(VoiceEvent event)? _listener;
  bool get isTaken => _listener != null;

  void tell(VoiceEvent event) => _listener?.call(event);

  @override
  void take(void Function(VoiceEvent event) listener) {
    if (_listener == listener) return;
    final before = _listener;
    _listener = listener;
    before?.call(VoiceEvent.taken);
  }

  @override
  Future<List<String>> languages() async => ['fil-PH', 'en-US', 'en-GB'];

  @override
  Future<bool> speak(
    String text, {
    required double speed,
    String? language,
  }) async {
    if (hasVoice) said.add((text: text, speed: speed, language: language));
    return hasVoice;
  }

  @override
  Future<void> stop() async => stops++;

  @override
  Future<void> keepOn({required bool isReading}) async => kept.add(isReading);

  @override
  Future<void> release(void Function(VoiceEvent event) listener) async {
    if (_listener != listener) return;
    _listener = null;
    kept.add(null);
  }
}
