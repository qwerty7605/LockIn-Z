import 'dart:convert';
import 'dart:typed_data';

import 'package:lockin_z/data/database/stroke_points_converter.dart';
import 'package:lockin_z/domain/models/stroke.dart';

/// Values that most places in a file shouldn't have, by what they are.
final hostileValues = <String, Object?>{
  'nothing': null,
  'a switch': true,
  'an empty text': '',
  'half an emoji': 'a\ud83d b',
  'text that turns around': '\u202Egnp.exe',
  'a character that ends texts': 'a\u0000b',
  'an endless word': 'x' * 100000,
  'endless words': 'word ' * 20000,
  'endless lines': '\n' * 50000,
  'minus five': -5,
  'zero': 0,
  'next to nothing': 1e-300,
  'too much for any size': 1e300,
  'a billion': 1000000000,
  'the biggest number': 9223372036854775807,
  'an empty list': <Object?>[],
  'lists in lists': [
    [
      [1],
    ],
  ],
  'an empty map': <String, Object?>{},
  'the year 1': '0001-01-01T00:00:00Z',
  'the last year there is': '+275760-09-12T00:00:00Z',
  'the first year there is': '-271821-04-20T00:00:00Z',
};

/// Names and notes no one writes, by what they are.
final hostileTexts = <String, String>{
  'half an emoji': 'a\ud83d b',
  'an endless word': 'x' * 20000,
  'endless words': 'word ' * 20000,
  'endless lines': 'a\n' * 3000,
  'letters under countless marks': 'a${'\u0301\u0302\u0303' * 3000}b',
  'text that turns around': '\u202E\u2066gnp.exe\u0000\u0007',
  'countless emoji': '👩\u200D👩\u200D👧' * 3000,
};

/// IDs as the app makes them: UUIDs.
String hostileId(int n) => '01936f1e-0000-7000-8000-${'$n'.padLeft(12, '0')}';

const _time = '2026-12-20T08:00:00.000Z';

/// [points] as notebook files hold them.
String pointsOf(List<StrokePoint> points) =>
    base64Encode(const StrokePointsConverter().toSql(points));

/// Notebook 1 as a notebook file holds it, with one of everything on it,
/// for tests to spoil. A new one each time.
Map<String, Object?> goodNotebook() =>
    // Read back, so any value can go anywhere in it.
    jsonDecode(jsonEncode(_goodNotebook)) as Map<String, Object?>;

