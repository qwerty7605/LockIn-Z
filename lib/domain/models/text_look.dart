import 'dart:convert';
import 'dart:math' as math;

/// What a letter can be besides plain.
enum LetterMark { bold, italic, underline, strike, raised, lowered }

/// How a letter of typed text looks, where that differs from the rest.
class LetterLook {
  const LetterLook({this.marks = 0, this.color, this.highlight});

  static const plain = LetterLook();

  /// A bit for each [LetterMark] it has.
  final int marks;

  /// 32-bit ARGB, or null for the text's own color.
  final int? color;

  /// The color behind it, or null for none.
  final int? highlight;

  bool has(LetterMark mark) => marks & (1 << mark.index) != 0;

  /// The same with [mark] or without it. A letter is never both raised and
  /// lowered.
  LetterLook marked(LetterMark mark, {required bool on}) {
    var bits = marks;
    if (on && mark == LetterMark.raised) {
      bits &= ~(1 << LetterMark.lowered.index);
    }
    if (on && mark == LetterMark.lowered) {
      bits &= ~(1 << LetterMark.raised.index);
    }
    final bit = 1 << mark.index;
    return LetterLook(
      marks: on ? bits | bit : bits & ~bit,
      color: color,
      highlight: highlight,
    );
  }

  LetterLook withColor(int? color) =>
      LetterLook(marks: marks, color: color, highlight: highlight);

  LetterLook withHighlight(int? highlight) =>
      LetterLook(marks: marks, color: color, highlight: highlight);

  @override
  bool operator ==(Object other) =>
      other is LetterLook &&
      other.marks == marks &&
      other.color == color &&
      other.highlight == highlight;

  @override
  int get hashCode => Object.hash(marks, color, highlight);
}

/// Letters next to each other that look the same, from [start] up to [end].
typedef TextRun = ({int start, int end, LetterLook look});

/// What stands before a line.
enum LineMarker { none, bullet, number, letter, checkbox }

/// How large and strong a line is.
enum LineSize {
  normal(1),
  title(1.8),
  heading(1.4),
  smallHeading(1.15);

  const LineSize(this.scale);

  /// Its letters' size, as a share of the text's.
  final double scale;
}

/// How a line of typed text looks.
class LineLook {
  const LineLook({
    this.marker = LineMarker.none,
    this.level = 0,
    this.isDone = false,
    this.size = LineSize.normal,
  });

  static const plain = LineLook();

  final LineMarker marker;

  /// How far a list's line is within other lists, from 0.
  final int level;
  static const deepest = 4;

  /// Whether its checkbox is ticked.
  final bool isDone;
  final LineSize size;

  LineLook copyWith({
    LineMarker? marker,
    int? level,
    bool? isDone,
    LineSize? size,
  }) => LineLook(
    marker: marker ?? this.marker,
    level: (level ?? this.level).clamp(0, deepest),
    isDone: isDone ?? this.isDone,
    size: size ?? this.size,
  );

  @override
  bool operator ==(Object other) =>
      other is LineLook &&
      other.marker == marker &&
      other.level == level &&
      other.isDone == isDone &&
      other.size == size;

  @override
  int get hashCode => Object.hash(marker, level, isDone, size);
}

enum TextSide { start, center, end, justified }

/// How typed text looks beyond its font, size and color: its letters, its
/// lines, and the box around it. What it says is kept apart from it, so
/// search and older versions of the app read it as they always did. Whatever
/// it says about letters or lines that aren't there counts for nothing.
class TextLook {
  const TextLook({
    this.runs = const [],
    this.lines = const [],
    this.side = TextSide.start,
    this.spacing = 1,
    this.fill,
    this.border,
    this.isNote = false,
  });

  static const plain = TextLook();

  /// A sticky note's: only a small sign shows, which opens what it says.
  static const note = TextLook(isNote: true);

  /// In order, never overlapping, none of them plain.
  final List<TextRun> runs;

  /// The looks of the lines from the first on; those after them are plain.
  final List<LineLook> lines;
  final TextSide side;

  /// How far lines are apart, as a share of the usual.
  final double spacing;

  /// The color of the box behind it, or null for none.
  final int? fill;

  /// The color of the line around it, or null for none.
  final int? border;

  /// Whether it's a sticky note.
  final bool isNote;

  static const leastSpacing = 0.8;
  static const mostSpacing = 3.0;

  /// The most that's read from a file, so text always draws soon.
  static const _mostRuns = 4000;
  static const _mostLines = 1000;

  bool get hasBox => fill != null || border != null;

  /// Whether there's nothing to it.
  bool get isPlain =>
      runs.isEmpty &&
      lines.every((line) => line == LineLook.plain) &&
      side == TextSide.start &&
      spacing == 1 &&
      !hasBox &&
      !isNote;

  LineLook line(int index) =>
      index < lines.length ? lines[index] : LineLook.plain;

