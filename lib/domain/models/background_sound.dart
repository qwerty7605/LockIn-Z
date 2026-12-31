import 'clean_text.dart';
import 'outside_text.dart';
import 'outside_values.dart';

/// What plays while focus runs: a calm sound the app makes itself, or a sound
/// file the user added.
sealed class BackgroundSound {
  /// The one kept as [json] by [toJson]; none if it's damaged or unknown.
  factory BackgroundSound.fromJson(Object? json) =>
      OwnSound.fromJson(json) ??
      CalmSound.values.asNameMap()[json] ??
      CalmSound.none;

  /// What it's called.
  String get label;

  Object toJson();
}

/// The calm sounds the app makes itself.
enum CalmSound implements BackgroundSound {
  none('None'),
  rain('Rain'),
  waves('Waves'),
  fire('Fireplace'),
  fan('Fan'),
  hum('Soft hum');

  const CalmSound(this.label);

  @override
  final String label;

  @override
  Object toJson() => name;
}

/// The kinds of sound files the app takes. The names of kept copies end in
/// these, as iPhones go by that.
enum SoundKind { mp3, m4a, aac, wav, ogg, flac, amr, webm }

/// A sound file the user added, of which the app keeps a copy.
class OwnSound implements BackgroundSound {
  const OwnSound({required this.id, required this.label, required this.kind});

  /// The one kept as [json] by [toJson]; null if it's damaged, or not one.
  static OwnSound? fromJson(Object? json) {
    if (json
        case {
          'id': final String id,
          'name': final String name,
          'kind': final String kind,
        }
        when isId(id)) {
      final known = SoundKind.values.asNameMap()[kind];
      if (known != null) {
        return OwnSound(id: id, label: _fitToShow(name), kind: known);
      }
    }
    return null;
  }

  final String id;

  @override
  final String label;

  final SoundKind kind;

  /// What the file called [fileName] is called in the app: the same, without
  /// its ending.
  static String labelOf(String fileName) {
    final dot = fileName.lastIndexOf('.');
    return _fitToShow(dot > 0 ? fileName.substring(0, dot) : fileName);
  }

  /// [name], which can be anything, as files from elsewhere are named by
  /// others.
  static String _fitToShow(String name) {
    final shown = cleanText(
      wellFormed(name).replaceAll(hiddenCharacters, ''),
      60,
    );
    return shown.isEmpty ? 'My sound' : shown;
  }

  @override
  Object toJson() => {'id': id, 'name': label, 'kind': kind.name};

  @override
  bool operator ==(Object other) => other is OwnSound && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