final _goodNotebook = {
  'id': hostileId(1),
  'title': 'Biology',
  'createdAt': _time,
  'updatedAt': _time,
  'pdfFiles': [
    {
      'id': hostileId(2),
      'name': 'Lecture.pdf',
      'pageCount': 2,
      'createdAt': _time,
      'updatedAt': _time,
    },
  ],
  'imageFiles': [
    {
      'id': hostileId(3),
      'name': 'Cell.png',
      'format': 'png',
      'createdAt': _time,
      'updatedAt': _time,
    },
  ],
  'recordings': [
    {
      'id': hostileId(4),
      'startedAt': _time,
      'durationMs': 90000,
      'createdAt': _time,
      'updatedAt': _time,
    },
  ],
  'summary': {
    'sections': [
      {
        'heading': 'Cells',
        'points': ['They divide.'],
      },
    ],
    'createdAt': _time,
  },
  'flashcards': [
    {
      'id': hostileId(5),
      'front': 'What divides?',
      'back': 'A cell',
      'due': _time,
      'schedule': null,
      'createdAt': _time,
      'updatedAt': _time,
    },
  ],
  'quiz': {
    'questions': [
      {
        'question': 'What divides?',
        'choices': ['A cell', 'A rock'],
        'answer': 0,
        'explanation': 'Mitosis.',
      },
    ],
    'lastScore': 1,
    'createdAt': _time,
  },
  'pages': [
    {
      'id': hostileId(6),
      'position': 0,
      'paper': 'dotted',
      'paperSpacing': 5,
      'paperColor': 0xFFFFFFFF,
      'paperLineColor': 0xFF888888,
      'bookmark': 'Start',
      'width': 595.0,
      'height': 842.0,
      'pdfFileId': null,
      'pdfPageIndex': null,
      'createdAt': _time,
      'updatedAt': _time,
      'strokes': [
        {
          'id': hostileId(7),
          'tool': 'pen',
          'color': 0xFF000000,
          'width': 2.0,
          'points': pointsOf(const [
            StrokePoint(x: 10, y: 20, pressure: 0.5),
            StrokePoint(x: 60, y: 90, pressure: 0.6, time: 16),
          ]),
          'pattern': 'stripes',
          'roundEnds': 0.5,
          'startedAt': _time,
          'createdAt': _time,
          'updatedAt': _time,
        },
      ],
      'images': [
        {
          'id': hostileId(8),
          'imageFileId': hostileId(3),
          'x': 100.0,
          'y': 100.0,
          'width': 200.0,
          'height': 150.0,
          'crop': [0.1, 0.1, 0.9, 0.9],
          'rotation': 0.5,
          'addedAt': _time,
          'createdAt': _time,
          'updatedAt': _time,
        },
      ],
      'texts': [
        {
          'id': hostileId(9),
          'link': '${hostileId(1)}/${hostileId(10)}',
          'table': '{"columns":[1e308,-5,0,1e308],"rowHeight":1e308}',
          'look':
              '{"runs":[[5,2,99999,-1,1e99],[0,2000000000,63,"red",9]],'
              '"lines":[[99,-7,3,1e9],7,null],"side":-4,"spacing":1e308,'
              '"fill":1e40,"border":-9}',
          'content': 'Mitosis has four phases',
          'font': 'google:Caveat',
          'fontSize': 18.0,
          'color': 0xFF1565C0,
          'x': 50.0,
          'y': 300.0,
          'width': 220.0,
          'height': 48.0,
          'rotation': 0.2,
          'addedAt': _time,
          'createdAt': _time,
          'updatedAt': _time,
        },
      ],
    },
    {
      'id': hostileId(10),
      'position': 1,
      'paper': 'blank',
      'width': 612.0,
      'height': 792.0,
      'pdfFileId': hostileId(2),
      'pdfPageIndex': 0,
      'createdAt': _time,
      'updatedAt': _time,
      'strokes': <Object?>[],
      'images': <Object?>[],
      'texts': <Object?>[],
    },
  ],
};

/// Where each value in [json] is, as the keys and list places that lead to
/// it.
Iterable<List<Object>> placesIn(
  Object? json, [
  List<Object> at = const [],
]) sync* {
  if (at.isNotEmpty) yield at;
  switch (json) {
    case final Map<String, Object?> map:
      for (final MapEntry(:key, :value) in map.entries) {
        yield* placesIn(value, [...at, key]);
      }
    case final List<Object?> list:
      for (final (index, value) in list.indexed) {
        yield* placesIn(value, [...at, index]);
      }
  }
}

/// [placesIn], without the lists and maps that hold others.
Iterable<List<Object>> leavesIn(Object? json) => placesIn(json).where((place) {
  final value = valueAt(json, place);
  return value is! Map && value is! List;
});

/// What's at [place] in [json]; null if there's no such place.
Object? valueAt(Object? json, List<Object> place) {
  for (final step in place) {
    json = switch ((json, step)) {
      (final Map<Object?, Object?> map, _) => map[step],
      (final List<Object?> list, final int index) when index < list.length =>
        list[index],
      _ => null,
    };
  }
  return json;
}

/// Puts [value] at [place] in [json].
void spoil(Map<String, Object?> json, List<Object> place, Object? value) {
  Object? inside = json;
  for (final step in place.take(place.length - 1)) {
    inside = switch (step) {
      final int index => (inside! as List)[index],
      _ => (inside! as Map)[step],
    };
  }
  if (inside is List) {
    inside[place.last as int] = value;
  } else {
    (inside! as Map)[place.last] = value;
  }
}

/// [json] as a notebook file holds it.
Uint8List jsonBytes(Object? json) => utf8.encode(jsonEncode(json));
