import 'dart:convert';
import 'dart:math' as math;

/// The most text taken from elsewhere at once, such as from a web page or
/// another app, in characters: some thirty pages of it.
const maxOutsideText = 50000;

/// [text] from a web page, tidied for a note: its lines as they were, without
/// runs of blank lines or spaces, or spaces at their ends.
String tidyText(String text) =>
    _drawable(text)
        .replaceAll(RegExp('[\t\u00A0\u2007\u202F]'), ' ')
        .split('\n')
        .map((line) => line.replaceAll(RegExp(' {2,}'), ' ').trim())
        .join('\n')
        .replaceAll(RegExp('\n{3,}'), '\n\n')
        .trim();

/// [text] copied in another app, for a note: laid out as it was there, with
/// its blank lines and the spaces its lines start with.
String copiedText(String text) {
  final said = _drawable(text)
      .replaceAll('\t', '    ')
      .split('\n')
      .map((line) => line.trimRight())
      .join('\n')
      .replaceFirst(RegExp(r'^\n+'), '')
      .trimRight();
  // A single line has nothing to line up with.
  return said.contains('\n') ? said : said.trim();
}

/// [text] with a mark in place of each half of an emoji that lost its other
/// half. Trying to draw one stops the whole screen from being drawn.
String wellFormed(String text) {
  // A pattern would take many times as long, on every text of a backup.
  for (var i = 0; i < text.length; i++) {
    if (text.codeUnitAt(i) & 0xF800 == 0xD800) {
      // Whole emoji are two halves too, and come out as they were.
      return utf8.decode(utf8.encode(text));
    }
  }
  return text;
}

/// What can't be seen in a text, or turns the letters after it around, so
/// that one name looks like another: `photo\u202Egnp.exe` shows as
/// `photoexe.png`.
final hiddenCharacters = RegExp(
  '[\u0000-\u001F\u007F-\u009F\u00AD\u061C\u180E\u200B-\u200F'
  '\u2028-\u202E\u2060-\u206F\uFEFF]',
);

/// At most the first [max] characters of [text], with no emoji cut in two.
String firstPart(String text, int max) => text.length <= max
    ? text
    : text.substring(0, _isInsideEmoji(text, max) ? max - 1 : max);

/// Whether [at] is between the two halves of an emoji in [text].
bool _isInsideEmoji(String text, int at) =>
    at > 0 &&
    at < text.length &&
    text.codeUnitAt(at - 1) & 0xFC00 == 0xD800 &&
    text.codeUnitAt(at) & 0xFC00 == 0xDC00;

/// The longest word laid out in one go, in characters. The time it takes
/// grows with the square of the length: seconds for one of 200,000.
const _longestWord = 5000;

final _endlessWord = RegExp('\\S{$_longestWord}', unicode: true);

/// [text], with places where a line may end, which can't be seen, in words
/// far longer than any there are.
String breakable(String text) => text.length <= _longestWord
    ? text
    : text.replaceAllMapped(_endlessWord, (word) => '${word[0]}\u200B');

/// [text] with one kind of line end, and without what can't be seen or
/// drawn: half an emoji, and characters meant for machines. What joins
/// emoji into one stays.
String _drawable(String text) => wellFormed(text)
    .replaceAll('\r\n', '\n')
    .replaceAll(RegExp('[\r\u000B\u000C\u0085\u2028\u2029]'), '\n')
    .replaceAll(
      RegExp('[\u0000-\u0008\u000E-\u001F\u007F-\u009F\u200B\u2060\uFEFF]'),
      '',
    );

/// [text], cut at the last space before [max] characters with … after it
/// if it's longer, and whether it was cut.
({String text, bool cut}) shortened(String text, int max) {
  if (text.length <= max) return (text: text, cut: false);
  final space = text.lastIndexOf(RegExp(r'\s'), max);
  final end = math.min(space > max ~/ 2 ? space : max, max);
  return (text: '${firstPart(text, end).trimRight()}…', cut: true);
}
