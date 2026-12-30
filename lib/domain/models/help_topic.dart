import 'dart:math' as math;

/// The parts of the app that help can open.
enum HelpPlace {
  planner('Calendar'),
  schedule('Class schedule'),
  flashcards('Flashcards'),
  studyTime('Time studied'),
  friends('Study with friends'),
  recentlyDeleted('Recently deleted'),
  look('Colors and words'),
  backup('Backup'),
  storage('Storage'),

  /// The notebook to try things in.
  practice('Getting started'),

  /// The guide that new people see.
  guide('the guide');

  const HelpPlace(this.label);

  /// Its name in the app's menu, or what it is.
  final String label;
}

/// Something people want to do or know, and how, in the words that are on
/// the screen.
class HelpTopic {
  const HelpTopic(this.title, this.steps, {this.opens, this.also = ''});

  final String title;

  /// What to do, a paragraph each. The names of buttons and menus stand
  /// between stars, such as `*Zoom box*`, and `{device}` stands for what
  /// it's read on, a phone or a tablet.
  final List<String> steps;

  /// The part of the app this is about, if the menu opens it.
  final HelpPlace? opens;

  /// More words people may look for it with.
  final String also;
}

/// Topics that belong together.
class HelpGroup {
  const HelpGroup(this.kind, this.title, this.about, this.topics);

  final HelpKind kind;
  final String title;

  /// What's in it, in a few words.
  final String about;
  final List<HelpTopic> topics;
}

enum HelpKind {
  notebooks,
  writing,
  pages,
  studying,
  planning,
  keeping,
  trouble,
}

/// The words of [query] that tell topics apart, in small letters.
List<String> helpWords(String query) => [
  for (final word in _wordsOf(query))
    if (!_filler.contains(word)) word,
];

/// The topics in [groups] with the most of the words in [query], those that
/// have them in their titles first. None if no topic has any.
List<HelpTopic> findHelp(List<HelpGroup> groups, String query) {
  final words = helpWords(query);
  if (words.isEmpty) return const [];
  final found = <({HelpTopic topic, int words, int score, int place})>[];
  var most = 1;
  for (final group in groups) {
    for (final topic in group.topics) {
      final title = _wordsOf(topic.title);
      final also = _wordsOf(topic.also);
      final steps = _wordsOf(topic.steps.join(' '));
      var matched = 0;
      var score = 0;
      for (final word in words) {
        final points = _has(title, word)
            ? 4
            : _has(also, word)
            ? 3
            : _has(steps, word)
            ? 1
            : 0;
        if (points > 0) matched++;
        score += points;
      }
      if (matched == 0) continue;
      most = math.max(most, matched);
      found.add((
        topic: topic,
        words: matched,
        score: score,
        place: found.length,
      ));
    }
  }
  found
    ..removeWhere((each) => each.words < most)
    ..sort(
      (a, b) => a.score != b.score ? b.score - a.score : a.place - b.place,
    );
  return [for (final each in found) each.topic];
}

/// Whether one of [words] is [word], or a longer one it may become while the
/// user types, or the same but for its ending, as "recording" and "records".
bool _has(List<String> words, String word) {
  final stem = _stemOf(word);
  return words.any((each) => each.startsWith(word) || _stemOf(each) == stem);
}

String _stemOf(String word) {
  if (word.endsWith('ss')) return word;
  for (final ending in _endings) {
    if (word.endsWith(ending) && word.length - ending.length >= 3) {
      return word.substring(0, word.length - ending.length);
    }
  }
  return word;
}

/// The longer ones first.
const _endings = ['ings', 'ing', 'ers', 'er', 'ed', 'es', 's', 'e'];

List<String> _wordsOf(String text) => [
  for (final word
      in text
          .toLowerCase()
          .replaceAll(RegExp("['\u2019]"), '')
          .split(RegExp('[^a-z0-9]+')))
    if (word.isNotEmpty) word,
];

/// Words of a question that don't say what it's about.
const _filler = {
  'a', 'about', 'am', 'an', 'and', 'any', 'are', 'at', 'be', 'by', 'can', //
  'cannot', 'cant', 'could', 'did', 'do', 'does', 'doesnt', 'doing', 'dont',
  'for', 'from', 'get', 'has', 'have', 'help', 'how', 'i', 'if', 'im', 'in',
  'into', 'is', 'isnt', 'it', 'its', 'lockin', 'me', 'my', 'no', 'not', 'of',
  'on', 'or', 'please', 'should', 'so', 'some', 'something', 'that', 'the',
  'then', 'there', 'this', 'to', 'use', 'want', 'was', 'way', 'what', 'when',
  'where', 'which', 'why', 'will', 'with', 'wont', 'work', 'working', 'works',
  'you', 'your', 'z',
};
