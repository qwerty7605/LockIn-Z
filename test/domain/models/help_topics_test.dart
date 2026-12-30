import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/help_topic.dart';
import 'package:lockin_z/domain/models/help_topics.dart';
import 'package:lockin_z/ui/editor/widgets/editor_menu.dart';
import 'package:lockin_z/ui/notebooks/practice_notebook.dart';

final _topics = [for (final group in helpGroups) ...group.topics];

/// Everything written in the app's code outside help, with the parts of
/// longer texts put together.
Set<String> _wordsInApp() {
  const one = r"""(?:'(?:[^'\\\n]|\\.)*'|"(?:[^"\\\n]|\\.)*")""";
  final texts = RegExp('$one(?:\\s+$one)*');
  final parts = RegExp(one);
  return {
    for (final file in Directory('lib').listSync(recursive: true))
      if (file is File &&
          file.path.endsWith('.dart') &&
          !file.path.endsWith('.g.dart') &&
          !file.path.contains('help'))
        for (final text in texts.allMatches(file.readAsStringSync()))
          [
            for (final part in parts.allMatches(text[0]!))
              part[0]!.substring(1, part[0]!.length - 1),
          ].join(),
  };
}

void main() {
  test('names only buttons and menus that are in the app', () {
    final inApp = _wordsInApp();
    // The check itself works.
    expect(inApp, containsAll(['Zoom box', 'Open another notebook']));
    expect(inApp, isNot(contains('Zoom boxes')));

    final missing = {
      for (final topic in _topics)
        for (final step in topic.steps)
          for (final (i, part) in step.split('*').indexed)
            if (i.isOdd && !inApp.contains(part)) part,
    };

    expect(missing, isEmpty);
  });

  test("says which of a notebook's menus something is in, and where", () {
    final parts = {
      for (final item in EditorMenuItem.values) item.label: item.part?.label,
    };
    final names = {
      for (final part in EditorMenuPart.values)
        if (part != EditorMenuPart.pages) part.label,
    };
    bool isThere(String? first, String? second) => names.contains(first)
        ? parts[second] == first
        // Other menus have a ⋮ too, without parts.
        : parts[first] == null && parts[second] == null;
    const ofPages = r'page number[^*]*\*([^*]+)\*';
    final wrong = [
      for (final topic in _topics)
        for (final step in topic.steps)
          for (final path in RegExp(
            r'⋮ → \*([^*]+)\*(?: → \*([^*]+)\*)?',
          ).allMatches(step))
            if (!isThere(path[1], path[2])) path[0],
      for (final topic in _topics)
        for (final step in topic.steps)
          for (final path in RegExp(ofPages).allMatches(step))
            if (parts[path[1]] != EditorMenuPart.pages.label) path[0],
    ];

    expect(wrong, isEmpty);
    // The checks themselves work.
    final all = _topics.expand((topic) => topic.steps).join('\n');
    expect(all, contains('⋮ → *Study tools* → *Study guide*'));
    expect(RegExp(ofPages).allMatches(all).length, greaterThan(4));
  });

  test('calls the parts it opens what the menu and Settings call them', () {
    final menu = [
      for (final path in [
        'lib/ui/notebooks/widgets/app_menu.dart',
        'lib/ui/settings/widgets/settings_screen.dart',
      ])
        File(path).readAsStringSync(),
    ].join();

    for (final place in HelpPlace.values) {
      if (place == HelpPlace.practice) {
        expect(place.label, PracticeNotebook.title);
      } else if (place == HelpPlace.guide) {
        expect(place.label, 'the guide');
      } else {
        expect(menu, contains("'${place.label}'"));
      }
      expect(
        _topics.where((topic) => topic.opens == place),
        isNotEmpty,
        reason: 'no topic opens ${place.label}',
      );
    }
  });

  test('is written with care', () {
    final titles = [for (final topic in _topics) topic.title];
    expect(titles.toSet(), hasLength(titles.length));
    for (final topic in _topics) {
      expect(topic.steps, isNotEmpty);
      for (final text in [topic.title, ...topic.steps]) {
        // Every star has its other one.
        expect('*'.allMatches(text).length.isEven, isTrue, reason: text);
        expect(text.replaceAll('{device}', ''), isNot(contains('{')));
        expect(text, isNot(contains('  ')));
        expect(text.trim(), text);
      }
      expect(topic.title, isNot(contains('*')));
      expect(topic.steps.every((step) => step.endsWith('.')), isTrue);
    }
  });

  group('finds', () {
    /// The titles found for [query], the best one first.
    List<String> found(String query) => [
      for (final topic in findHelp(helpGroups, query)) topic.title,
    ];

    for (final (query, title) in const [
      // As people ask, in their own words.
      ('How do I delete a page?', 'Add, move or delete pages'),
      ('restore deleted notebook', 'Bring back a deleted notebook'),
      ('bin', 'Bring back a deleted notebook'),
      ('dark mode', 'Change how the app looks'),
      ('write smaller', 'Write small on a phone'),
      ('zoom box', 'Write small on a phone'),
      ('split screen', 'Open two notebooks at once'),
      (
        'my alarm did not ring',
        'An alarm or reminder came late, or not at all',
      ),
      (
        "can't draw with my finger",
        'My finger only scrolls, and no longer writes',
      ),
      ('new phone', 'Move to a new phone or tablet'),
      ('backup', 'Where your notes are kept'),
      ('no sound in my recording', 'A recording has no sound'),
      ('record lecture', 'Record a class'),
      ('typhoon', 'Mark a day without classes'),
      ('study load', 'Put your class schedule in the app'),
      ('scan handouts', 'Turn paper into pages'),
      ('reviewer', 'Get a summary, flashcards or a quiz from your notes'),
      ('ai error', "A study guide can't be made"),
      ('messenger pdf', 'Write on a PDF'),
      ('powerpoint', 'Write on a PDF'),
      ('stickers', 'Make and use stickers'),
      ('password', 'Lock the app'),
      ('crash', 'The app is slow, or closed by itself'),
      ('eraser', 'Erase'),
      ('pens', "Change a pen's color, size or kind"),
    ]) {
      test('"$query"', () => expect(found(query).take(3), contains(title)));
    }

    test('the topics with all the words, if there are any', () {
      expect(found('holidays'), isNotEmpty);
      expect(
        found('philippine holidays').length,
        lessThanOrEqualTo(found('holidays').length),
      );
      // One word that's nowhere doesn't hide what the others find.
      expect(found('qwxz holidays'), found('holidays'));
    });

    test('nothing for what it has no word about', () {
      expect(found('qwxz'), isEmpty);
      expect(found(''), isEmpty);
      expect(found('  '), isEmpty);
      // Words that are in every question.
      expect(found('how do I'), isEmpty);
      expect(helpWords("How don't I do it?"), isEmpty);
    });

    test('words however they are written', () {
      expect(found('ALARM'), found('alarm'));
      expect(found('alarms'), found('alarm'));
      expect(found('  alarm?! '), found('alarm'));
      // Nothing in it hangs or fails.
      expect(found('*' * 5000), isEmpty);
      expect(found('a\u0000\uD800[(+'), isEmpty);
      findHelp(helpGroups, 'pen ' * 5000);
    });
  });
}
