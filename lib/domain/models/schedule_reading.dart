/// Reading classes from a study load (an enrolment form or class
/// schedule), as text read from a photo or pasted: rules that know how
/// schools write days, times and rooms, worked out on the device.
library;

import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'class_schedule.dart';
import 'placed_words.dart';

/// A line of text read from a picture: its middle, its size along and
/// across the line, and how many degrees it's turned, in the picture's
/// pixels.
class ScannedLine {
  const ScannedLine(
    this.text, {
    required this.x,
    required this.y,
    required this.width,
    required this.height,
    this.angle = 0,
    this.wordBoxes = const [],
  });

  /// A level line in the box from [left], [top] to [right], [bottom].
  ScannedLine.box(
    String text,
    double left,
    double top,
    double right,
    double bottom,
  ) : this(
        text,
        x: (left + right) / 2,
        y: (top + bottom) / 2,
        width: right - left,
        height: bottom - top,
      );

  final String text;
  final double x;
  final double y;
  final double width;
  final double height;
  final double angle;

  /// The box around each of its words, in the picture's pixels, as far as
  /// the reader tells.
  final List<Rect> wordBoxes;

  /// Its words, and where each of them is.
  PlacedWords get placed {
    final words = PlacedWords(text, wordBoxes);
    if (words.isPlaced) return words;
    final turn = angle * math.pi / 180;
    final (cos, sin) = (math.cos(turn).abs(), math.sin(turn).abs());
    return PlacedWords.across(
      text,
      Rect.fromCenter(
        center: Offset(x, y),
        width: width * cos + height * sin,
        height: width * sin + height * cos,
      ),
    );
  }
}

/// A cell of a row, with where it is across, if known.
class ScheduleCell {
  const ScheduleCell(this.text, [this.left, this.right]);

  final String text;
  final double? left;
  final double? right;

  double? get middle => switch ((left, right)) {
    (final left?, final right?) => (left + right) / 2,
    _ => null,
  };

  @override
  String toString() => text;
}

typedef ScheduleRow = List<ScheduleCell>;

/// The classes in [lines] read from a picture of a study load.
List<ScheduleClass> readScannedClasses(List<ScannedLine> lines) =>
    readScheduleRows(rowsOfLines(lines));

/// The classes in [text], such as copied from a school's website: a row
/// a line, its cells split by tabs, "|" or wide spaces.
List<ScheduleClass> readScheduleText(String text) => readScheduleRows([
  for (final line in text.split(RegExp(r'\r?\n')))
    if (line.trim().isNotEmpty)
      [
        for (final cell in line.trim().split(RegExp(r'\t|\s*\|\s*|\s{3,}')))
          ScheduleCell(cell.trim()),
      ],
]);

/// [lines] put together in rows, top to bottom, each one's cells left to
/// right. Lines are first turned back by their usual slant, so a photo
/// taken a little crooked still reads across.
List<ScheduleRow> rowsOfLines(List<ScannedLine> lines) {
  final kept = [
    for (final line in lines)
      if (line.text.trim().isNotEmpty && line.height > 0) line,
  ];
  if (kept.isEmpty) return const [];
  final angles = [
    for (final line in kept)
      if (line.width > 2 * line.height) line.angle,
  ]..sort();
  final slant = angles.isEmpty ? 0.0 : angles[angles.length ~/ 2];
  final turn = -slant * math.pi / 180;
  final cos = math.cos(turn);
  final sin = math.sin(turn);
  final boxes = [
    for (final line in kept)
      _Box(
        line.text.trim(),
        line.x * cos - line.y * sin,
        line.x * sin + line.y * cos,
        line.width,
        line.height,
      ),
  ]..sort((a, b) => a.y.compareTo(b.y));

  final rows = <List<_Box>>[];
  for (final box in boxes) {
    List<_Box>? best;
    var bestOverlap = 0.0;
    // Only the last few rows can still be beside it.
    for (final row in rows.reversed.take(6)) {
      final first = row.first;
      final overlap =
          math.min(first.bottom, box.bottom) - math.max(first.top, box.top);
      final share = overlap / math.min(first.height, box.height);
      if (share > bestOverlap) {
        best = row;
        bestOverlap = share;
      }
    }
    if (best != null && bestOverlap >= 0.4) {
      best.add(box);
    } else {
      rows.add([box]);
    }
  }
  return [
    for (final row in rows)
      [
        for (final box in row..sort((a, b) => a.left.compareTo(b.left)))
          ScheduleCell(box.text, box.left, box.right),
      ],
  ];
}

