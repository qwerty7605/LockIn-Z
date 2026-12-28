import 'text_look.dart';

/// Puts [to] in place of [find] everywhere in [content], keeping how its
/// letters and lines look. Capitals only matter if [matchCase], and
/// [wholeWords] leaves "cat" in "category" alone. Also returns how often it
/// was there.
({String content, TextLook? look, int count}) replaceWords(
  String content,
  TextLook? look, {
  required String find,
  required String to,
  bool matchCase = false,
  bool wholeWords = false,
}) {
  if (find.trim().isEmpty) return (content: content, look: look, count: 0);
  final said = RegExp.escape(find);
  final places = RegExp(
    wholeWords ? '(?<![\\p{L}\\p{N}_])$said(?![\\p{L}\\p{N}_])' : said,
    caseSensitive: matchCase,
    unicode: true,
  ).allMatches(content).toList();
  var after = content;
  var looks = look;
  // From the last on, so those before stay where they are.
  for (final place in places.reversed) {
    looks = looks?.afterReplacing(after, place.start, place.end, to);
    after = after.replaceRange(place.start, place.end, to);
  }
  return (content: after, look: looks, count: places.length);
}
