import 'outside_text.dart';

/// Something that went wrong in the app: what kind of error it was, and
/// where in the app's code. Never what the error says, which may have words
/// of the user's notes in it, or the name of a file.
class NotedError {
  const NotedError({
    required this.kind,
    required this.at,
    this.code,
    this.part,
    this.places = const [],
    this.times = 1,
  });

  /// The name of its class in the code, such as `FileSystemException`.
  final String kind;

  /// The number or name the phone gave it, such as `28` for a full phone.
  final String? code;

  /// The part of the app it happened in, such as `editor`.
  final String? part;

  /// Where in the code it happened, the last place first.
  final List<String> places;

  /// When it happened last, and how often it did.
  final DateTime at;
  final int times;

  /// The most places kept of one, and the longest.
  static const mostPlaces = 6;
  static const _longest = 200;

  bool isLike(NotedError other) =>
      kind == other.kind &&
      code == other.code &&
      part == other.part &&
      places.length == other.places.length &&
      places.indexed.every((each) => each.$2 == other.places[each.$1]);

  /// This one and [other], the same error again, as one.
  NotedError plus(NotedError other) => NotedError(
    kind: kind,
    code: code,
    part: part,
    places: places,
    at: at.isAfter(other.at) ? at : other.at,
    times: times + other.times,
  );

  Map<String, Object?> toJson() => {
    'kind': kind,
    'code': ?code,
    'part': ?part,
    'places': places,
    'at': at.millisecondsSinceEpoch,
    'times': times,
  };

  /// The error [json] tells of; null if it tells of none.
  static NotedError? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final kind = codeName(json['kind']);
    final at = json['at'];
    if (kind == null || at is! int || at < 0 || at > _lastTime) return null;
    final times = json['times'];
    return NotedError(
      kind: kind,
      code: codeName(json['code']),
      part: codeName(json['part']),
      places: [
        if (json['places'] case final List<Object?> places)
          for (final place in places.take(mostPlaces)) ?codeName(place),
      ],
      at: DateTime.fromMillisecondsSinceEpoch(at),
      times: times is int && times > 0 ? times : 1,
    );
  }

  /// 2200, in milliseconds since 1970.
  static const _lastTime = 7258118400000;

  /// [text] if it can be a name in the code, at most so long; null if it
  /// can't, as when it's empty.
  static String? codeName(Object? text) {
    if (text is! String) return null;
    final name = firstPart(
      wellFormed(text).replaceAll(hiddenCharacters, ' ').trim(),
      _longest,
    );
    return name.isEmpty ? null : name;
  }
}

/// The places in the app's code that [stack] went through, the last one
/// first: at most [NotedError.mostPlaces]. The first is kept wherever it is,
/// as in a package.
List<String> placesIn(StackTrace? stack) {
  final places = <String>[];
  for (final line in '${stack ?? ''}'.split('\n')) {
    final [name, file, ...] =
        _place.firstMatch(line)?.groups([1, 2]) ?? const [null, null];
    if (name == null || file == null) continue;
    final isOurs = file.startsWith(_ours);
    if (places.isNotEmpty && !isOurs) continue;
    places.add('$name (${isOurs ? file.substring(_ours.length) : file})');
    if (places.length == NotedError.mostPlaces) break;
  }
  return places;
}

const _ours = 'package:lockin_z/';

/// A line of a stack trace, such as
/// `#1      Editor.save (package:lockin_z/ui/editor.dart:120:5)`. Lines about
/// files on the computer the app was built on don't count.
final _place = RegExp(
  r'^#\d+ +(\S.*?) \(((?:package|dart):[\w\-./]+(?::\d+)?)(?::\d+)?\)$',
);