class _Box {
  _Box(this.text, this.x, this.y, this.width, this.height);

  final String text;
  final double x;
  final double y;
  final double width;
  final double height;

  double get left => x - width / 2;
  double get right => x + width / 2;
  double get top => y - height / 2;
  double get bottom => y + height / 2;
}

/// The classes in [rows]: a study load's table, a class a row, or a week's
/// timetable with a column for each day.
List<ScheduleClass> readScheduleRows(List<ScheduleRow> rows) {
  final cleaned = [
    for (final row in rows)
      [
        for (final cell in row)
          ScheduleCell(_fixMisreads(cell.text).trim(), cell.left, cell.right),
      ],
  ];
  return _readTimetable(cleaned) ?? _readTable(_numbersApart(cleaned));
}

// Times -----------------------------------------------------------------

const _clock = r'(\d{1,2})(?:[:.;](\d{2}))?';
const _period =
    r'(?:\s*(?:([ap])(?:\.?\s?m\.?)?(?![a-z])|(nn|noon)(?![a-z])))?';
final _timeRange = RegExp(
  '(?<![\\d:./-])$_clock$_period\\s*(?:-|–|—|~|\\bto\\b|\\buntil\\b)\\s*'
  '$_clock$_period(?![\\d:/-])',
  caseSensitive: false,
);
// 24-hour times without a colon, such as 0930-1100 or 1830-1920.
final _compactRange = RegExp(
  r'(?<![\d:./-])(\d{3,4})\s*-\s*(\d{3,4})(?![\d:/-])',
);
final _oneTime = RegExp('^$_clock$_period\$', caseSensitive: false);

/// The class times in [text], such as "7:30-9 am" or "TTh 8:30-10AM", as
/// minutes after midnight.
List<(int, int)> timeRangesIn(String text) => [
  for (final time in _timesIn(_fixMisreads(text))) (time.start, time.end),
];

/// A class's time found in a row: where it is in the row's text, and its
/// start and end in minutes after midnight.
/// [bare] if it has no minutes and no AM or PM, as in 2-3, which counts
/// only beside days.
typedef _Found = ({int from, int to, int start, int end, bool bare});

List<_Found> _timesIn(String text) {
  final found = <_Found>[];
  for (final match in _timeRange.allMatches(text)) {
    final times = _resolve(
      _Time.of(match[1], match[2], match[3], match[4]),
      _Time.of(match[5], match[6], match[7], match[8]),
    );
    if (times case (final start, final end)) {
      found.add((
        from: match.start,
        to: match.end,
        start: start,
        end: end,
        bare: [2, 3, 4, 6, 7, 8].every((group) => match[group] == null),
      ));
    }
  }
  for (final match in _compactRange.allMatches(text)) {
    if (found.any((each) => each.from < match.end && match.start < each.to)) {
      continue;
    }
    final times = _resolve(_Time.compact(match[1]!), _Time.compact(match[2]!));
    if (times case (final start, final end)) {
      found.add((
        from: match.start,
        to: match.end,
        start: start,
        end: end,
        bare: false,
      ));
    }
  }
  return found..sort((a, b) => a.from.compareTo(b.from));
}

/// A time as written: its hour and minute, whether it said AM or PM, and
/// whether it's surely on a 24-hour clock.
class _Time {
  const _Time(this.hour, this.minute, {this.pm, this.twentyFour = false});

  static _Time? of(String? hour, String? minute, String? ap, String? noon) {
    final h = int.tryParse(hour ?? '');
    final m = minute == null ? 0 : int.tryParse(minute);
    if (h == null || m == null || h > 24 || m > 59) return null;
    final pm = noon != null
        ? true
        : switch (ap?.toLowerCase()) {
            'a' => false,
            'p' => true,
            _ => null,
          };
    if (pm != null && (h == 0 || h > 12)) return null;
    return _Time(
      h,
      m,
      pm: pm,
      // 13:00, or 08:00 with its 0 written.
      twentyFour: h > 12 || (hour!.length == 2 && hour.startsWith('0')),
    );
  }