  /// How the letter at [index] looks.
  LetterLook letter(int index) {
    for (final run in runs) {
      if (run.start > index) break;
      if (index < run.end) return run.look;
    }
    return LetterLook.plain;
  }

  TextLook copyWith({
    List<TextRun>? runs,
    List<LineLook>? lines,
    TextSide? side,
    double? spacing,
    int? Function()? fill,
    int? Function()? border,
  }) => TextLook(
    runs: runs ?? this.runs,
    lines: lines ?? this.lines,
    side: side ?? this.side,
    spacing: (spacing ?? this.spacing).clamp(leastSpacing, mostSpacing),
    fill: fill == null ? this.fill : fill(),
    border: border == null ? this.border : border(),
    isNote: isNote,
  );

  /// The parts of what's from [start] up to [end] that look the same, plain
  /// ones too.
  Iterable<TextRun> between(int start, int end) sync* {
    var at = start;
    for (final run in runs) {
      if (run.end <= at) continue;
      if (run.start >= end) break;
      if (run.start > at) {
        yield (start: at, end: run.start, look: LetterLook.plain);
        at = run.start;
      }
      final until = math.min(run.end, end);
      yield (start: at, end: until, look: run.look);
      at = until;
    }
    if (at < end) yield (start: at, end: end, look: LetterLook.plain);
  }

  /// The same with the letters from [start] up to [end] changed.
  TextLook withLetters(
    int start,
    int end,
    LetterLook Function(LetterLook look) change,
  ) => copyWith(
    runs: _joined([
      ...between(0, start),
      for (final run in between(start, end))
        (start: run.start, end: run.end, look: change(run.look)),
      ...between(end, math.max(end, runs.isEmpty ? 0 : runs.last.end)),
    ]),
  );

  static List<TextRun> _joined(List<TextRun> runs) {
    final joined = <TextRun>[];
    for (final run in runs) {
      if (run.start >= run.end || run.look == LetterLook.plain) continue;
      if (joined.isNotEmpty &&
          joined.last.end == run.start &&
          joined.last.look == run.look) {
        joined.last = (start: joined.last.start, end: run.end, look: run.look);
      } else {
        joined.add(run);
      }
    }
    return joined;
  }

  /// The same with the lines of [content] that the letters from [start] to
  /// [end] are on changed.
  TextLook withLines(
    String content,
    int start,
    int end,
    LineLook Function(LineLook look) change,
  ) {
    final (first, last) = (lineAt(content, start), lineAt(content, end));
    return copyWith(
      lines: [
        for (var i = 0; i < math.max(lines.length, last + 1); i++)
          i >= first && i <= last ? change(line(i)) : line(i),
      ],
    );
  }

  /// Which line of [content] the letter at [index] is on.
  static int lineAt(String content, int index) => '\n'
      .allMatches(content.substring(0, index.clamp(0, content.length)))
      .length;

  /// The look [content] has once what's from [start] up to [end] of it is
  /// replaced by [inserted], whose letters look like [typed].
  TextLook afterReplacing(
    String content,
    int start,
    int end,
    String inserted, {
    LetterLook? typed,
  }) {
    final moved = inserted.length - (end - start);
    final look = typed ?? letter(start < end ? start : math.max(0, start - 1));
    final last = runs.isEmpty ? 0 : runs.last.end;
    final first = lineAt(content, start);
    final gone = lineAt(content, end) - first;
    final added = '\n'.allMatches(inserted).length;
    // A list goes on when Enter is pressed in it, but not what's ticked, and
    // not a heading.
    final from = line(first);
    final next = from.copyWith(isDone: false, size: LineSize.normal);
    return copyWith(
      runs: _joined([
        ...between(0, start),
        (start: start, end: start + inserted.length, look: look),
        for (final run in between(end, math.max(end, last)))
          (start: run.start + moved, end: run.end + moved, look: run.look),
      ]),
      lines: gone == 0 && added == 0
          ? lines
          : [
              for (var i = 0; i <= first; i++) line(i),
              for (var i = 0; i < added; i++) next,
              for (var i = first + gone + 1; i < lines.length; i++) lines[i],
            ],
    );
  }

  /// The look of what's from [start] on in [content], on its own.
  TextLook from(String content, int start) => afterReplacing(
    content,
    0,
    start,
    '',
    typed: LetterLook.plain,
  ).copyWith(lines: lines.skip(lineAt(content, start)).toList());

  /// What stands before each line of [content], such as "1." or "•"; empty
  /// where nothing does.
  List<String> markersOf(String content) {
    final counts = List.filled(LineLook.deepest + 1, 0);
    final kinds = List.filled(LineLook.deepest + 1, LineMarker.none);
    return [
      for (final (i, _) in content.split('\n').indexed)
        _markerOf(line(i), counts, kinds),
    ];
  }

