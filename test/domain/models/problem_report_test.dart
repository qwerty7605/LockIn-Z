import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/noted_error.dart';
import 'package:lockin_z/domain/models/problem_report.dart';

void main() {
  const screen = (width: 411.4, height: 914.3, wordSize: 1.0, isDark: false);

  group('a report', () {
    test('has what the user wrote, then the facts', () {
      final facts = ReportFacts(
        device: DeviceFacts(
          system: 'Android 16',
          model: 'Xiaomi 2412DPC0AG',
          appVersion: '1.0.0 (2001)',
          updatedAt: DateTime(2026, 12, 7, 9, 5),
          memory: 7930000000,
          freeRoom: 23460000000,
          closings: [
            (at: DateTime(2026, 12, 27, 8, 5), reason: ClosingReason.crash),
            (at: DateTime(2026, 12, 26, 20), reason: ClosingReason.stuck),
          ],
          crashes: [
            NotedError(
              kind: 'java.lang.OutOfMemoryError',
              part: 'Android',
              places: const ['io.x.FileCopies.copy:40'],
              at: DateTime(2026, 12, 27, 8, 5),
            ),
          ],
        ),
        screen: screen,
        notebooks: 12,
        pages: 1,
        errors: [
          NotedError(
            kind: 'FileSystemException',
            code: '28',
            part: 'editor',
            places: const ['EditorViewModel.save (ui/editor.dart:12)'],
            at: DateTime(2026, 12, 27, 14, 30),
            times: 3,
          ),
          NotedError(kind: 'StateError', at: DateTime(2026, 12, 1)),
        ],
      );

      expect(reportText('  The page went white.\nTwice. ', facts), '''
LockIn Z: a problem

The page went white.
Twice.

---
App: 1.0.0 (2001), here since 2026-12-07
Device: Xiaomi 2412DPC0AG, Android 16
Memory: 7.9 GB, free space: 23.5 GB
Screen: 411 x 914, light, words at 100%
In the app: 12 notebooks, 1 page

Closed by itself:
2026-12-27 08:05: It crashed
2026-12-26 20:00: It didn't answer any more

Errors:
2026-12-27 14:30: FileSystemException 28 in editor, 3 times
  EditorViewModel.save (ui/editor.dart:12)
2026-12-27 08:05: java.lang.OutOfMemoryError in Android
  io.x.FileCopies.copy:40
2026-12-01 00:00: StateError''');
    });

    test('says only what is known', () {
      expect(
        '${const ReportFacts(
          device: DeviceFacts(system: 'ios 26'),
          screen: (width: 390, height: 844, wordSize: 1.3, isDark: true),
        )}',
        'Device: ios 26\nScreen: 390 x 844, dark, words at 130%',
      );
    });

    test('is only what the user wrote if they leave the facts out', () {
      expect(reportText('More pens', null), 'LockIn Z: a problem\n\nMore pens');
      expect(reportText('  ', null), 'LockIn Z: a problem');
    });
  });

  group('where an error happened', () {
    test('is read from stack traces, also those of the finished app', () {
      expect(
        placesIn(
          StackTrace.fromString('''
#0      List.[] (dart:core-patch/growable_array.dart:264:36)
#1      StatefulElement.build (package:flutter/src/widgets/framework.dart:5871:27)
#2      EditorViewModel._save.<anonymous closure> (package:lockin_z/ui/editor/view_models/editor_view_model.dart:120:7)
<asynchronous suspension>
#3      new PageInk (package:lockin_z/ui/editor/page_ink.dart:12)
'''),
        ),
        [
          'List.[] (dart:core-patch/growable_array.dart:264)',
          'EditorViewModel._save.<anonymous closure> '
              '(ui/editor/view_models/editor_view_model.dart:120)',
          'new PageInk (ui/editor/page_ink.dart:12)',
        ],
      );
    });

    test('has at most a few places', () {
      final places = placesIn(
        StackTrace.fromString(
          [
            for (var i = 0; i < 5000; i++)
              '#$i      over (package:lockin_z/over.dart:$i:1)',
          ].join('\n'),
        ),
      );
      expect(places, hasLength(NotedError.mostPlaces));
      expect(places.first, 'over (over.dart:0)');
    });

    test('leaves out files of the computer the app was built on', () {
      expect(
        placesIn(
          StackTrace.fromString(
            '#0      main (file:///builds/app/main.dart:12:3)\n'
            '#1      _run (package:lockin_z/main.dart:3)',
          ),
        ),
        ['_run (main.dart:3)'],
      );
    });

    test('is nowhere without a stack trace, or with an odd one', () {
      expect(placesIn(null), isEmpty);
      expect(placesIn(StackTrace.empty), isEmpty);
      expect(placesIn(StackTrace.fromString('not (a stack:1:2)')), isEmpty);
    });
  });

  group('a noted error', () {
    final error = NotedError(
      kind: 'StateError',
      code: 'busy',
      part: 'editor',
      places: const ['a (b.dart:1)', 'c (d.dart:2)'],
      at: DateTime(2026, 12, 27, 14, 30),
      times: 4,
    );

    test('comes back from its file as it was', () {
      final back = NotedError.fromJson(jsonDecode(jsonEncode(error)))!;
      expect(back.isLike(error), isTrue);
      expect(back.at, error.at);
      expect(back.times, 4);
      expect(back.toJson(), error.toJson());
    });

    test('is like another only if all but the time is the same', () {
      NotedError other({
        String kind = 'StateError',
        String? code = 'busy',
        String? part = 'editor',
        List<String> places = const ['a (b.dart:1)', 'c (d.dart:2)'],
      }) => NotedError(
        kind: kind,
        code: code,
        part: part,
        places: places,
        at: DateTime(2020),
      );

      expect(error.isLike(other()), isTrue);
      expect(error.isLike(other(kind: 'RangeError')), isFalse);
      expect(error.isLike(other(code: null)), isFalse);
      expect(error.isLike(other(part: 'planner')), isFalse);
      expect(error.isLike(other(places: const ['a (b.dart:1)'])), isFalse);
      expect(
        error.isLike(other(places: const ['a (b.dart:1)', 'c (d.dart:3)'])),
        isFalse,
      );
      expect(error.plus(other()).times, 5);
      expect(error.plus(other()).at, error.at);
      expect(other().plus(error).at, error.at);
    });

    test('is none if its file has something else', () {
      for (final json in [
        null,
        'text',
        const <Object?>[],
        const <String, Object?>{},
        {...error.toJson(), 'kind': ''},
        {...error.toJson(), 'kind': 5},
        {...error.toJson(), 'at': 'today'},
        {...error.toJson(), 'at': -1},
        {...error.toJson(), 'at': 1 << 62},
      ]) {
        expect(NotedError.fromJson(json), isNull, reason: '$json');
      }
      final odd = NotedError.fromJson({
        ...error.toJson(),
        'kind': 'x' * 100000,
        'places': ['a\nb', 5, for (var i = 0; i < 99; i++) 'place $i'],
        'times': -5,
      })!;
      expect(odd.kind.length, lessThan(1000));
      expect(odd.places.length, lessThanOrEqualTo(NotedError.mostPlaces));
      expect(odd.places.first, 'a b');
      expect(odd.times, 1);
    });
  });
}