  static _Time? compact(String digits) {
    final h = int.parse(digits.substring(0, digits.length - 2));
    final m = int.parse(digits.substring(digits.length - 2));
    if (h > 24 || m > 59) return null;
    return _Time(h, m, twentyFour: h > 12 || digits.startsWith('0'));
  }

  final int hour;
  final int minute;
  final bool? pm;
  final bool twentyFour;

  /// Minutes after midnight, with [pm] if it didn't say.
  int at(bool pm) => (hour % 12 + (pm ? 12 : 0)) * 60 + minute;
  int get exact => hour * 60 + minute;
}

/// [start] to [end] in minutes after midnight, filling in AM or PM where
/// they weren't written: from the end's, or else 7 to 11 are mornings and
/// 12 to 6 afternoons; the end is then the first such time after the start.
(int, int)? _resolve(_Time? start, _Time? end) {
  if (start == null || end == null) return null;
  int from;
  if (start.twentyFour || end.twentyFour) {
    if (start.pm != null || end.pm != null) {
      from = start.pm == null ? start.exact : start.at(start.pm!);
    } else {
      final to = end.exact;
      return _checked(start.exact, to);
    }
  } else if (start.pm case final pm?) {
    from = start.at(pm);
  } else if (end.pm case final pm?) {
    from = start.at(pm);
    // 10:30-12 PM starts in the morning.
    if (from >= end.at(pm)) from = start.at(!pm);
  } else {
    from = start.at(start.hour == 12 || start.hour < 7);
  }
  final int to;
  if (end.pm case final pm?) {
    to = end.at(pm);
  } else if (end.twentyFour) {
    to = end.exact;
  } else {
    final morning = end.at(false);
    to = morning > from ? morning : end.at(true);
  }
  return _checked(from, to);
}

(int, int)? _checked(int start, int end) {
  final length = end - start;
  if (start < 0 || end > minutesInDay || length < 10 || length > 12 * 60) {
    return null;
  }
  return (start, end);
}

// Days ------------------------------------------------------------------

const _dayNames = {
  'monday': 1, 'mon': 1, 'tuesday': 2, 'tues': 2, 'tue': 2, //
  'wednesday': 3, 'wed': 3, 'thursday': 4, 'thurs': 4, 'thur': 4,
  'thu': 4, 'friday': 5, 'fri': 5, 'saturday': 6, 'sat': 6, 'sunday': 7,
  'sun': 7,
};

/// The days in [word]: a day's name, or letters run together as schools
/// write them, such as MWF, TTh, MTh or TR. With [hForThursday], as some
/// schools write it, TH is Tuesday and Thursday.
List<int>? daysInWord(String word, {bool hForThursday = false}) {
  final lower = word.toLowerCase();
  if (_dayNames[lower] case final day?) return [day];
  if (lower.isEmpty || lower.length > 10) return null;
  final days = <int>[];
  var i = 0;
  while (i < lower.length) {
    final rest = lower.substring(i);
    if (!hForThursday && rest.startsWith('th')) {
      days.add(4);
      i += 2;
      continue;
    }
    if (rest.startsWith('su')) {
      days.add(7);
      i += 2;
      continue;
    }
    if (rest.startsWith('sa')) {
      days.add(6);
      i += 2;
      continue;
    }
    final day = switch (rest[0]) {
      'm' => 1,
      't' => 2,
      'w' => 3,
      'r' || 'h' => 4,
      'f' => 5,
      's' => 6,
      'u' => 7,
      _ => null,
    };
    if (day == null) return null;
    days.add(day);
    i++;
  }
  return days;
}

/// Whether [text] writes Thursday as H, as in MH or WH, so that TH means
/// Tuesday and Thursday.
bool _usesH(String text) =>
    RegExp(r'\b[MTWHFS]*[MWFS]H[MTWHFS]*\b|(?<![A-Za-z])H(?![A-Za-z])')
        .hasMatch(text);

// Words with digits are one token, so that the letters of a room such as
// MSR103A aren't read as days.
final _token = RegExp(r"[A-Za-z0-9]+|[,/&|;+]|-|\s+|.");

/// Words that sit beside a class's time but aren't days or rooms.
const _markers = {'lec', 'lab', 'lecture', 'laboratory', 'rle', 'and'};