  static String _markerOf(
    LineLook look,
    List<int> counts,
    List<LineMarker> kinds,
  ) {
    final level = look.level;
    if (look.marker == LineMarker.none) {
      counts.fillRange(0, counts.length, 0);
      return '';
    }
    // What's deeper starts anew after this one, and so does another kind.
    counts.fillRange(level + 1, counts.length, 0);
    if (kinds[level] != look.marker) counts[level] = 0;
    kinds[level] = look.marker;
    final count = ++counts[level];
    return switch (look.marker) {
      LineMarker.bullet => const ['•', '◦', '▪'][level % 3],
      LineMarker.checkbox => look.isDone ? '☑' : '☐',
      LineMarker.number => switch (level % 3) {
        0 => '$count.',
        1 => '${_letters(count)}.',
        _ => '${_roman(count)}.',
      },
      _ => switch (level % 3) {
        0 => '${_letters(count)}.',
        1 => '${_roman(count)}.',
        _ => '$count.',
      },
    };
  }

  /// a, b, … z, aa, ab, as in a list.
  static String _letters(int count) {
    var rest = count;
    var letters = '';
    while (rest > 0) {
      rest--;
      letters = String.fromCharCode(0x61 + rest % 26) + letters;
      rest ~/= 26;
    }
    return letters;
  }

  static String _roman(int count) {
    var rest = count;
    final roman = StringBuffer();
    for (final (value, sign) in const [
      (1000, 'm'), (900, 'cm'), (500, 'd'), (400, 'cd'), (100, 'c'), //
      (90, 'xc'), (50, 'l'), (40, 'xl'), (10, 'x'), (9, 'ix'), //
      (5, 'v'), (4, 'iv'), (1, 'i'),
    ]) {
      while (rest >= value) {
        roman.write(sign);
        rest -= value;
      }
    }
    return '$roman';
  }

  /// [content] with its lists' signs, for other apps.
  String written(String content) {
    final markers = markersOf(content);
    return [
      for (final (i, said) in content.split('\n').indexed)
        markers[i].isEmpty
            ? said
            : '${'   ' * line(i).level}${markers[i]} $said',
    ].join('\n');
  }

  /// Reads what [toString] wrote, for text that says [content]. Null if it's
  /// anything else, or plain. Files from elsewhere can say anything here.
  static TextLook? parse(String? text) {
    if (text == null || text.length > 400000) return null;
    final Object? json;
    try {
      json = jsonDecode(text);
    } on FormatException {
      return null;
    }
    if (json is! Map<String, Object?>) return null;
    final runs = <TextRun>[];
    if (json['runs'] case final List<Object?> list) {
      for (final run in list.take(_mostRuns)) {
        if (run
            case [
              final int start,
              final int end,
              final int marks,
              final Object? color,
              final Object? highlight,
            ]
            when start >= (runs.isEmpty ? 0 : runs.last.end) &&
                end > start &&
                end < 1 << 31) {
          var look = LetterLook(
            color: _color(color),
            highlight: _color(highlight),
          );
          for (final mark in LetterMark.values) {
            if (marks & (1 << mark.index) != 0) {
              look = look.marked(mark, on: true);
            }
          }
          runs.add((start: start, end: end, look: look));
        }
      }
    }
    final look = TextLook(
      runs: _joined(runs),
      lines: [
        if (json['lines'] case final List<Object?> list)
          for (final line in list.take(_mostLines))
            if (line case [
              final int marker,
              final int level,
              final int done,
              final int size,
            ])
              LineLook(
                marker: _of(LineMarker.values, marker),
                level: level.clamp(0, LineLook.deepest),
                isDone: done == 1,
                size: _of(LineSize.values, size),
              )
            else
              LineLook.plain,
      ],
      side: _of(TextSide.values, json['side']),
      spacing: switch (json['spacing']) {
        final num spacing when spacing.isFinite => spacing.toDouble().clamp(
          leastSpacing,
          mostSpacing,
        ),
        _ => 1,
      },
      fill: _color(json['fill']),
      border: _color(json['border']),
      isNote: json['note'] == 1,
    );
    return look.isPlain ? null : look;
  }

  static T _of<T>(List<T> values, Object? index) =>
      index is int && index >= 0 && index < values.length
      ? values[index]
      : values.first;

  static int? _color(Object? color) =>
      color is int && color >= 0 && color <= 0xFFFFFFFF ? color : null;

  @override
  String toString() {
    var kept = lines.length;
    while (kept > 0 && lines[kept - 1] == LineLook.plain) {
      kept--;
    }
    return jsonEncode({
      if (runs.isNotEmpty)
        'runs': [
          for (final (:start, :end, :look) in runs)
            [start, end, look.marks, look.color, look.highlight],
        ],
      if (kept > 0)
        'lines': [
          for (final line in lines.take(kept))
            [
              line.marker.index,
              line.level,
              if (line.isDone) 1 else 0,
              line.size.index,
            ],
        ],
      if (side != TextSide.start) 'side': side.index,
      if (spacing != 1) 'spacing': spacing,
      'fill': ?fill,
      'border': ?border,
      if (isNote) 'note': 1,
    });
  }
}
