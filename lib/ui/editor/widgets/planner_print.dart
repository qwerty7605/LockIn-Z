import 'dart:ui';

import '../../../domain/models/page_paper.dart';
import '../../../domain/models/page_text.dart';
import '../../../domain/models/plan_item.dart';
import '../../../domain/models/study_stats.dart';
import '../../core/readable_color.dart';
import 'paper_ruling.dart';

/// Where a tap on a planner page goes: the page of [kind] that covers
/// [date].
typedef PlannerLink = ({Rect area, PlannerPageKind kind, DateTime date});

/// What's printed on a planner page: its lines and boxes, its words, and
/// the parts that go to other pages when tapped. In page points.
class PlannerPrint {
  const PlannerPrint(this.marks, this.labels, this.links);

  final List<RulingMarks> marks;
  final List<PageText> labels;
  final List<PlannerLink> links;
}

const _months = [
  'January',
  'February',
  'March',
  'April',
  'May',
  'June',
  'July',
  'August',
  'September',
  'October',
  'November',
  'December',
];
const _weekdays = [
  'Monday',
  'Tuesday',
  'Wednesday',
  'Thursday',
  'Friday',
  'Saturday',
  'Sunday',
];

const _ink = 0xFF3B3346;
const _faint = 0xFF5A5463;
const _margin = 36.0;

/// The weekdays in the planner's order, Monday being 1.
List<int> _weekdayOrder(PlannerTemplate template) => template.weekStartsMonday
    ? const [1, 2, 3, 4, 5, 6, 7]
    : const [7, 1, 2, 3, 4, 5, 6];

String _shortDate(DateTime day) =>
    '${_months[day.month - 1].substring(0, 3)} '
    '${day.day}';

/// The page's title, like "January 2027".
String plannerTitle(PlannerTemplate template) {
  final date = template.date;
  final last = template.lastDay;
  return switch (template.kind) {
    PlannerPageKind.year =>
      date.month == 1
          ? '${date.year}'
          : '${_months[date.month - 1]} ${date.year} – '
                '${_months[last.month - 1]} ${last.year}',
    PlannerPageKind.month => '${_months[date.month - 1]} ${date.year}',
    PlannerPageKind.week =>
      date.month == last.month
          ? '${_shortDate(date)} – ${last.day}, ${last.year}'
          : date.year == last.year
          ? '${_shortDate(date)} – ${_shortDate(last)}, ${last.year}'
          : '${_shortDate(date)}, ${date.year} – '
                '${_shortDate(last)}, ${last.year}',
    PlannerPageKind.day =>
      '${_weekdays[date.weekday - 1]}, ${_months[date.month - 1]} '
          '${date.day}, ${date.year}',
  };
}

PageText _label(
  String content,
  double x,
  double y, {
  double size = 9,
  int color = _ink,
  double width = 400,
}) => PageText(
  id: '',
  pageId: '',
  content: content,
  fontSize: size,
  color: color,
  x: x,
  y: y,
  width: width,
  height: size * 1.3,
  addedAt: DateTime.utc(2026),
);

/// [text] cut short to about [width] points at [size].
String _fit(String text, double width, double size) {
  final most = (width / (size * 0.52)).floor();
  if (text.length <= most) return text;
  return most < 2 ? '' : '${text.substring(0, most - 1).trimRight()}…';
}

/// The planner's color, deep enough for headings to read on its light
/// tint and on white.
int _headingInk(int accent) =>
    // A little over 4.5:1, so rounding can't take it under.
    readableShade(Color(accent), _mix(accent, 0.82), ratio: 4.7).toARGB32();

Color _mix(int accent, double white) =>
    Color.lerp(Color(accent), const Color(0xFFFFFFFF), white)!;

/// A filled box, drawn as one thick line so it prints like the rest.
RulingMarks _box(Rect rect, Color color) => RulingMarks.lines(
  [Offset(rect.left, rect.center.dy), Offset(rect.right, rect.center.dy)],
  color: color,
  width: rect.height,
);

RulingMarks _lines(List<Offset> points, {Color? color, double width = 0.6}) =>
    RulingMarks.lines(
      points,
      color: color ?? const Color(0xFFD3CEDB),
      width: width,
    );

List<Offset> _rect(Rect rect) => [
  rect.topLeft,
  rect.topRight,
  rect.topRight,
  rect.bottomRight,
  rect.bottomRight,
  rect.bottomLeft,
  rect.bottomLeft,
  rect.topLeft,
];

