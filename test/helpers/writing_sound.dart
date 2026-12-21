import 'package:lockin_z/data/services/writing_sound.dart';

/// A [WritingSound] that notes what it's told, as words in [events].
class FakeWritingSound implements WritingSound {
  final events = <String>[];

  @override
  Future<void> open() async => events.add('open');

  @override
  void start(WritingSoundKind kind, {required double volume}) =>
      events.add('start ${kind.name} $volume');

  @override
  void move(double speed) => events.add('move ${speed.round()}');

  @override
  void stop() => events.add('stop');

  @override
  Future<void> close() async => events.add('close');
}
