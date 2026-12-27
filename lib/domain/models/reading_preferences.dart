import 'outside_text.dart';

/// How the phone reads aloud, as the user set it.
class ReadingPreferences {
  const ReadingPreferences({
    this.speed = 1,
    this.language,
    this.readsCards = false,
  });

  /// Reads saved preferences. Anything missing or unknown falls back to the
  /// default.
  factory ReadingPreferences.fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const ReadingPreferences();
    final speed = json['speed'];
    final language = json['language'];
    return ReadingPreferences(
      speed: speeds.contains(speed) ? (speed! as num).toDouble() : 1,
      language: language is String && _tag.hasMatch(language) ? language : null,
      readsCards: json['readsCards'] == true,
    );
  }

  /// The speeds there are to pick from, 1 being the usual one.
  static const speeds = [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0];

  /// A language as phones write it, such as "en-US" or "fil-PH".
  static final _tag = RegExp(r'^[A-Za-z]{2,3}(-[A-Za-z0-9]{2,8}){0,4}$');

  final double speed;

  /// The language of the voice, as a tag such as "en-US"; null for the
  /// phone's own.
  final String? language;

  /// Whether flashcards are read as they show.
  final bool readsCards;

  ReadingPreferences withSpeed(double speed) => ReadingPreferences(
    speed: speed,
    language: language,
    readsCards: readsCards,
  );

  ReadingPreferences withLanguage(String? language) => ReadingPreferences(
    speed: speed,
    language: language,
    readsCards: readsCards,
  );

  ReadingPreferences withReadsCards(bool readsCards) => ReadingPreferences(
    speed: speed,
    language: language,
    readsCards: readsCards,
  );

  Map<String, Object?> toJson() => {
    'speed': speed,
    'language': ?language,
    'readsCards': readsCards,
  };
}

/// The longest piece read at once. Phones take about 4,000 characters, but
/// Pause and the arrows go by these.
const _longestSentence = 300;

/// Lines this long are part of a paragraph that goes on in the next one, as
/// in PDFs. Shorter ones, as in lists, end where they end.
const _fullLine = 45;

final _bullet = RegExp(r'^\s*([•●○▪■◦‣\-–—*]|\d{1,3}[.)])\s+');
final _sentenceEnd = RegExp(r'''(?<=[.!?…]["'”’)\]]{0,2})\s+(?=[^\sa-z])''');

/// [text] as a voice reads it: a sentence at a time, with lines that were
/// only broken to fit a page put together again.
List<String> sentencesIn(String text) {
  final paragraphs = <String>[];
  var goesOn = false;
  for (final raw in text.split('\n')) {
    final line = raw.trim();
    if (line.isEmpty) {
      goesOn = false;
      continue;
    }
    if (goesOn && !_bullet.hasMatch(line)) {
      final before = paragraphs.last;
      final isCut =
          before.endsWith('-') &&
          before.length > 1 &&
          line[0] != line[0].toUpperCase();
      paragraphs.last = isCut
          ? '${before.substring(0, before.length - 1)}$line'
          : '$before $line';
    } else {
      paragraphs.add(line.replaceFirst(_bullet, ''));
    }
    goesOn = line.length >= _fullLine && !line.endsWith(':');
  }
  return [
    for (final paragraph in paragraphs)
      for (final sentence in paragraph.split(_sentenceEnd))
        ..._cut(sentence.trim()),
  ];
}

/// [sentence] in pieces that aren't too long, cut between words. Nothing if
/// there's nothing in it to say.
Iterable<String> _cut(String sentence) sync* {
  var rest = sentence;
  while (rest.length > _longestSentence) {
    final space = rest.lastIndexOf(RegExp(r'\s'), _longestSentence);
    final piece = space > 0
        ? rest.substring(0, space)
        : firstPart(rest, _longestSentence);
    yield piece;
    rest = rest.substring(piece.length).trimLeft();
  }
  if (RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(rest)) yield rest;
}