/// The heading band at the top, which goes to the page above when tapped.
(List<RulingMarks>, List<PageText>, List<PlannerLink>) _heading(
  PlannerTemplate template,
  Size page,
) {
  final band = Rect.fromLTWH(_margin, _margin, page.width - _margin * 2, 46);
  final up = switch (template.kind) {
    PlannerPageKind.year => null,
    PlannerPageKind.month => PlannerPageKind.year,
    PlannerPageKind.week => PlannerPageKind.month,
    PlannerPageKind.day => PlannerPageKind.week,
  };
  return (
    [_box(band, Color(template.accent))],
    [
      _label(
        plannerTitle(template),
        band.left + 16,
        band.top + 11,
        size: 18,
        color: textOn(Color(template.accent)).toARGB32(),
        width: band.width - 32,
      ),
    ],
    [
      if (up != null)
        (
          area: band,
          kind: up,
          // A week belongs to the month most of its days are in.
          date: up == PlannerPageKind.month
              ? DateTime(
                  template.date.year,
                  template.date.month,
                  template.date.day + 3,
                )
              : template.date,
        ),
    ],
  );
}

/// What's printed on [template]'s page of [page] size.
PlannerPrint plannerPrint(PlannerTemplate template, Size page) {
  final (marks, labels, links) = _heading(template, page);
  final body = Rect.fromLTRB(
    _margin,
    _margin + 58,
    page.width - _margin,
    page.height - _margin,
  );
  switch (template.kind) {
    case PlannerPageKind.year:
      _year(template, body, marks, labels, links);
    case PlannerPageKind.month:
      _month(template, body, marks, labels, links);
    case PlannerPageKind.week:
      _week(template, body, marks, labels, links);
    case PlannerPageKind.day:
      _day(template, body, marks, labels, links);
  }
  return PlannerPrint(marks, labels, links);
}

/// The days of the month starting [first], in rows of weeks: null for
/// days of other months.
List<List<DateTime?>> _monthRows(PlannerTemplate template, DateTime first) {
  final next = DateTime(first.year, first.month + 1);
  final rows = <List<DateTime?>>[];
  for (
    var week = template.weekOf(first);
    week.isBefore(next);
    week = DateTime(week.year, week.month, week.day + 7)
  ) {
    rows.add([
      for (var d = 0; d < 7; d++)
        switch (DateTime(week.year, week.month, week.day + d)) {
          final day when day.month == first.month => day,
          _ => null,
        },
    ]);
  }
  return rows;
}

void _year(
  PlannerTemplate template,
  Rect body,
  List<RulingMarks> marks,
  List<PageText> labels,
  List<PlannerLink> links,
) {
  const gap = 14.0;
  final width = (body.width - gap * 2) / 3;
  final height = (body.height - gap * 3) / 4;
  final grid = <Offset>[];
  for (var m = 0; m < 12; m++) {
    final month = DateTime(template.date.year, template.date.month + m);
    final area = Rect.fromLTWH(
      body.left + (m % 3) * (width + gap),
      body.top + (m ~/ 3) * (height + gap),
      width,
      height,
    );
    links.add((area: area, kind: PlannerPageKind.month, date: month));
    marks.add(
      _box(
        Rect.fromLTWH(area.left, area.top, area.width, 20),
        _mix(template.accent, 0.82),
      ),
    );
    labels.add(
      _label(
        '${_months[month.month - 1]}'
        '${month.year != template.date.year ? ' ${month.year}' : ''}',
        area.left + 6,
        area.top + 4,
        size: 10,
        color: _headingInk(template.accent),
        width: area.width - 12,
      ),
    );
    final cell = area.width / 7;
    final order = _weekdayOrder(template);
    for (var d = 0; d < 7; d++) {
      labels.add(
        _label(
          _weekdays[order[d] - 1].substring(0, 1),
          area.left + d * cell + cell / 2 - 3,
          area.top + 25,
          size: 7,
          color: _faint,
          width: cell,
        ),
      );
    }
    final rows = _monthRows(template, month);
    final rowHeight = (area.height - 40) / 6;
    for (final (r, row) in rows.indexed) {
      for (final (d, day) in row.indexed) {
        if (day == null) continue;
        labels.add(
          _label(
            '${day.day}',
            area.left + d * cell + cell / 2 - (day.day < 10 ? 2.5 : 5),
            area.top + 38 + r * rowHeight,
            size: 7.5,
            width: cell,
          ),
        );
      }
    }
    grid.addAll(_rect(area));
  }
  marks.add(_lines(grid));
}