/// The days at the start of [text] and where they end, or none.
({Set<int> days, int end}) _daysAtStart(String text, bool hForThursday) {
  final days = <int>{};
  var end = 0;
  int? last;
  var dash = false;
  for (final match in _token.allMatches(text)) {
    final token = match[0]!;
    if (token.trim().isEmpty || ',/&|;+'.contains(token)) continue;
    if (token == '-') {
      dash = days.isNotEmpty;
      continue;
    }
    final lower = token.toLowerCase();
    if (_markers.contains(lower)) {
      if (days.isEmpty) continue;
      break;
    }
    final found = daysInWord(token, hForThursday: hForThursday);
    if (found == null) break;
    if (dash && last != null && found.length == 1 && found.first - last >= 4) {
      // M-F: every day between.
      for (var day = last; day <= found.first; day++) {
        days.add(day);
      }
    } else {
      days.addAll(found);
    }
    last = found.last;
    dash = false;
    end = match.end;
  }
  return (days: days, end: end);
}

/// The days at the end of [text] and where they start, or none.
({Set<int> days, int start}) _daysAtEnd(String text, bool hForThursday) {
  final tokens = _token.allMatches(text).toList();
  var start = text.length;
  var i = tokens.length - 1;
  // Markers such as "lec" between the days and the time.
  while (i >= 0 &&
      (tokens[i][0]!.trim().isEmpty ||
          _markers.contains(tokens[i][0]!.toLowerCase()))) {
    i--;
  }
  var first = i + 1;
  while (i >= 0) {
    final token = tokens[i][0]!;
    if (token.trim().isEmpty || ',/&+-|'.contains(token)) {
      i--;
      continue;
    }
    if (daysInWord(token, hForThursday: hForThursday) == null) break;
    first = i;
    i--;
  }
  if (first >= tokens.length) return (days: <int>{}, start: start);
  start = tokens[first].start;
  final days = _daysAtStart(text.substring(start), hForThursday).days;
  return (days: days, start: days.isEmpty ? text.length : start);
}

// Rooms -----------------------------------------------------------------

final _room = RegExp(
  r'^(?:(?:rm|room)\.?\s*)?(tba|tbd|online|'
  // Some schools have more than one: Gym 2, but not Gym and 2.0 units.
  r'(?:gym|field|court|avr|library)(?:[ -]?\d{1,4}[a-z]?(?!\.\d))?|'
  r'lab(?:oratory)?\.? ?\d{1,4}[a-z]?|(?:room|rm)\s*\d{1,4}[a-z]?|'
  r'[a-z]{0,10}[ -]?\d{1,4}[a-z]{0,3}(?:[-/][a-z0-9]{1,4})?)(?![a-z0-9])',
  caseSensitive: false,
);

/// The room at the start of [text], skipping words such as "lec", and
/// where it ends; or none. "Lab" is part of the room if a number follows.
({String room, int end}) _roomAtStart(String text) {
  final skipped = RegExp(
    r'^(?:[\s,;|]+|\b(?:lec(?:ture)?|lab(?:oratory)?(?!\.? ?\d))\b\.?)*',
    caseSensitive: false,
  ).firstMatch(text)!.end;
  final match = _room.firstMatch(text.substring(skipped));
  if (match == null) return (room: '', end: 0);
  return (room: match[0]!.trim(), end: skipped + match.end);
}

// Names -----------------------------------------------------------------

final _code = RegExp(
  r'^([A-Z]{2,6}(?:[ -]?\d{1,4}(?:\.\d{1,2})?[A-Z]{0,2}|-[A-Z]{2,5}\d{0,3})'
  // With a letter lost in reading, as T-133 for IT-133.
  r'|[A-Z]-\d{1,4}[A-Z]{0,2})'
  r'(?=[\s,;:|]|$)',
);

/// A row's or a class's number before its code or name: 12, 20451, A190.
final _classNumber = RegExp(r'^(?:\d{1,6}|[A-Z]\d{2,6}[A-Z]?)(?=\s|$)');
final _number = RegExp(r'^\(?\d+(?:\.\d+)?\)?[.)]?$');

