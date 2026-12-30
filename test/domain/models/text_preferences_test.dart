import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/text_preferences.dart';

void main() {
  test("handwriting is first read in the phone's language", () {
    for (final (language, script, country, tag) in const [
      ('en', null, 'PH', 'en'),
      ('de', null, 'AT', 'de'),
      ('fil', null, 'PH', 'fil-Latn'),
      ('tl', null, null, 'fil-Latn'),
      ('pt', null, 'BR', 'pt'),
      ('sv', null, 'SE', 'sv-SE'),
      ('nb', null, 'NO', 'no'),
      ('zh', null, 'CN', 'zh-Hani-CN'),
      ('zh', null, 'TW', 'zh-Hani-TW'),
      ('zh', 'Hant', 'HK', 'zh-Hani-TW'),
      ('zh', 'Hans', 'HK', 'zh-Hani-CN'),
      // Not one it knows.
      ('eo', null, null, null),
      ('', null, null, null),
    ]) {
      expect(
        handwritingLanguageFor(language, script: script, country: country),
        tag,
        reason: '$language $script $country',
      );
    }
    // It's one of those to pick from, whichever it is.
    for (final each in handwritingLanguages) {
      final language = each.tag.split('-').first;
      expect(
        handwritingLanguages.map((each) => each.tag),
        contains(handwritingLanguageFor(language)),
      );
    }
  });
}
