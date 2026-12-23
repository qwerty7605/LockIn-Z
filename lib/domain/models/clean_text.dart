import 'package:flutter/widgets.dart' show StringCharacters;

import 'outside_text.dart';

/// The longest a character is as it's kept: some emoji of families are 11,
/// and flags 14. A letter can have countless accents, which take seconds to
/// draw.
const _longestCharacter = 16;

/// [value] as one line of text, trimmed and at most [max] characters.
String cleanText(Object? value, int max) {
  if (value is! String) return '';
  final line = value.replaceAll(RegExp(r'\s+'), ' ').trim();
  final clean = firstPart(line, max * _longestCharacter);
  final characters = clean.characters;
  return characters.length <= max
      ? clean
      : characters.take(max).toString().trimRight();
}