/// A class's code and name from the cells before its time: a number or
/// two first (the row's or the class's number) are left out, then a code
/// such as IT-133L or PA 101 if there's one, then the name, up to the
/// units.
({String code, String name}) _nameOf(List<String> cells) {
  final rest = [...cells];
  while (rest.isNotEmpty) {
    if (_number.hasMatch(rest.first)) {
      rest.removeAt(0);
      continue;
    }
    final number = _classNumber.firstMatch(rest.first);
    if (number == null) break;
    final after = rest.first.substring(number.end).trim();
    // One like A190 only before a code, as a code can look like it.
    if (!RegExp(r'^\d').hasMatch(number[0]!) &&
        !_code.hasMatch(
          after.isEmpty ? rest.elementAtOrNull(1) ?? '' : after,
        )) {
      break;
    }
    if (after.isEmpty) {
      rest.removeAt(0);
    } else {
      rest[0] = after;
    }
  }
  if (rest.isEmpty) return (code: '', name: '');
  var code = '';
  if (_code.firstMatch(rest.first) case final match?) {
    code = match[1]!;
    final after = rest.first.substring(match.end).trim();
    if (after.isEmpty ||
        (rest.length > 1 && RegExp(r'^[A-Z0-9-]{1,5}$').hasMatch(after))) {
      rest.removeAt(0);
    } else {
      rest[0] = after;
    }
  }
  final words = <String>[];
  for (final cell in rest) {
    if (_number.hasMatch(cell)) break;
    words.addAll(cell.split(RegExp(r'\s+')));
  }
  // Units and lab hours run into the name: "Data Structures 3 0".
  var numbers = 0;
  while (numbers < words.length &&
      _number.hasMatch(words[words.length - 1 - numbers])) {
    numbers++;
  }
  if (numbers >= 2 ||
      (numbers == 1 && words.last.contains('.') && words.length > 1)) {
    words.removeRange(words.length - numbers, words.length);
  }
  return (code: code, name: _tidy(words.join(' ')));
}

const _smallWords = {
  'of', 'and', 'the', 'in', 'to', 'for', 'on', 'at', 'a', 'an', 'with', //
  'or', 'by', 'from',
};

