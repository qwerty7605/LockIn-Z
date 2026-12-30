/// The language the user writes by hand in, by the tag ML Kit knows it by.
class HandwritingLanguage {
  const HandwritingLanguage(this.tag, this.name);

  final String tag;
  final String name;
}

/// The languages handwriting can be read in: the most used of the more than
/// 300 that ML Kit reads.
const handwritingLanguages = [
  HandwritingLanguage('en', 'English'),
  HandwritingLanguage('ar', 'Arabic'),
  HandwritingLanguage('bn', 'Bangla'),
  HandwritingLanguage('ceb-Latn', 'Cebuano'),
  HandwritingLanguage('zh-Hani-CN', 'Chinese (Simplified)'),
  HandwritingLanguage('zh-Hani-TW', 'Chinese (Traditional)'),
  HandwritingLanguage('cs', 'Czech'),
  HandwritingLanguage('da', 'Danish'),
  HandwritingLanguage('nl-NL', 'Dutch'),
  HandwritingLanguage('fil-Latn', 'Filipino'),
  HandwritingLanguage('fi', 'Finnish'),
  HandwritingLanguage('fr', 'French'),
  HandwritingLanguage('de', 'German'),
  HandwritingLanguage('el', 'Greek'),
  HandwritingLanguage('he', 'Hebrew'),
  HandwritingLanguage('hil-Latn-PH', 'Hiligaynon'),
  HandwritingLanguage('hi', 'Hindi'),
  HandwritingLanguage('hu', 'Hungarian'),
  HandwritingLanguage('ilo-Latn-PH', 'Ilocano'),
  HandwritingLanguage('id', 'Indonesian'),
  HandwritingLanguage('it', 'Italian'),
  HandwritingLanguage('ja', 'Japanese'),
  HandwritingLanguage('ko', 'Korean'),
  HandwritingLanguage('la', 'Latin'),
  HandwritingLanguage('ms', 'Malay'),
  HandwritingLanguage('no', 'Norwegian'),
  HandwritingLanguage('fa', 'Persian'),
  HandwritingLanguage('pl', 'Polish'),
  HandwritingLanguage('pt', 'Portuguese'),
  HandwritingLanguage('ro-RO', 'Romanian'),
  HandwritingLanguage('ru', 'Russian'),
  HandwritingLanguage('es', 'Spanish'),
  HandwritingLanguage('sw', 'Swahili'),
  HandwritingLanguage('sv-SE', 'Swedish'),
  HandwritingLanguage('ta', 'Tamil'),
  HandwritingLanguage('th', 'Thai'),
  HandwritingLanguage('tr-TR', 'Turkish'),
  HandwritingLanguage('uk', 'Ukrainian'),
  HandwritingLanguage('ur', 'Urdu'),
  HandwritingLanguage('vi', 'Vietnamese'),
];

/// The one of [handwritingLanguages] that fits a phone set to [language],
/// such as "de", in the [script] and [country] it has for it; null if there's
/// none.
String? handwritingLanguageFor(
  String language, {
  String? script,
  String? country,
}) => switch (language) {
  'zh' =>
    script == 'Hant' ||
            script == null && const {'TW', 'HK', 'MO'}.contains(country)
        ? 'zh-Hani-TW'
        : 'zh-Hani-CN',
  'nb' || 'nn' => 'no',
  'tl' => 'fil-Latn',
  _ =>
    handwritingLanguages
        .where((each) => each.tag.split('-').first == language)
        .firstOrNull
        ?.tag,
};

/// How handwriting turns into text: whether by itself, the language it's
/// read in, and the font new text gets.
class TextPreferences {
  const TextPreferences({
    this.language = 'en',
    this.font,
    this.auto = false,
    this.pause = defaultPause,
  });

  /// Reads preferences saved by [toJson], keeping what's usable of damaged
  /// ones.
  factory TextPreferences.fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const TextPreferences();
    final language = json['language'];
    return TextPreferences(
      language: handwritingLanguages.any((known) => known.tag == language)
          ? language! as String
          : 'en',
      font: switch (json['font']) {
        final String font => font,
        _ => null,
      },
      auto: json['auto'] == true,
      pause: switch (json['pause']) {
        final int ms => _clampPause(Duration(milliseconds: ms)),
        _ => defaultPause,
      },
    );
  }

  static const defaultPause = Duration(milliseconds: 1500);
  static const minPause = Duration(milliseconds: 500);
  static const maxPause = Duration(milliseconds: 4000);

  /// A [HandwritingLanguage]'s tag.
  final String language;

  /// A font's key, or null for the app's own.
  final String? font;

  /// Whether writing turns into text by itself, and after how long a pause.
  final bool auto;
  final Duration pause;

  static Duration _clampPause(Duration pause) => pause < minPause
      ? minPause
      : pause > maxPause
      ? maxPause
      : pause;

  Map<String, Object?> toJson() => {
    'language': language,
    'font': ?font,
    'auto': auto,
    'pause': pause.inMilliseconds,
  };

  TextPreferences withLanguage(String language) =>
      TextPreferences(language: language, font: font, auto: auto, pause: pause);

  TextPreferences withFont(String? font) =>
      TextPreferences(language: language, font: font, auto: auto, pause: pause);

  TextPreferences withAuto(bool auto) =>
      TextPreferences(language: language, font: font, auto: auto, pause: pause);

  TextPreferences withPause(Duration pause) => TextPreferences(
    language: language,
    font: font,
    auto: auto,
    pause: _clampPause(pause),
  );
}