void _month(
  PlannerTemplate template,
  Rect body,
  List<RulingMarks> marks,
  List<PageText> labels,
  List<PlannerLink> links,
) {
  const gutter = 18.0;
  final order = _weekdayOrder(template);
  final left = body.left + gutter;
  final cell = (body.right - left) / 7;
  final header = Rect.fromLTRB(left, body.top, body.right, body.top + 18);
  marks.add(_box(header, _mix(template.accent, 0.82)));
  for (var d = 0; d < 7; d++) {
    labels.add(
      _label(
        _weekdays[order[d] - 1].substring(0, 3),
        left + d * cell + 6,
        header.top + 4,
        size: 8,
        color: _headingInk(template.accent),
        width: cell - 8,
      ),
    );
  }
  final rows = _monthRows(template, template.date);
  final top = header.bottom;
  final bottom = body.top + body.height * 0.68;
  final rowHeight = (bottom - top) / rows.length;
  final grid = <Offset>[];
  for (var r = 0; r <= rows.length; r++) {
    grid.addAll([
      Offset(left, top + r * rowHeight),
      Offset(body.right, top + r * rowHeight),
    ]);
  }
  for (var d = 0; d <= 7; d++) {
    grid.addAll([
      Offset(left + d * cell, top),
      Offset(left + d * cell, bottom),
    ]);
  }
  marks.add(_lines(grid, width: 0.8));
  for (final (r, row) in rows.indexed) {
    final y = top + r * rowHeight;
    final week = template.weekOf(row.firstWhere((day) => day != null)!);
    // The row's arrow goes to its week.
    labels.add(
      _label(
        '›',
        body.left + 4,
        y + 3,
        size: 12,
        color: _headingInk(template.accent),
      ),
    );
    links.add((
      area: Rect.fromLTWH(body.left, y, gutter, rowHeight),
      kind: PlannerPageKind.week,
      date: week,
    ));
    for (final (d, day) in row.indexed) {
      if (day == null) continue;
      final x = left + d * cell;
      labels.add(_label('${day.day}', x + 4, y + 3, size: 9, width: cell - 8));
      links.add((
        area: Rect.fromLTWH(x, y, cell, 16),
        kind: template.hasDays ? PlannerPageKind.day : PlannerPageKind.week,
        date: day,
      ));
    }
  }
  _notes(
    Rect.fromLTRB(body.left, bottom + 14, body.right, body.bottom),
    marks,
    labels,
  );
}

/// A "Notes" heading and lines to write on.
void _notes(Rect area, List<RulingMarks> marks, List<PageText> labels) {
  labels.add(_label('Notes', area.left, area.top, size: 9, color: _faint));
  marks.add(
    _lines([
      for (var y = area.top + 32; y <= area.bottom; y += 22) ...[
        Offset(area.left, y),
        Offset(area.right, y),
      ],
    ]),
  );
}

/// Where each day of a week page is: seven boxes, and one for notes.
List<Rect> weekBoxes(Rect body) {
  const gap = 12.0;
  final width = (body.width - gap) / 2;
  final height = (body.height - gap * 3) / 4;
  return [
    for (var i = 0; i < 8; i++)
      Rect.fromLTWH(
        body.left + (i ~/ 4) * (width + gap),
        body.top + (i % 4) * (height + gap),
        width,
        height,
      ),
  ];
}

Rect _body(Size page) => Rect.fromLTRB(
  _margin,
  _margin + 58,
  page.width - _margin,
  page.height - _margin,
);

void _week(
  PlannerTemplate template,
  Rect body,
  List<RulingMarks> marks,
  List<PageText> labels,
  List<PlannerLink> links,
) {
  final boxes = weekBoxes(body);
  final writing = <Offset>[];
  for (final (i, box) in boxes.indexed) {
    final heading = Rect.fromLTWH(box.left, box.top, box.width, 20);
    marks.add(_box(heading, _mix(template.accent, i == 7 ? 0.9 : 0.82)));
    if (i < 7) {
      final day = DateTime(
        template.date.year,
        template.date.month,
        template.date.day + i,
      );
      labels.add(
        _label(
          '${_weekdays[day.weekday - 1]} ${day.day}',
          box.left + 6,
          box.top + 4,
          size: 10,
          color: _headingInk(template.accent),
          width: box.width / 2,
        ),
      );
      if (template.hasDays) {
        links.add((area: heading, kind: PlannerPageKind.day, date: day));
      }
    } else {
      labels.add(
        _label('Notes', box.left + 6, box.top + 4, size: 10, color: _faint),
      );
    }
    for (var y = heading.bottom + 20; y <= box.bottom; y += 20) {
      writing.addAll([Offset(box.left, y), Offset(box.right, y)]);
    }
  }
  marks.add(_lines(writing));
}