/// [text] in ordinary capitals if it's all in capitals: words get a
/// capital first letter, small ones such as "of" none, and ones such as
/// IT, PE or NSTP (two letters, or no vowels) and II stay as they are.
String _tidy(String text, {bool everyWord = false}) {
  final clean = text
      // "Elective V- System" to "Elective V - System".
      .replaceAllMapped(RegExp(r'(?<=\S)-(?=\s)|(?<=\s)-(?=\S)'), (_) => ' - ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .replaceAll(RegExp(r'^[\s,;:|.-]+|[\s,;:|-]+$'), '');
  if (clean.toUpperCase() != clean || !RegExp('[A-Z]').hasMatch(clean)) {
    return clean;
  }
  var first = true;
  return clean.replaceAllMapped(RegExp(r"[A-Za-z][A-Za-z']*"), (match) {
    final word = match[0]!;
    final lower = word.toLowerCase();
    final isFirst = first;
    first = false;
    if (!isFirst && _smallWords.contains(lower)) return lower;
    if (_romanNumeral.hasMatch(word)) return word;
    // IT, PE, NSTP, STS.
    if (!everyWord &&
        (word.length <= 2 || !RegExp('[AEIOUY]').hasMatch(word))) {
      return word;
    }
    return _capital(lower);
  });
}

final _romanNumeral = RegExp(r'^(?:I{1,3}|IV|VI{0,3}|IX|X)$');

String _capital(String word) =>
    word.isEmpty ? word : word[0].toUpperCase() + word.substring(1);

/// The teacher in the cells after a class's time and room: the first with
/// words and no digits, such as "DELA CRUZ, JUAN P.".
String _teacherOf(List<String> cells) {
  for (final cell in cells) {
    final text = cell.trim();
    if (RegExp(r'\d').hasMatch(text)) continue;
    if (!RegExp('[A-Za-z]{2,}').hasMatch(text)) continue;
    if (RegExp(
      r'^(?:tba|tbd|regular|irregular|lec|lab|lecture|laboratory|online|'
      r'face to face|f2f)$',
      caseSensitive: false,
    ).hasMatch(text)) {
      continue;
    }
    return _tidy(text, everyWord: true);
  }
  return '';
}

/// Common misreads in times: 7:3O, l:00, 9 arn, 7 prm, 12 pn.
String _fixMisreads(String text) => text
    .replaceAllMapped(RegExp(r'(?<=\d[:.;]\d?)[Oo]'), (_) => '0')
    .replaceAllMapped(RegExp(r'(?<=[:.;])[Oo](?=\d)'), (_) => '0')
    .replaceAllMapped(RegExp(r'(?<![A-Za-z])[lI](?=[:.;]\d\d)'), (_) => '1')
    .replaceAllMapped(
      RegExp(r'(?<=\d\s?)([ap])(?:rn|rm|n)(?![a-z])', caseSensitive: false),
      (match) => '${match[1]}m',
    );

/// [rows] with a number that ran into the cell before it, such as the
/// units in "Data Structures 3", in a cell of its own when it's where a
/// column of numbers is, before the row's first time. Then a name such as
/// "Capstone Project 2" keeps its number.
List<ScheduleRow> _numbersApart(List<ScheduleRow> rows) {
  final columns = [
    for (final row in rows)
      for (final cell in row)
        if (_number.hasMatch(cell.text)) ?cell.middle,
  ];
  if (columns.isEmpty) return rows;
  return [
    for (final row in rows)
      if (row.indexWhere((cell) => _timesIn(cell.text).isNotEmpty)
          case final timeAt when timeAt > 0)
        [
          for (final (i, cell) in row.indexed)
            if (i < timeAt) ..._numberApart(cell, columns) else cell,
        ]
      else
        row,
  ];
}

List<ScheduleCell> _numberApart(ScheduleCell cell, List<double> columns) {
  final match = RegExp(r'^(.*\S)\s+(\d{1,2}(?:\.\d{1,2})?)$')
      .firstMatch(cell.text);
  if ((match, cell.left, cell.right) case (
    final match?,
    final left?,
    final right?,
  )) {
    // Where the number is, going by the width of a letter.
    final letter = (right - left) / cell.text.length;
    final number = match[2]!;
    final middle = right - letter * number.length / 2;
    if (columns.any((column) => (column - middle).abs() <= letter * 1.5)) {
      return [
        ScheduleCell(match[1]!, left, right - letter * (number.length + 1)),
        ScheduleCell(number, right - letter * number.length, right),
      ];
    }
  }
  return [cell];
}

// Tables ----------------------------------------------------------------

/// The classes in a study load's table: each row with a time is a class,
/// or another time for the class above if it has no name or code.
List<ScheduleClass> _readTable(List<ScheduleRow> rows) {
  final texts = [
    for (final row in rows)
      [
        for (final cell in row)
          if (cell.text.isNotEmpty) cell.text,
      ].join(' | '),
  ];
  final hForThursday = _usesH(texts.join('\n'));
  final found = [for (final text in texts) _timesIn(text)];

  // Whether this study load writes the days before its times, as in
  // "TTh 8:30-10AM", or after, as in "7:30-9 am MTh".
  var before = 0;
  var after = 0;
  for (var r = 0; r < rows.length; r++) {
    for (final time in found[r]) {
      if (_daysAtEnd(
        texts[r].substring(0, time.from),
        hForThursday,
      ).days.isNotEmpty) {
        before++;
      }
      if (_daysAtStart(
        texts[r].substring(time.to),
        hForThursday,
      ).days.isNotEmpty) {
        after++;
      }
    }
  }
  final daysFirst = before > after;

  final classes = <_Draft>[];
  var lastRowWasClass = false;
  for (var r = 0; r < rows.length; r++) {
    final text = texts[r];
    final times = found[r];
    if (times.isEmpty) {
      // A class without a time yet: "IT 101 ... TBA".
      final cells = _cellsOf(text);
      final name = _nameOf([
        for (final cell in cells)
          if (!RegExp(r'^TB[AD]$', caseSensitive: false).hasMatch(cell)) cell,
      ]);
      if (name.code.isNotEmpty &&
          RegExp(r'\bTB[AD]\b', caseSensitive: false).hasMatch(text)) {
        classes.add(_Draft(name.code, name.name, _teacherAfterTba(cells)));
        lastRowWasClass = true;
        continue;
      }
      // The rest of a long name, on the line below.
      if (lastRowWasClass &&
          classes.isNotEmpty &&
          RegExp(r'^\(|^[a-z]').hasMatch(text) &&
          text.length <= 40 &&
          !RegExp(r'\d').hasMatch(text)) {
        classes.last.name = '${classes.last.name} ${_tidy(text)}'.trim();
      }
      lastRowWasClass = false;
      continue;
    }

    final meetings = <ClassMeeting>[];
    var headEnd = text.length;
    var tailStart = 0;
    var previousEnd = 0;
    for (var t = 0; t < times.length; t++) {
      final time = times[t];
      final nextFrom = t + 1 < times.length ? times[t + 1].from : text.length;
      final beforeText = text.substring(previousEnd, time.from);
      final afterText = text.substring(time.to, nextFrom);
      final daysBefore = _daysAtEnd(beforeText, hForThursday);
      final daysAfter = _daysAtStart(afterText, hForThursday);
      final useBefore = daysFirst
          ? daysBefore.days.isNotEmpty || daysAfter.days.isEmpty
          : daysAfter.days.isEmpty && daysBefore.days.isNotEmpty;
      var start = time.from;
      var end = time.to;
      Set<int> days;
      if (useBefore) {
        days = daysBefore.days;
        if (days.isNotEmpty) start = previousEnd + daysBefore.start;
      } else {
        days = daysAfter.days;
        end = time.to + daysAfter.end;
      }
      if (time.bare && days.isEmpty) continue;
      final room = _roomAtStart(text.substring(end, nextFrom));
      end += room.end;
      meetings.add(
        ClassMeeting(
          weekdays: days,
          start: time.start,
          end: time.end,
          room: cleanText(room.room, ClassMeeting.maxRoomLength),
        ),
      );
      if (t == 0) headEnd = start;
      tailStart = end;
      previousEnd = end;
    }

    if (meetings.isEmpty) {
      lastRowWasClass = false;
      continue;
    }
    final name = _nameOf(_cellsOf(text.substring(0, headEnd)));
    final teacher = _teacherOf(_cellsOf(text.substring(tailStart)));
    if (name.code.isEmpty && name.name.isEmpty && classes.isNotEmpty) {
      // Another time for the class above.
      classes.last.meetings.addAll(meetings);
    } else {
      classes.add(
        _Draft(name.code, name.name, teacher)..meetings.addAll(meetings),
      );
    }
    lastRowWasClass = true;
  }
  return _finish(classes);
}

List<String> _cellsOf(String text) => [
  for (final cell in text.split('|'))
    if (cell.trim().isNotEmpty) cell.trim(),
];

String _teacherAfterTba(List<String> cells) {
  final at = cells.indexWhere(
    (cell) => RegExp(r'\bTB[AD]\b', caseSensitive: false).hasMatch(cell),
  );
  return at < 0 ? '' : _teacherOf(cells.sublist(at + 1));
}

class _Draft {
  _Draft(this.code, this.name, this.teacher);

  final String code;
  String name;
  final String teacher;
  final meetings = <ClassMeeting>[];
}

/// [drafts] as classes, those with the same code and name together, each
/// meeting at most once.
List<ScheduleClass> _finish(List<_Draft> drafts) {
  final merged = <String, _Draft>{};
  final order = <_Draft>[];
  for (final draft in drafts) {
    final key = '${draft.code}\n${draft.name}'.toLowerCase();
    if (draft.code.isNotEmpty || draft.name.isNotEmpty) {
      if (merged[key] case final same?) {
        same.meetings.addAll(draft.meetings);
        continue;
      }
      merged[key] = draft;
    }
    order.add(draft);
  }
  return [
    for (final draft in order.take(ClassSchedule.maxClasses))
      ScheduleClass(
        id: '',
        name: cleanText(draft.name, ScheduleClass.maxNameLength),
        code: cleanText(draft.code, ScheduleClass.maxCodeLength),
        teacher: cleanText(draft.teacher, ScheduleClass.maxTeacherLength),
        meetings: _joined(draft.meetings)
            .take(ScheduleClass.maxMeetings)
            .toList(),
      ),
  ];
}

/// [meetings] with those at the same time in the same room put together,
/// their days joined, and repeats left out.
List<ClassMeeting> _joined(List<ClassMeeting> meetings) {
  final joined = <ClassMeeting>[];
  for (final meeting in meetings) {
    final same = joined.indexWhere(
      (each) =>
          each.start == meeting.start &&
          each.end == meeting.end &&
          each.room == meeting.room,
    );
    if (same < 0) {
      joined.add(meeting);
    } else {
      joined[same] = joined[same].copyWith(
        weekdays: {...joined[same].weekdays, ...meeting.weekdays},
      );
    }
  }
  return joined;
}

// Timetables --------------------------------------------------------------

/// The classes in a week's timetable, with a column for each day and a row
/// for each time; null if [rows] isn't one.
List<ScheduleClass>? _readTimetable(List<ScheduleRow> rows) {
  final headerAt = rows.indexWhere(
    (row) =>
        row
            .where((cell) => _dayNames.containsKey(_dayWord(cell.text)))
            .length >=
        3,
  );
  if (headerAt < 0) return null;
  final header = rows[headerAt];
  final columns = [
    for (var i = 0; i < header.length; i++)
      if (_dayNames[_dayWord(header[i].text)] case final day?)
        (day: day, index: i, middle: header[i].middle),
  ];
  final byPosition = columns.every((column) => column.middle != null);

  // Each row after the header: its time, and what's under each day.
  final slots = <({int start, int? end, Map<int, String> cells})>[];
  for (final row in rows.skip(headerAt + 1)) {
    if (row.isEmpty) continue;
    final label = row.first.text;
    final range = _timesIn(label);
    int start;
    int? end;
    if (range.isNotEmpty) {
      (start, end) = (range.first.start, range.first.end);
    } else if (_oneTime.firstMatch(label.trim()) case final match?) {
      final time = _Time.of(match[1], match[2], match[3], match[4]);
      if (time == null) continue;
      start = time.pm != null
          ? time.at(time.pm!)
          : time.twentyFour
          ? time.exact
          : time.at(time.hour == 12 || time.hour < 7);
    } else {
      continue;
    }
    // Times only go forward down the table: 1:00 after 12:00 is 1 PM.
    if (slots.isNotEmpty &&
        start < slots.last.start &&
        start + 720 < minutesInDay) {
      start += 720;
      if (end != null) end += 720;
    }
    final cells = <int, String>{};
    for (var i = 1; i < row.length; i++) {
      final cell = row[i];
      final int? day;
      if (byPosition && cell.middle != null) {
        day = columns
            .reduce(
              (a, b) =>
                  (a.middle! - cell.middle!).abs() <=
                      (b.middle! - cell.middle!).abs()
                  ? a
                  : b,
            )
            .day;
      } else {
        day = columns.where((column) => column.index == i).firstOrNull?.day;
      }
      if (day == null) continue;
      final text = _tidy(cell.text);
      if (text.isEmpty || _dayNames.containsKey(_dayWord(text))) continue;
      cells[day] = cells.containsKey(day) ? '${cells[day]} $text' : text;
    }
    slots.add((start: start, end: end, cells: cells));
  }
  if (slots.isEmpty) return null;

  // Each name's blocks, one a day for as many rows as it fills.
  final drafts = <String, _Draft>{};
  for (final (:day, index: _, middle: _) in columns) {
    String? name;
    var room = '';
    var from = 0;
    var to = 0;
    void close() {
      if (name case final named?) {
        final draft = drafts.putIfAbsent(
          named.toLowerCase(),
          () => _Draft('', named, ''),
        );
        draft.meetings.add(
          ClassMeeting(weekdays: {day}, start: from, end: to, room: room),
        );
      }
      name = null;
      room = '';
    }

    for (var s = 0; s < slots.length; s++) {
      final slot = slots[s];
      final end =
          slot.end ??
          (s + 1 < slots.length ? slots[s + 1].start : slot.start + 60);
      final text = slot.cells[day];
      if (text != null &&
          name != null &&
          text.toLowerCase() == name!.toLowerCase()) {
        to = end;
        continue;
      }
      // "Rm 204" under the name, in the next row.
      if (text != null && name != null && room.isEmpty) {
        final found = _roomAtStart(text);
        if (found.end == text.length && found.room.isNotEmpty) {
          room = found.room;
          to = end;
          continue;
        }
      }
      close();
      if (text != null) {
        name = text;
        from = slot.start;
        to = end;
      }
    }
    close();
  }
  return _finish(drafts.values.toList());
}

/// [text] as a day's name might be written in a timetable's header.
String _dayWord(String text) =>
    text.trim().toLowerCase().replaceAll(RegExp(r'[.:]+$'), '');
