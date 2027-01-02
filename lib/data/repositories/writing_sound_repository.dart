import '../services/writing_sound.dart';

export '../services/writing_sound.dart' show WritingSoundKind;

/// The sound of writing on paper, for the editor: see [WritingSound].
class WritingSoundRepository {
  WritingSoundRepository([WritingSound? sound])
    : _sound = sound ?? SoloudWritingSound();

  final WritingSound _sound;

  /// Takes the phone's sound.
  Future<void> open() => _sound.open();

  /// Gets [kinds] ready, so the first line of each sounds at once.
  Future<void> prepare(Iterable<WritingSoundKind> kinds) =>
      _sound.prepare(kinds);

  /// A line of [kind] starts, at [volume] from 0 to 1.
  void start(WritingSoundKind kind, {required double volume}) =>
      _sound.start(kind, volume: volume);

  /// The pen moves at [speed], in logical pixels a second.
  void move(double speed) => _sound.move(speed);

  /// The line ends.
  void stop() => _sound.stop();

  /// Plays [kind] as if someone wrote a short word with it, at [volume]
  /// from 0 to 1. Ends when [start] or [stop] is called.
  Future<void> preview(WritingSoundKind kind, {required double volume}) =>
      _sound.preview(kind, volume: volume);

  /// Lets go of the phone's sound, until [open] is called again. Each
  /// [open] needs a [close].
  Future<void> close() => _sound.close();
}