/// The hours a day page lays out.
const plannerFirstHour = 6;
const plannerLastHour = 22;

/// A day page's schedule and its to-do list.
({Rect schedule, Rect todo, double rowHeight}) dayParts(Rect body) {
  final split = body.left + body.width * 0.55;
  final schedule = Rect.fromLTRB(
    body.left,
    body.top + 20,
    split - 8,
    body.bottom,
  );
  return (
    schedule: schedule,
    todo: Rect.fromLTRB(
      split + 8,
      body.top + 20,
      body.right,
      body.top + 20 + 24.0 * 10,
    ),
    rowHeight: schedule.height / (plannerLastHour - plannerFirstHour + 1),
  );
}

String _hour(int hour) => switch (hour) {
  0 || 24 => '12 AM',
  12 => '12 PM',
  < 12 => '$hour AM',
  _ => '${hour - 12} PM',
};

void _day(
  PlannerTemplate template,
  Rect body,
  List<RulingMarks> marks,
  List<PageText> labels,
  List<PlannerLink> links,
) {
  final (:schedule, :todo, :rowHeight) = dayParts(body);
  labels
    ..add(
      _label(
        'Schedule',
        schedule.left,
        body.top,
        size: 10,
        color: _headingInk(template.accent),
      ),
    )
    ..add(
      _label(
        'To do',
        todo.left,
        body.top,
        size: 10,
        color: _headingInk(template.accent),
      ),
    );
  final hours = <Offset>[];
  for (var h = plannerFirstHour; h <= plannerLastHour; h++) {
    final y = schedule.top + (h - plannerFirstHour) * rowHeight;
    hours.addAll([Offset(schedule.left, y), Offset(schedule.right, y)]);
    labels.add(
      _label(_hour(h), schedule.left, y + 3, size: 7.5, color: _faint),
    );
  }
  hours.addAll([
    Offset(schedule.left + 34, schedule.top),
    Offset(schedule.left + 34, schedule.bottom),
  ]);
  marks.add(_lines(hours));
  final boxes = <Offset>[];
  final rules = <Offset>[];
  for (var i = 0; i < 10; i++) {
    final y = todo.top + i * 24;
    boxes.addAll(_rect(Rect.fromLTWH(todo.left, y + 7, 10, 10)));
    rules.addAll([Offset(todo.left, y + 24), Offset(todo.right, y + 24)]);
  }
  marks
    ..add(_lines(boxes, color: Color(template.accent), width: 0.9))
    ..add(_lines(rules));
  _notes(
    Rect.fromLTRB(todo.left, todo.bottom + 18, todo.right, body.bottom),
    marks,
    labels,
  );
}

String _clock(DateTime time) {
  final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
  final minute = time.minute.toString().padLeft(2, '0');
  return '$hour:$minute ${time.hour < 12 ? 'AM' : 'PM'}';
}

/// [day]'s entries in order: all-day ones first.
List<PlanItem> _entriesOn(List<PlanItem> items, DateTime day) {
  int minutes(PlanItem item) {
    if (item.allDay) return -1;
    final start = item.startOn(day).toLocal();
    return start.hour * 60 + start.minute;
  }

  return [
    for (final item in items)
      if (item.occursOn(day)) item,
  ]..sort((a, b) => minutes(a).compareTo(minutes(b)));
}

String _entryText(PlanItem item, DateTime day, {bool time = true}) {
  final when = item.allDay || !time
      ? ''
      : '${_clock(item.startOn(day).toLocal())} ';
  return '${item.done ? '✓ ' : ''}$when${item.title}';
}

int _entryColor(PlanItem item) => item.done
    ? _faint
    : readableShade(Color(item.kind.color), const Color(0xFFFFFFFF)).toARGB32();

