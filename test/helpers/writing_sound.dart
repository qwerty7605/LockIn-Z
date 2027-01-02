import 'package:lockin_z/data/services/writing_sound.dart';

/// A [WritingSound] that notes what it's told, as words in [events].
class FakeWritingSound implements WritingSound {
  final events = <String>[];

  /// The sounds got ready. Not in [events], as it's nothing anyone hears.
  final prepared = <WritingSoundKind>{};

  @override
  Future<void> open() async => events.add('open');

  @override
  Future<void> prepare(Iterable<WritingSoundKind> kinds) async =>
      prepared.addAll(kinds);

  @override
  void start(WritingSoundKind kind, {required double volume}) =>
      events.add('start ${kind.name} $volume');

  @override
  void move(double speed) => events.add('move ${speed.round()}');

  @override
  void stop() => events.add('stop');

  @override
  Future<void> preview(WritingSoundKind kind, {required double volume}) async =>
      events.add('preview ${kind.name} $volume');

  @override
  Future<void> close() async => events.add('close');
}
