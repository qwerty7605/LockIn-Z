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

/// [text] with one kind of line end, and without what can't be seen or
/// drawn: half an emoji, which stops text from being drawn at all, and
/// characters meant for machines. What joins emoji into one stays.
String _drawable(String text) => utf8
    .decode(utf8.encode(text))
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
  var end = math.min(space > max ~/ 2 ? space : max, max);
  // Not between the two halves of an emoji.
  if (text.codeUnitAt(end) & 0xFC00 == 0xDC00) end--;
  return (text: '${text.substring(0, end).trimRight()}…', cut: true);
}