/// The planner's entries and study time printed on [template]'s page, which
/// change as the planner does. [focusLog] is seconds studied by day.
List<PageText> plannerEntries(
  PlannerTemplate template,
  Size page,
  List<PlanItem> items,
  Map<String, int> focusLog,
) {
  final body = _body(page);
  final labels = <PageText>[];
  final stats = StudyStats(focusLog);
  String? studied(DateTime day) {
    final seconds = stats.secondsOn(day);
    if (seconds < 60) return null;
    final minutes = seconds ~/ 60;
    return minutes < 60
        ? '$minutes min studied'
        : '${minutes ~/ 60} h ${minutes % 60} min studied';
  }

  switch (template.kind) {
    case PlannerPageKind.year:
      break;
    case PlannerPageKind.month:
      const gutter = 18.0;
      final left = body.left + gutter;
      final cell = (body.right - left) / 7;
      final rows = _monthRows(template, template.date);
      final top = body.top + 18;
      final bottom = body.top + body.height * 0.68;
      final rowHeight = (bottom - top) / rows.length;
      final most = ((rowHeight - 18) / 9).floor().clamp(1, 6);
      for (final (r, row) in rows.indexed) {
        for (final (d, day) in row.indexed) {
          if (day == null) continue;
          final x = left + d * cell + 3;
          var y = top + r * rowHeight + 16;
          final entries = _entriesOn(items, day);
          for (final (i, item) in entries.indexed) {
            if (i == most - 1 && entries.length > most) {
              labels.add(
                _label(
                  '+${entries.length - i} more',
                  x,
                  y,
                  size: 6.5,
                  color: _faint,
                  width: cell - 6,
                ),
              );
              break;
            }
            labels.add(
              _label(
                _fit(_entryText(item, day, time: false), cell - 6, 6.5),
                x,
                y,
                size: 6.5,
                color: _entryColor(item),
                width: cell - 6,
              ),
            );
            y += 9;
          }
          if (studied(day) case final time?) {
            labels.add(
              _label(
                _fit(time.replaceFirst(' studied', ''), cell / 2, 6),
                x + cell / 2 - 2,
                top + r * rowHeight + 4,
                size: 6,
                color: _faint,
                width: cell / 2 - 4,
              ),
            );
          }
        }
      }
    case PlannerPageKind.week:
      final boxes = weekBoxes(body);
      for (var i = 0; i < 7; i++) {
        final box = boxes[i];
        final day = DateTime(
          template.date.year,
          template.date.month,
          template.date.day + i,
        );
        if (studied(day) case final time?) {
          labels.add(
            _label(
              time,
              box.left + box.width / 2,
              box.top + 6,
              size: 7,
              color: _headingInk(template.accent),
              width: box.width / 2 - 6,
            ),
          );
        }
        var y = box.top + 26;
        for (final item in _entriesOn(items, day)) {
          if (y + 9 > box.bottom) break;
          labels.add(
            _label(
              _fit(_entryText(item, day), box.width - 8, 8),
              box.left + 4,
              y,
              size: 8,
              color: _entryColor(item),
              width: box.width - 8,
            ),
          );
          y += 20;
        }
      }
    case PlannerPageKind.day:
      final day = template.date;
      final (:schedule, :todo, :rowHeight) = dayParts(body);
      if (studied(day) case final time?) {
        labels.add(
          _label(
            time,
            schedule.right - 120,
            body.top,
            size: 8,
            color: _headingInk(template.accent),
            width: 120,
          ),
        );
      }
      var row = 0;
      final used = <int, int>{};
      for (final item in _entriesOn(items, day)) {
        final start = item.startOn(day).toLocal();
        final timed =
            !item.allDay &&
            start.hour >= plannerFirstHour &&
            start.hour <= plannerLastHour &&
            !item.kind.canBeDone;
        if (timed) {
          final slot = start.hour;
          final shift = used[slot] = (used[slot] ?? -1) + 1;
          final y =
              schedule.top +
              (slot - plannerFirstHour) * rowHeight +
              3 +
              shift * 10;
          if (y + 9 >
              schedule.top + (slot - plannerFirstHour + 1) * rowHeight) {
            continue;
          }
          labels.add(
            _label(
              _fit(_entryText(item, day), schedule.width - 40, 8),
              schedule.left + 38,
              y,
              size: 8,
              color: _entryColor(item),
              width: schedule.width - 40,
            ),
          );
        } else if (row < 10) {
          labels.add(
            _label(
              _fit(_entryText(item, day), todo.width - 18, 8),
              todo.left + 16,
              todo.top + row * 24 + 7,
              size: 8,
              color: _entryColor(item),
              width: todo.width - 18,
            ),
          );
          row++;
        }
      }
  }
  return labels;
}

/// Where a tap at [point] on [template]'s page goes, if anywhere.
PlannerLink? plannerLinkAt(PlannerTemplate template, Size page, Offset point) {
  for (final link in plannerPrint(template, page).links.reversed) {
    if (link.area.contains(point)) return link;
  }
  return null;
}

/// The marks [paper]'s planner template adds, for the paper's own lines.
List<RulingMarks> plannerMarks(PagePaper paper, Size page) =>
    switch (paper.template) {
      final template? => plannerPrint(template, page).marks,
      null => const [],
    };
