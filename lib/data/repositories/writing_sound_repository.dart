import '../services/writing_sound.dart';

export '../services/writing_sound.dart' show WritingSoundKind;

/// The sound of writing on paper, for the editor: see [WritingSound].
class WritingSoundRepository {
  WritingSoundRepository([WritingSound? sound])
    : _sound = sound ?? SoloudWritingSound();

  final WritingSound _sound;

  /// Gets the sounds ready, so the first line sounds at once.
  Future<void> open() => _sound.open();

  /// A line of [kind] starts, at [volume] from 0 to 1.
  void start(WritingSoundKind kind, {required double volume}) =>
      _sound.start(kind, volume: volume);

  /// The pen moves at [speed], in logical pixels a second.
  void move(double speed) => _sound.move(speed);

  /// The line ends.
  void stop() => _sound.stop();

  /// Lets go of the phone's sound, until [open] is called again. Each
  /// [open] needs a [close].
  Future<void> close() => _sound.close();
}
