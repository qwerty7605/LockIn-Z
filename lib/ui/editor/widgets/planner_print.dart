import 'dart:math' as math;
import 'dart:ui';

import '../../../domain/models/days_off.dart';
import '../../../domain/models/outside_text.dart';
import '../../../domain/models/page_paper.dart';
import '../../../domain/models/page_text.dart';
import '../../../domain/models/plan_days.dart';
import '../../../domain/models/plan_item.dart';
import '../../../domain/models/study_stats.dart';
import '../../../domain/models/subject.dart';
import '../../core/readable_color.dart';
import 'paper_ruling.dart';

/// Where a tap on a planner page goes: the page of [kind] that covers
/// [date], or, with [paper], a new page on that paper: at the end of the
/// notes section, or for [PlannerPageKind.dayNotes], after [date]'s page.
/// With [add], it adds a planner entry instead, on [date]. With
/// [section], the page is in the section of the user's tab of that ID.
class PlannerLink {
  const PlannerLink({
    required this.area,
    required this.kind,
    required this.date,
    this.paper,
    this.add,
    this.section,
  });

  final Rect area;
  final PlannerPageKind kind;
  final DateTime date;
  final PaperStyle? paper;
  final PlannerAdd? add;
  final String? section;
}

/// What a link that adds a planner entry adds.
enum PlannerAdd {
  /// Anything, starting at the hour of the link's date.
  atHour,

  /// A to-do, on the link's date.
  todo,
}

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
  if (template.undated) {
    return switch (template.kind) {
      PlannerPageKind.year => 'Year at a glance',
      PlannerPageKind.month => _months[date.month - 1],
      PlannerPageKind.week => 'Week of ________',
      PlannerPageKind.day => 'Date ________',
      _ => template.tab?.name ?? _sectionTitle(template.kind),
    };
  }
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
    PlannerPageKind.dayNotes =>
      'Notes, ${_weekdays[date.weekday - 1]}, ${_shortDate(date)}',
    _ => template.tab?.name ?? _sectionTitle(template.kind),
  };
}

String _sectionTitle(PlannerPageKind kind) => switch (kind) {
  PlannerPageKind.todo => 'To-do list',
  PlannerPageKind.stickers => 'My stickers',
  PlannerPageKind.notes || PlannerPageKind.dayNotes => 'Notes',
  _ => '',
};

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
  return most < 2 ? '' : '${firstPart(text, most - 1).trimRight()}…';
}

/// The planner's color, deep enough for headings to read on its light
/// tint and on white.
int _headingInk(int accent) => _inkOn(_mix(accent, 0.82), accent);

/// [color], as deep as it takes to read on [paper].
int _inkOn(Color paper, int color) =>
    // A little over 4.5:1, so rounding can't take it under.
    readableShade(Color(color), paper, ratio: 4.7).toARGB32();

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

/// The page above [template]'s, which its heading goes to.
PlannerLink? _upLink(PlannerTemplate template, Rect area) {
  final up = switch (template.kind) {
    PlannerPageKind.month => PlannerPageKind.year,
    PlannerPageKind.week => PlannerPageKind.month,
    PlannerPageKind.day => PlannerPageKind.week,
    PlannerPageKind.dayNotes => PlannerPageKind.day,
    _ => null,
  };
  if (up == null) return null;
  return PlannerLink(
    area: area,
    kind: up,
    // A week belongs to the month most of its days are in; an undated
    // one to the month it was made for.
    date: up == PlannerPageKind.month && !template.undated
        ? DateTime(
            template.date.year,
            template.date.month,
            template.date.day + 3,
          )
        : template.date,
  );
}

/// The heading band at the top, which goes to the page above when tapped.
void _heading(
  PlannerTemplate template,
  Rect area,
  List<RulingMarks> marks,
  List<PageText> labels,
  List<PlannerLink> links,
) {
  if (template.binder) {
    if (template.kind == PlannerPageKind.paper) return;
    final band = Rect.fromLTWH(area.left, area.top, area.width, 30);
    // The right of a split year, month or week carries on from the left,
    // so it has no title. A day is a whole page, wherever it is.
    final carriesOn =
        template.side == PlannerSide.right &&
        template.kind.isDated &&
        template.kind != PlannerPageKind.day;
    if (!carriesOn) {
      labels.add(
        _label(
          plannerTitle(template).toUpperCase(),
          band.left,
          band.top + 4,
          size: 15,
          color: _headingInk(template.accent),
          width: band.width,
        ),
      );
    }
    marks.add(
      _lines([
        Offset(band.left, band.bottom),
        Offset(band.right, band.bottom),
      ], color: _mix(template.accent, 0.6)),
    );
    if (_upLink(template, band) case final link?) links.add(link);
    return;
  }
  final band = Rect.fromLTWH(area.left, area.top, area.width, 46);
  marks.add(_box(band, Color(template.accent)));
  labels.add(
    _label(
      plannerTitle(template),
      band.left + 16,
      band.top + 11,
      size: 18,
      color: textOn(Color(template.accent)).toARGB32(),
      width: band.width - 32,
    ),
  );
  if (_upLink(template, band) case final link?) links.add(link);
}

/// Where the heading and body go on [template]'s page.
Rect _area(PlannerTemplate template, Size page) => template.binder
    ? _binderParts(template, page).content
    : Rect.fromLTRB(
        _margin,
        _margin,
        page.width - _margin,
        page.height - _margin,
      );

/// The part under the heading.
Rect _bodyOf(PlannerTemplate template, Size page) {
  final area = _area(template, page);
  return Rect.fromLTRB(
    area.left,
    area.top + (template.binder ? 40 : 58),
    area.right,
    area.bottom,
  );
}

/// What's printed on [template]'s page of [page] size.
PlannerPrint plannerPrint(PlannerTemplate template, Size page) {
  final marks = <RulingMarks>[];
  final labels = <PageText>[];
  final links = <PlannerLink>[];
  if (template.binder) _binder(template, page, marks, labels, links);
  _heading(template, _area(template, page), marks, labels, links);
  final body = _bodyOf(template, page);
  switch (template.kind) {
    case PlannerPageKind.year:
      _year(template, body, marks, labels, links);
    case PlannerPageKind.month:
      _month(template, body, marks, labels, links);
    case PlannerPageKind.week:
      _week(template, body, marks, labels, links);
    case PlannerPageKind.day:
      _day(template, body, marks, labels, links);
    case PlannerPageKind.todo:
      _todo(template, body, marks);
    case PlannerPageKind.notes:
      _notesSection(template, page, body, marks, labels, links);
    case PlannerPageKind.dayNotes:
      _addNotesLink(template, Offset(body.right, body.top), labels, links);
    case PlannerPageKind.stickers:
    case PlannerPageKind.paper:
      break;
  }
  return PlannerPrint(marks, labels, links);
}

// A binder planner's cover, rings and tabs.

/// The space for tabs beside the cover, and above it on a page alone.
const _tabStrip = 30.0;
const _topStrip = 24.0;

/// The cover's width around the paper, and down the spine.
const _band = 14.0;
const _spine = 30.0;

const _stripColor = Color(0xFFF3F1F5);
const _ringColor = Color(0xFFB4B1BD);
const _ringShine = Color(0xFFE8E6EE);

/// A binder page's parts: the cover, the paper inside it, where the
/// printing goes, and whether the spine is on the left.
({Rect cover, Rect paper, Rect content, bool spineLeft}) _binderParts(
  PlannerTemplate template,
  Size page,
) {
  final cover = switch (template.side) {
    PlannerSide.single => Rect.fromLTRB(
      0,
      _topStrip,
      page.width - _tabStrip,
      page.height,
    ),
    PlannerSide.left => Rect.fromLTRB(_tabStrip, 0, page.width, page.height),
    PlannerSide.right => Rect.fromLTRB(
      0,
      0,
      page.width - _tabStrip,
      page.height,
    ),
  };
  final spineLeft = template.side != PlannerSide.left;
  final paper = Rect.fromLTRB(
    cover.left + (spineLeft ? _spine : _band),
    cover.top + _band,
    cover.right - (spineLeft ? _band : _spine),
    cover.bottom - _band,
  );
  return (
    cover: cover,
    paper: paper,
    // Room for the rings on the spine's side.
    content: Rect.fromLTRB(
      paper.left + (spineLeft ? 24 : 16),
      paper.top + 16,
      paper.right - (spineLeft ? 16 : 24),
      paper.bottom - 14,
    ),
    spineLeft: spineLeft,
  );
}

/// The cover's color.
Color _coverColor(PlannerTemplate template) =>
    template.rainbow ? const Color(0xFFE6D3DB) : _mix(template.accent, 0.55);

/// A month tab's color, deeper for the month the page is in.
Color _monthTabColor(PlannerTemplate template, DateTime month, bool here) {
  final color = template.rainbow
      ? Color(PlannerTemplate.rainbowMonths[month.month - 1])
      : _mix(template.accent, 0.78);
  return here ? Color.lerp(color, const Color(0xFF000000), 0.14)! : color;
}

/// The month the page is in, for its tab to stand out.
DateTime? _monthOf(PlannerTemplate template) => switch (template.kind) {
  PlannerPageKind.month ||
  PlannerPageKind.day ||
  PlannerPageKind.dayNotes => template.date,
  PlannerPageKind.week =>
    template.undated
        ? template.date
        : DateTime(
            template.date.year,
            template.date.month,
            template.date.day + 3,
          ),
  _ => null,
};

void _binder(
  PlannerTemplate template,
  Size page,
  List<RulingMarks> marks,
  List<PageText> labels,
  List<PlannerLink> links,
) {
  final (:cover, :paper, content: _, :spineLeft) = _binderParts(template, page);
  // What's around the cover, so the paper's lines don't show there.
  final whole = Offset.zero & page;
  for (final strip in [
    Rect.fromLTRB(whole.left, whole.top, whole.right, cover.top),
    Rect.fromLTRB(whole.left, cover.top, cover.left, whole.bottom),
    Rect.fromLTRB(cover.right, cover.top, whole.right, whole.bottom),
  ]) {
    if (strip.width > 0 && strip.height > 0) {
      marks.add(_box(strip, _stripColor));
    }
  }
  // The cover, as four bands around the paper.
  final color = _coverColor(template);
  for (final band in [
    Rect.fromLTRB(cover.left, cover.top, cover.right, paper.top),
    Rect.fromLTRB(cover.left, paper.bottom, cover.right, cover.bottom),
    Rect.fromLTRB(cover.left, paper.top, paper.left, paper.bottom),
    Rect.fromLTRB(paper.right, paper.top, cover.right, paper.bottom),
  ]) {
    marks.add(_box(band, color));
  }
  // Stitches round the cover's edge, and a fine line round the paper.
  marks
    ..add(
      _lines(
        _dashes(cover.deflate(5)),
        color: Color.lerp(color, const Color(0xFFFFFFFF), 0.6),
        width: 0.9,
      ),
    )
    ..add(
      _lines(
        _rect(paper),
        color: Color.lerp(color, const Color(0xFF000000), 0.15),
        width: 0.8,
      ),
    );
  // Rings down the spine.
  final spineX = spineLeft ? paper.left : paper.right;
  // Out to the page's edge, to meet the other page's rings in a spread.
  final out = spineLeft ? -(_spine - 1) : _spine - 1;
  final ring = <Offset>[];
  final ends = <Offset>[];
  final shine = <Offset>[];
  const count = 7;
  for (var i = 0; i < count; i++) {
    final y = paper.top + paper.height * (i + 0.5) / count;
    final a = Offset(spineX + out, y);
    final b = Offset(spineX - out * 0.55, y);
    ring.addAll([a, b]);
    ends.addAll([a, b]);
    shine.addAll([
      Offset(math.min(a.dx, b.dx) + 2, y - 1.3),
      Offset(math.max(a.dx, b.dx) - 2, y - 1.3),
    ]);
  }
  marks
    ..add(RulingMarks.lines(ring, color: _ringColor, width: 7))
    ..add(RulingMarks.dots(ends, color: _ringColor, width: 7))
    ..add(RulingMarks.lines(shine, color: _ringShine, width: 1.4));

  final here = _monthOf(template);
  // Month tabs down the outer edge of a page alone or on the right.
  if (template.side != PlannerSide.left) {
    final months = template.months;
    final height = paper.height / months.length;
    for (final (i, month) in months.indexed) {
      final tab = Rect.fromLTRB(
        cover.right - 2,
        paper.top + i * height + 1,
        page.width - 3,
        paper.top + (i + 1) * height - 1,
      );
      final isHere =
          here != null && here.year == month.year && here.month == month.month;
      marks.add(_box(tab, _monthTabColor(template, month, isHere)));
      labels.add(
        _label(
          _months[month.month - 1].substring(0, 3).toUpperCase(),
          tab.center.dx - 7.5,
          tab.center.dy - 4.5,
          size: 7,
          width: tab.width,
        ),
      );
      links.add(
        PlannerLink(area: tab, kind: PlannerPageKind.month, date: month),
      );
    }
  }
  // Tabs to the year and the sections: across the top of a page alone,
  // down the outer edge of the left of a spread.
  if (template.side == PlannerSide.right) return;
  // The planner's own, then the user's.
  final sections = [
    ('Year', PlannerPageKind.year, null),
    ('To-do', PlannerPageKind.todo, null),
    ('Stickers', PlannerPageKind.stickers, null),
    ('Notes', PlannerPageKind.notes, null),
    for (final tab in template.tabs) (tab.name, PlannerPageKind.notes, tab),
  ];
  for (final (i, (name, kind, tab)) in sections.indexed) {
    final Rect area;
    if (template.side == PlannerSide.single) {
      const width = 50.0;
      final right = cover.right - 16 - (sections.length - 1 - i) * (width + 3);
      area = Rect.fromLTRB(right - width, 3, right, cover.top + 2);
    } else {
      const height = 54.0;
      final top = paper.top + 8 + i * (height + 3);
      area = Rect.fromLTRB(3, top, cover.left + 2, top + height);
    }
    // A section's added pages are in it too.
    final isHere =
        (template.kind == kind ||
            kind == PlannerPageKind.notes &&
                template.kind == PlannerPageKind.paper) &&
        template.section == tab?.id;
    final tint = tab != null
        ? _mix(tab.color, 0.72)
        : template.rainbow
        ? Color(PlannerTemplate.rainbowDays[(i * 2) % 7])
        : _mix(template.accent, 0.85);
    marks.add(
      _box(
        area,
        isHere ? Color.lerp(tint, const Color(0xFF000000), 0.14)! : tint,
      ),
    );
    const size = 6.5;
    // The user's names are cut short to fit; the planner's own fit.
    final shown = tab == null ? name : _fit(name, area.width - 4, size);
    labels.add(
      _label(
        shown,
        area.center.dx - shown.length * size * 0.27,
        area.center.dy - size * 0.65,
        size: size,
        width: area.width,
      ),
    );
    links.add(
      PlannerLink(
        area: area,
        kind: kind,
        date: template.start,
        section: tab?.id,
      ),
    );
  }
}

/// [rect]'s outline as short dashes.
List<Offset> _dashes(Rect rect) {
  const dash = 4.0;
  const gap = 3.0;
  final points = <Offset>[];
  void side(Offset from, Offset to) {
    final length = (to - from).distance;
    final way = (to - from) / length;
    for (var at = 0.0; at < length; at += dash + gap) {
      points.addAll([
        from + way * at,
        from + way * math.min(at + dash, length),
      ]);
    }
  }

  side(rect.topLeft, rect.topRight);
  side(rect.topRight, rect.bottomRight);
  side(rect.bottomRight, rect.bottomLeft);
  side(rect.bottomLeft, rect.topLeft);
  return points;
}

/// The days of the month starting [first], in rows of weeks: null for
/// days of other months. An undated planner's month has six rows of
/// unnumbered days, all null.
List<List<DateTime?>> _monthRows(PlannerTemplate template, DateTime first) {
  if (template.undated) {
    return [for (var r = 0; r < 6; r++) List<DateTime?>.filled(7, null)];
  }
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

/// The soft color of the day [d] places into the planner's week, in a
/// rainbow planner.
Color _dayTint(PlannerTemplate template, int d) =>
    Color(PlannerTemplate.rainbowDays[_weekdayOrder(template)[d] - 1]);

/// What's behind the entries of the day [d] places into the week, on
/// [template]'s month or week page: white, or the day's color in a rainbow
/// planner, lighter on week pages, which have more to write on.
Color _dayPaper(PlannerTemplate template, int d) {
  const white = Color(0xFFFFFFFF);
  if (!template.rainbow) return white;
  final tint = _dayTint(template, d);
  return template.kind == PlannerPageKind.week
      ? Color.lerp(tint, white, 0.5)!
      : tint;
}

/// A heading's fill: a day's or month's color in a rainbow planner, a
/// tint of the planner's color otherwise.
Color _headingFill(PlannerTemplate template, Color? rainbow) =>
    template.rainbow && rainbow != null
    ? Color.lerp(rainbow, const Color(0xFF000000), 0.06)!
    : _mix(template.accent, 0.82);

void _year(
  PlannerTemplate template,
  Rect body,
  List<RulingMarks> marks,
  List<PageText> labels,
  List<PlannerLink> links,
) {
  const gap = 14.0;
  // A spread splits the year in halves.
  final (first, count, columns) = switch (template.side) {
    PlannerSide.single => (0, 12, 3),
    PlannerSide.left => (0, 6, 2),
    PlannerSide.right => (6, 6, 2),
  };
  final rows = count ~/ columns;
  final width = (body.width - gap * (columns - 1)) / columns;
  final height = (body.height - gap * (rows - 1)) / rows;
  final grid = <Offset>[];
  final cells = <Offset>[];
  for (var i = 0; i < count; i++) {
    final month = DateTime(template.date.year, template.date.month + first + i);
    final area = Rect.fromLTWH(
      body.left + (i % columns) * (width + gap),
      body.top + (i ~/ columns) * (height + gap),
      width,
      height,
    );
    links.add(
      PlannerLink(area: area, kind: PlannerPageKind.month, date: month),
    );
    final rainbow = Color(PlannerTemplate.rainbowMonths[month.month - 1]);
    if (template.rainbow) {
      marks.add(
        _box(
          Rect.fromLTRB(area.left, area.top + 20, area.right, area.bottom),
          Color.lerp(rainbow, const Color(0xFFFFFFFF), 0.55)!,
        ),
      );
    }
    marks.add(
      _box(
        Rect.fromLTWH(area.left, area.top, area.width, 20),
        _headingFill(template, rainbow),
      ),
    );
    final otherYear = month.year != template.date.year && !template.undated;
    labels.add(
      _label(
        '${_months[month.month - 1]}${otherYear ? ' ${month.year}' : ''}',
        area.left + 6,
        area.top + 4,
        size: 10,
        color: template.rainbow ? _ink : _headingInk(template.accent),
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
    // A row for each week the month has, filling its box. An undated
    // month doesn't know its weeks, so it has room for six.
    final weeks = _monthRows(template, month);
    final rowHeight = (area.height - 40) / weeks.length;
    if (template.undated) {
      // Boxes to write the days in.
      for (var r = 0; r <= weeks.length; r++) {
        final y = area.top + 36 + r * rowHeight;
        cells.addAll([Offset(area.left, y), Offset(area.right, y)]);
      }
      for (var d = 1; d < 7; d++) {
        cells.addAll([
          Offset(area.left + d * cell, area.top + 36),
          Offset(
            area.left + d * cell,
            area.top + 36 + weeks.length * rowHeight,
          ),
        ]);
      }
    } else {
      const size = 7.5;
      for (final (r, row) in weeks.indexed) {
        final top = area.top + 36 + r * rowHeight;
        // In the middle of its row.
        final y = top + (rowHeight - size * 1.3) / 2;
        for (final (d, day) in row.indexed) {
          if (day == null) continue;
          // Its day, over the month the rest of the box goes to.
          links.add(
            PlannerLink(
              area: Rect.fromLTWH(area.left + d * cell, top, cell, rowHeight),
              kind: PlannerPageKind.day,
              date: day,
            ),
          );
          labels.add(
            _label(
              '${day.day}',
              area.left + d * cell + cell / 2 - (day.day < 10 ? 2.5 : 5),
              y,
              size: size,
              width: cell,
            ),
          );
        }
      }
    }
    grid.addAll(_rect(area));
  }
  marks
    ..add(_lines(cells, width: 0.4))
    ..add(_lines(grid));
}

/// Where a month page's parts are: a column per day it shows, each with
/// its place in the week; the rows' top and bottom; the arrows to the
/// weeks; and a place for notes.
({
  List<(int, Rect)> columns,
  double top,
  double bottom,
  Rect? arrows,
  Rect? notes,
})
_monthLayout(PlannerTemplate template, Rect body) {
  const gutter = 18.0;
  const header = 18.0;
  List<(int, Rect)> columns(List<int> days, double left, double bottom) {
    final cell = (body.right - left) / days.length;
    return [
      for (final (i, d) in days.indexed)
        (
          d,
          Rect.fromLTRB(
            left + i * cell,
            body.top,
            left + (i + 1) * cell,
            bottom,
          ),
        ),
    ];
  }

  switch (template.side) {
    case PlannerSide.single:
      final bottom = body.top + body.height * 0.68;
      return (
        columns: columns(
          const [0, 1, 2, 3, 4, 5, 6],
          body.left + gutter,
          bottom,
        ),
        top: body.top + header,
        bottom: bottom,
        arrows: Rect.fromLTRB(
          body.left,
          body.top + header,
          body.left + gutter,
          bottom,
        ),
        notes: Rect.fromLTRB(body.left, bottom + 14, body.right, body.bottom),
      );
    case PlannerSide.left:
      final notesRight = body.left + body.width * 0.27;
      return (
        columns: columns(const [0, 1, 2], notesRight + 8 + gutter, body.bottom),
        top: body.top + header,
        bottom: body.bottom,
        arrows: Rect.fromLTRB(
          notesRight + 8,
          body.top + header,
          notesRight + 8 + gutter,
          body.bottom,
        ),
        notes: Rect.fromLTRB(body.left, body.top, notesRight, body.bottom),
      );
    case PlannerSide.right:
      return (
        columns: columns(const [3, 4, 5, 6], body.left, body.bottom),
        top: body.top + header,
        bottom: body.bottom,
        arrows: null,
        notes: null,
      );
  }
}

/// The week the month's row [r] goes to.
DateTime _rowWeek(PlannerTemplate template, List<DateTime?> row, int r) =>
    template.undated
    ? DateTime(template.date.year, template.date.month, 1 + math.min(r, 4) * 7)
    : template.weekOf(row.firstWhere((day) => day != null)!);

void _month(
  PlannerTemplate template,
  Rect body,
  List<RulingMarks> marks,
  List<PageText> labels,
  List<PlannerLink> links,
) {
  final order = _weekdayOrder(template);
  final (:columns, :top, :bottom, :arrows, :notes) = _monthLayout(
    template,
    body,
  );
  final rows = _monthRows(template, template.date);
  final rowHeight = (bottom - top) / rows.length;
  final left = columns.first.$2.left;
  final right = columns.last.$2.right;
  for (final (d, column) in columns) {
    final tint = _dayTint(template, d);
    if (template.rainbow) {
      marks.add(
        _box(Rect.fromLTRB(column.left, top, column.right, bottom), tint),
      );
    }
    marks.add(
      _box(
        Rect.fromLTRB(column.left, column.top, column.right, top),
        _headingFill(template, tint),
      ),
    );
    labels.add(
      _label(
        template.binder
            ? _weekdays[order[d] - 1].toUpperCase()
            : _weekdays[order[d] - 1].substring(0, 3),
        column.left + 6,
        column.top + 4,
        size: template.binder ? 7 : 8,
        color: template.rainbow ? _ink : _headingInk(template.accent),
        width: column.width - 8,
      ),
    );
  }
  final grid = <Offset>[];
  for (var r = 0; r <= rows.length; r++) {
    grid.addAll([
      Offset(left, top + r * rowHeight),
      Offset(right, top + r * rowHeight),
    ]);
  }
  for (final (_, column) in columns) {
    grid.addAll([Offset(column.left, top), Offset(column.left, bottom)]);
  }
  grid.addAll([Offset(right, top), Offset(right, bottom)]);
  marks.add(_lines(grid, width: 0.8));
  final bubbles = <Offset>[];
  for (final (r, row) in rows.indexed) {
    final y = top + r * rowHeight;
    if (arrows != null) {
      // The row's arrow goes to its week.
      labels.add(
        _label(
          '›',
          arrows.left + 4,
          y + 3,
          size: 12,
          color: _headingInk(template.accent),
        ),
      );
      links.add(
        PlannerLink(
          area: Rect.fromLTWH(arrows.left, y, arrows.width, rowHeight),
          kind: PlannerPageKind.week,
          date: _rowWeek(template, row, r),
        ),
      );
    }
    for (final (d, column) in columns) {
      final x = column.left;
      if (template.undated) {
        // A spot to write the day's number.
        bubbles.add(Offset(x + 9, y + 9));
        continue;
      }
      final day = row[d];
      if (day == null) continue;
      labels.add(
        _label('${day.day}', x + 4, y + 3, size: 9, width: column.width - 8),
      );
      links.add(
        PlannerLink(
          area: Rect.fromLTWH(x, y, column.width, 16),
          kind: PlannerPageKind.day,
          date: day,
        ),
      );
    }
  }
  if (bubbles.isNotEmpty) {
    marks
      ..add(
        RulingMarks.dots(
          bubbles,
          color: _mix(template.accent, 0.55),
          width: 13,
        ),
      )
      ..add(
        RulingMarks.dots(bubbles, color: const Color(0xFFFFFFFF), width: 11),
      );
  }
  if (notes == null) return;
  if (template.side == PlannerSide.single) {
    _notes(notes, marks, labels);
    return;
  }
  // Down the left of a spread, as the month's notes column.
  marks.add(
    _box(
      Rect.fromLTRB(notes.left, notes.top, notes.right, top),
      _mix(template.accent, 0.9),
    ),
  );
  labels.add(
    _label('NOTES', notes.left + 6, notes.top + 4, size: 7, color: _faint),
  );
  marks.add(
    _lines([
      for (var y = top + 20; y <= notes.bottom; y += 20) ...[
        Offset(notes.left, y),
        Offset(notes.right, y),
      ],
    ]),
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

/// The boxes of [template]'s week page, each with which it is: a day from
/// 0, or 7 for notes. A spread puts the first three days and the notes on
/// the left, and the last four days on the right, one under the other.
List<(int, Rect)> _weekBoxesOf(PlannerTemplate template, Rect body) {
  if (template.side == PlannerSide.single) {
    return weekBoxes(body).indexed.toList();
  }
  const gap = 12.0;
  final height = (body.height - gap * 3) / 4;
  final which = template.side == PlannerSide.left
      ? const [0, 1, 2, 7]
      : const [3, 4, 5, 6];
  return [
    for (final (i, box) in which.indexed)
      (
        box,
        Rect.fromLTWH(
          body.left,
          body.top + i * (height + gap),
          body.width,
          height,
        ),
      ),
  ];
}

void _week(
  PlannerTemplate template,
  Rect body,
  List<RulingMarks> marks,
  List<PageText> labels,
  List<PlannerLink> links,
) {
  final writing = <Offset>[];
  for (final (i, box) in _weekBoxesOf(template, body)) {
    final heading = Rect.fromLTWH(box.left, box.top, box.width, 20);
    final tint = i < 7 ? _dayTint(template, i) : null;
    marks.add(
      _box(
        heading,
        i == 7 ? _mix(template.accent, 0.9) : _headingFill(template, tint),
      ),
    );
    if (template.rainbow && tint != null) {
      marks.add(
        _box(
          Rect.fromLTRB(box.left, heading.bottom, box.right, box.bottom),
          _dayPaper(template, i),
        ),
      );
    }
    if (i < 7) {
      final day = DateTime(
        template.date.year,
        template.date.month,
        template.date.day + i,
      );
      labels.add(
        _label(
          template.undated
              ? _weekdays[_weekdayOrder(template)[i] - 1]
              : '${_weekdays[day.weekday - 1]} ${day.day}',
          box.left + 6,
          box.top + 4,
          size: 10,
          color: template.rainbow ? _ink : _headingInk(template.accent),
          width: box.width / 2,
        ),
      );
      if (!template.undated) {
        links.add(
          PlannerLink(area: heading, kind: PlannerPageKind.day, date: day),
        );
      }
    } else {
      labels.add(
        _label('Notes', box.left + 6, box.top + 4, size: 10, color: _faint),
      );
    }
    for (var y = heading.bottom + 20; y <= box.bottom; y += 20) {
      writing.addAll([Offset(box.left, y), Offset(box.right, y)]);
    }
    if (template.binder) writing.addAll(_rect(box));
  }
  marks.add(_lines(writing));
}

/// Where the parts of a day page are, in page points. A part's heading
/// sits [dayHeading] points above its area.
class DayPageParts {
  const DayPageParts({
    this.schedule,
    this.rowHeight = 0,
    this.stack,
    this.top3,
    this.todo,
    this.todoRows = 0,
    this.notes,
    this.trackers = const {},
    required this.notesLink,
  });

  /// The schedule: a row [rowHeight] tall for each of the day's hours.
  final Rect? schedule;
  final double rowHeight;

  /// The column beside the schedule, or in its place, with the top 3, the
  /// to-do list and the notes, from their headings down.
  final Rect? stack;

  /// Three numbered lines for the day's three most important things.
  final Rect? top3;

  /// The to-do list: [todoRows] rows [dayRow] tall, each with a box.
  final Rect? todo;
  final int todoRows;

  /// The notes, from their heading down.
  final Rect? notes;

  /// Water, mood and sleep, side by side at the foot of the page, each
  /// from its heading down.
  final Map<DayPart, Rect> trackers;

  /// Where "+ Notes page" ends, at its top right.
  final Offset notesLink;
}

/// How far a part's heading is above it, and how tall a to-do's row is.
const dayHeading = 20.0;
const dayRow = 24.0;

/// How tall the water, mood and sleep parts are, heading and all.
const _trackerHeight = 40.0;

/// Where the parts [template]'s day pages have go in [body]: the schedule
/// on the left, the rest beside it, and water, mood and sleep across the
/// foot.
DayPageParts dayParts(PlannerTemplate template, Rect body) {
  const gap = 18.0;
  final layout = template.day;
  var bottom = body.bottom;
  final trackers = <DayPart, Rect>{};
  final feet = [
    for (final part in DayPart.trackers)
      if (layout.has(part)) part,
  ];
  if (feet.isNotEmpty) {
    const weights = {DayPart.water: 1.0, DayPart.mood: 0.8, DayPart.sleep: 1.6};
    const space = 16.0;
    final total = feet.fold(0.0, (sum, part) => sum + weights[part]!);
    final width = body.width - space * (feet.length - 1);
    var x = body.left;
    for (final part in feet) {
      final w = width * weights[part]! / total;
      trackers[part] = Rect.fromLTWH(
        x,
        body.bottom - _trackerHeight,
        w,
        _trackerHeight,
      );
      x += w + space;
    }
    bottom = body.bottom - _trackerHeight - gap;
  }
  final beside =
      layout.has(DayPart.top3) ||
      layout.has(DayPart.todo) ||
      layout.has(DayPart.notes);
  Rect? schedule;
  Rect? stack;
  if (layout.has(DayPart.schedule)) {
    final right = beside ? body.left + body.width * 0.55 - 8 : body.right;
    schedule = Rect.fromLTRB(body.left, body.top + dayHeading, right, bottom);
    if (beside) stack = Rect.fromLTRB(right + 16, body.top, body.right, bottom);
  } else if (beside) {
    stack = Rect.fromLTRB(body.left, body.top, body.right, bottom);
  }
  Rect? top3;
  Rect? todo;
  var todoRows = 0;
  Rect? notes;
  // With only a schedule, "+ Notes page" goes at the right of its heading.
  var notesLink = Offset(schedule?.right ?? body.right, body.top);
  if (stack != null) {
    var y = stack.top;
    if (layout.has(DayPart.top3)) {
      top3 = Rect.fromLTWH(stack.left, y + dayHeading, stack.width, 3 * dayRow);
      y = top3.bottom + gap;
    }
    if (layout.has(DayPart.todo)) {
      // Up to ten rows, leaving the notes three lines, or room for "+ Notes
      // page".
      final after = layout.has(DayPart.notes) ? gap + 32 + 2 * 22 : gap + 16;
      final room = stack.bottom - y - dayHeading - after;
      todoRows = (room / dayRow).floor().clamp(1, 10);
      todo = Rect.fromLTWH(
        stack.left,
        y + dayHeading,
        stack.width,
        todoRows * dayRow,
      );
      y = todo.bottom + gap;
    }
    if (layout.has(DayPart.notes) && stack.bottom - y >= 32 + 22) {
      notes = Rect.fromLTRB(stack.left, y, stack.right, stack.bottom);
    }
    notesLink = Offset(stack.right, y);
  }
  return DayPageParts(
    schedule: schedule,
    rowHeight: schedule == null ? 0 : schedule.height / layout.hours.length,
    stack: stack,
    top3: top3,
    todo: todo,
    todoRows: todoRows,
    notes: notes,
    trackers: trackers,
    notesLink: notesLink,
  );
}

/// [hour] as a day page's schedule shows it.
String _hour(int hour, {required bool clock24}) => clock24
    ? '${hour.toString().padLeft(2, '0')}:00'
    : switch (hour) {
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
  final parts = dayParts(template, body);
  final ink = _headingInk(template.accent);
  final day = template.date;
  if (parts.schedule case final schedule?) {
    labels.add(
      _label('Schedule', schedule.left, body.top, size: 10, color: ink),
    );
    final hours = <Offset>[];
    for (final (i, h) in template.day.hours.indexed) {
      final y = schedule.top + i * parts.rowHeight;
      hours.addAll([Offset(schedule.left, y), Offset(schedule.right, y)]);
      labels.add(
        _label(
          _hour(h, clock24: template.clock24),
          schedule.left,
          y + 3,
          size: 7.5,
          color: _faint,
        ),
      );
      // A tap on the hour plans something then. Only the hours' column, so
      // writing in the schedule never does.
      if (!template.undated) {
        links.add(
          PlannerLink(
            area: Rect.fromLTWH(schedule.left - 4, y, 38, parts.rowHeight),
            kind: PlannerPageKind.day,
            date: DateTime(day.year, day.month, day.day, h),
            add: PlannerAdd.atHour,
          ),
        );
      }
    }
    hours.addAll([
      Offset(schedule.left + 34, schedule.top),
      Offset(schedule.left + 34, schedule.bottom),
    ]);
    marks.add(_lines(hours));
  }
  if (parts.top3 case final top3?) {
    labels.add(
      _label(
        DayPart.top3.label,
        top3.left,
        top3.top - dayHeading,
        size: 10,
        color: ink,
      ),
    );
    final rules = <Offset>[];
    for (var i = 0; i < 3; i++) {
      final y = top3.top + i * dayRow;
      labels.add(_label('${i + 1}', top3.left + 2, y + 7, size: 9, color: ink));
      rules.addAll([
        Offset(top3.left, y + dayRow),
        Offset(top3.right, y + dayRow),
      ]);
    }
    marks.add(_lines(rules));
  }
  if (parts.todo case final todo?) {
    labels.add(
      _label('To do', todo.left, todo.top - dayHeading, size: 10, color: ink),
    );
    final boxes = <Offset>[];
    final rules = <Offset>[];
    for (var i = 0; i < parts.todoRows; i++) {
      final y = todo.top + i * dayRow;
      boxes.addAll(_rect(Rect.fromLTWH(todo.left, y + 7, 10, 10)));
      rules.addAll([
        Offset(todo.left, y + dayRow),
        Offset(todo.right, y + dayRow),
      ]);
    }
    marks
      ..add(_lines(boxes, color: Color(template.accent), width: 0.9))
      ..add(_lines(rules));
    if (!template.undated) {
      _headingLink(
        template,
        '+ To-do',
        Offset(todo.right, todo.top - dayHeading),
        labels,
        links,
        PlannerLink(
          area: Rect.zero,
          kind: PlannerPageKind.day,
          date: day,
          add: PlannerAdd.todo,
        ),
      );
    }
  }
  if (parts.notes case final notes?) _notes(notes, marks, labels);
  _addNotesLink(template, parts.notesLink, labels, links);
  for (final MapEntry(key: part, value: area) in parts.trackers.entries) {
    _tracker(template, part, area, marks, labels);
  }
}

/// The segments of a closed outline through [points].
List<Offset> _outline(List<Offset> points) => [
  for (var i = 0; i < points.length; i++) ...[
    points[i],
    points[(i + 1) % points.length],
  ],
];

/// The segments of a line through [points].
List<Offset> _through(List<Offset> points) => [
  for (var i = 0; i + 1 < points.length; i++) ...[points[i], points[i + 1]],
];

/// Points around a circle at [center] of [radius].
List<Offset> _circle(Offset center, double radius, {int steps = 24}) => [
  for (var i = 0; i < steps; i++)
    center +
        Offset(
          math.cos(2 * math.pi * i / steps) * radius,
          math.sin(2 * math.pi * i / steps) * radius,
        ),
];

/// Water, mood or sleep in [area], to fill in by hand: drops for glasses
/// of water, faces from sad to happy, and the hours of the night.
void _tracker(
  PlannerTemplate template,
  DayPart part,
  Rect area,
  List<RulingMarks> marks,
  List<PageText> labels,
) {
  labels.add(
    _label(
      part.label,
      area.left,
      area.top,
      size: 9,
      color: _headingInk(template.accent),
    ),
  );
  final row = Rect.fromLTRB(area.left, area.top + 16, area.right, area.bottom);
  final color = Color(template.accent);
  final lines = <Offset>[];
  switch (part) {
    case DayPart.water:
      // Eight glasses.
      const count = 8;
      final step = row.width / count;
      final radius = math.min(row.height / 3.2, step / 2 - 2);
      for (var i = 0; i < count; i++) {
        final center = Offset(
          row.left + step * i + step / 2,
          row.bottom - radius - 1,
        );
        final tip = center - Offset(0, radius * 2);
        lines.addAll(
          _outline([
            tip,
            for (var a = -30; a <= 210; a += 15)
              center +
                  Offset(
                    math.cos(a * math.pi / 180) * radius,
                    math.sin(a * math.pi / 180) * radius,
                  ),
          ]),
        );
      }
    case DayPart.mood:
      // From sad to happy.
      const count = 5;
      final step = row.width / count;
      final radius = math.min(row.height / 2 - 1, step / 2 - 3);
      for (var i = 0; i < count; i++) {
        final center = Offset(row.left + step * i + step / 2, row.center.dy);
        final smile = (i - 2) / 2;
        lines
          ..addAll(_outline(_circle(center, radius)))
          ..addAll([
            for (final side in [-1, 1]) ...[
              center + Offset(side * radius * 0.35, -radius * 0.38),
              center + Offset(side * radius * 0.35, -radius * 0.18),
            ],
          ])
          ..addAll(
            _through([
              for (var u = -1.0; u <= 1.0; u += 0.25)
                center +
                    Offset(
                      u * radius * 0.45,
                      radius * (0.38 + smile * 0.22 * (1 - u * u)),
                    ),
            ]),
          );
      }
    case DayPart.sleep:
      // The night's hours, from 9 PM, to shade in.
      const count = 12;
      final cells = Rect.fromLTWH(row.left, row.top + 1, row.width, 11);
      final step = cells.width / count;
      lines.addAll(_rect(cells));
      for (var i = 0; i < count; i++) {
        final x = cells.left + step * i;
        if (i > 0) {
          lines.addAll([Offset(x, cells.top), Offset(x, cells.bottom)]);
        }
        final hour = (21 + i) % 24;
        labels.add(
          _label(
            template.clock24 ? '$hour' : '${hour % 12 == 0 ? 12 : hour % 12}',
            x + 1,
            cells.bottom + 1.5,
            size: 5.5,
            color: _faint,
            width: step,
          ),
        );
      }
    default:
      break;
  }
  marks.add(_lines(lines, color: color, width: 0.8));
}

/// "+ Notes page" ending at [topRight], which adds a blank page of notes
/// for the day after its page and the notes it has.
void _addNotesLink(
  PlannerTemplate template,
  Offset topRight,
  List<PageText> labels,
  List<PlannerLink> links,
) => _headingLink(
  template,
  '+ Notes page',
  topRight,
  labels,
  links,
  PlannerLink(
    area: Rect.zero,
    kind: PlannerPageKind.dayNotes,
    date: template.date,
    paper: PaperStyle.blank,
  ),
);

/// [text] ending at [topRight], in the headings' color, that does what
/// [link] does when tapped.
void _headingLink(
  PlannerTemplate template,
  String text,
  Offset topRight,
  List<PageText> labels,
  List<PlannerLink> links,
  PlannerLink link,
) {
  const size = 9.0;
  final width = text.length * size * 0.56;
  labels.add(
    _label(
      text,
      topRight.dx - width,
      topRight.dy,
      size: size,
      color: _headingInk(template.accent),
      width: width + 4,
    ),
  );
  // Big enough for a finger.
  links.add(
    PlannerLink(
      area: Rect.fromLTRB(
        topRight.dx - width - 10,
        topRight.dy - 8,
        topRight.dx + 4,
        topRight.dy + size * 1.3 + 8,
      ),
      kind: link.kind,
      date: link.date,
      paper: link.paper,
      add: link.add,
      section: link.section,
    ),
  );
}

/// A to-do list: two columns of boxes to tick, with lines to write on.
void _todo(PlannerTemplate template, Rect body, List<RulingMarks> marks) {
  const gap = 18.0;
  const row = 24.0;
  final width = (body.width - gap) / 2;
  final boxes = <Offset>[];
  final rules = <Offset>[];
  for (var c = 0; c < 2; c++) {
    final left = body.left + c * (width + gap);
    for (var y = body.top; y + row <= body.bottom; y += row) {
      boxes.addAll(_rect(Rect.fromLTWH(left, y + 7, 10, 10)));
      rules.addAll([Offset(left, y + row), Offset(left + width, y + row)]);
    }
  }
  marks
    ..add(_lines(boxes, color: Color(template.accent), width: 0.9))
    ..add(_lines(rules));
}

/// Names of the papers the notes section offers.
String _paperName(PaperStyle style) => switch (style) {
  PaperStyle.lined => 'Lined',
  PaperStyle.grid => 'Grid',
  PaperStyle.dotted => 'Dots',
  PaperStyle.blank => 'Blank',
  PaperStyle.cornell => 'Cornell',
  PaperStyle.checklist => 'Checklist',
  PaperStyle.music => 'Music',
  PaperStyle.isometric => 'Isometric',
  PaperStyle.boldGrid => 'Bold grid',
  PaperStyle.hexagons => 'Hexagons',
  PaperStyle.handwriting => 'Handwriting',
  PaperStyle.twoColumns => 'Two columns',
  PaperStyle.calligraphy => 'Calligraphy',
};

/// The notes section's first page: a small picture of each paper, which
/// adds a page of it when tapped.
void _notesSection(
  PlannerTemplate template,
  Size page,
  Rect body,
  List<RulingMarks> marks,
  List<PageText> labels,
  List<PlannerLink> links,
) {
  labels.add(
    _label(
      'Tap a paper to add a page of it.',
      body.left,
      body.top,
      size: 9,
      color: _faint,
      width: body.width,
    ),
  );
  const columns = 3;
  const gap = 18.0;
  final papers = PlannerTemplate.notesPapers;
  final width = (body.width - gap * (columns - 1)) / columns;
  final paperArea = _binderParts(template, page).paper;
  final height = width * paperArea.height / paperArea.width;
  for (final (i, style) in papers.indexed) {
    final area = Rect.fromLTWH(
      body.left + (i % columns) * (width + gap),
      body.top + 24 + (i ~/ columns) * (height + 36),
      width,
      height,
    );
    if (area.bottom + 20 > body.bottom) break;
    // The paper's own lines, shrunk into the picture.
    final scale = area.width / paperArea.width;
    for (final marksOf in paperRuling(
      PagePaper(style: style),
      paperArea.size,
    )) {
      final points = [
        for (final point in marksOf.points) area.topLeft + point * scale,
      ];
      marks.add(
        marksOf.areDots
            ? RulingMarks.dots(
                points,
                color: marksOf.color,
                width: math.max(0.6, marksOf.width * scale * 1.6),
              )
            : RulingMarks.lines(
                points,
                color: marksOf.color,
                width: math.max(0.35, marksOf.width * scale * 1.6),
              ),
      );
    }
    marks.add(
      _lines(_rect(area), color: _mix(template.accent, 0.4), width: 0.9),
    );
    final name = _paperName(style);
    labels.add(
      _label(
        name,
        area.center.dx - name.length * 9 * 0.26,
        area.bottom + 6,
        size: 9,
        width: area.width,
      ),
    );
    links.add(
      PlannerLink(
        area: Rect.fromLTRB(area.left, area.top, area.right, area.bottom + 20),
        kind: PlannerPageKind.paper,
        date: template.start,
        paper: style,
        section: template.section,
      ),
    );
  }
}

String _clock(DateTime time, {required bool clock24}) {
  final minute = time.minute.toString().padLeft(2, '0');
  if (clock24) return '${time.hour.toString().padLeft(2, '0')}:$minute';
  final hour = time.hour % 12 == 0 ? 12 : time.hour % 12;
  return '$hour:$minute ${time.hour < 12 ? 'AM' : 'PM'}';
}

/// [day]'s entries in order: all-day ones first. Classes are left out when
/// there's no class, as [daysOff] says.
List<PlanItem> _entriesOn(PlanDays items, DateTime day, DaysOff daysOff) => [
  for (final item in items.inOrder(day))
    if (!daysOff.cancels(item, day)) item,
];

String _entryText(
  PlanItem item,
  DateTime day, {
  required bool clock24,
  bool time = true,
  bool tick = true,
}) {
  final when = item.allDay || !time
      ? ''
      : '${_clock(item.startOn(day).toLocal(), clock24: clock24)} ';
  // "No class: Christmas break", where there's room for it.
  final what = item.kind.isDayOff && time
      ? item.titleWithKind(': ')
      : item.title;
  return '${item.done && tick ? '✓ ' : ''}$when$what';
}

/// Whether [item] can be ticked off on a page: a kind that gets done, once.
bool _canTick(PlanItem item) => item.kind.canBeDone && !item.repeats;

/// Where [day]'s entries go on [template]'s day page, laid out as [parts]:
/// at their hour in the schedule (several in an hour one under another,
/// [shift] places down), or in the to-do list's rows. Things to tick off,
/// all-day entries and entries outside the schedule's hours go in the list
/// when the page has one; without it, what has an hour goes there.
({List<({PlanItem item, int hour, int shift})> timed, List<PlanItem> rows})
_dayEntries(
  PlannerTemplate template,
  DayPageParts parts,
  List<PlanItem> items,
  DateTime day,
) {
  final timed = <({PlanItem item, int hour, int shift})>[];
  final rows = <PlanItem>[];
  final used = <int, int>{};
  final layout = template.day;
  for (final item in _entriesOn(PlanDays(items), day, DaysOff(items))) {
    final start = item.startOn(day).toLocal();
    final atHour =
        parts.schedule != null &&
        !item.allDay &&
        start.hour >= layout.firstHour &&
        start.hour <= layout.lastHour;
    if (atHour && (!item.kind.canBeDone || parts.todo == null)) {
      final shift = used[start.hour] = (used[start.hour] ?? -1) + 1;
      timed.add((item: item, hour: start.hour, shift: shift));
    } else if (rows.length < parts.todoRows) {
      rows.add(item);
    }
  }
  return (timed: timed, rows: rows);
}

/// The to-do whose box on [template]'s day page is at [point], if one is
/// there that can be ticked off. [items] are the planner's entries.
PlanItem? plannerTickAt(
  PlannerTemplate template,
  Size page,
  List<PlanItem> items,
  Offset point,
) {
  if (template.kind != PlannerPageKind.day || template.undated) return null;
  final parts = dayParts(template, _bodyOf(template, page));
  final todo = parts.todo;
  if (todo == null) return null;
  final (timed: _, :rows) = _dayEntries(template, parts, items, template.date);
  for (final (i, item) in rows.indexed) {
    // The box, and a little around it for a finger.
    final box = Rect.fromLTWH(todo.left - 5, todo.top + i * dayRow + 2, 20, 20);
    if (_canTick(item) && box.contains(point)) return item;
  }
  return null;
}

/// The color of [item]'s words on [paper]: its kind's, as deep as it takes to
/// read there.
int _entryColor(PlanItem item, [Color paper = const Color(0xFFFFFFFF)]) =>
    item.done ? _faint : _inkOn(paper, item.kind.color);

/// The planner's entries and study time printed on [template]'s page, which
/// change as the planner does. [focusLog] is seconds studied by day, and
/// [subjectLog] the same by subject, one of [subjects].
List<PageText> plannerEntries(
  PlannerTemplate template,
  Size page,
  List<PlanItem> items,
  Map<String, int> focusLog, {
  Map<String, Map<String, int>> subjectLog = const {},
  List<Subject> subjects = const [],
}) {
  // An undated planner's days aren't known.
  if (template.undated || !template.kind.isDated) return const [];
  final body = _bodyOf(template, page);
  final labels = <PageText>[];
  final byDay = PlanDays(items);
  final daysOff = DaysOff(items);
  final stats = StudyStats(focusLog, subjectLog: subjectLog);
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
    case PlannerPageKind.todo:
    case PlannerPageKind.stickers:
    case PlannerPageKind.notes:
    case PlannerPageKind.paper:
    case PlannerPageKind.dayNotes:
      break;
    case PlannerPageKind.month:
      final (:columns, :top, :bottom, arrows: _, notes: _) = _monthLayout(
        template,
        body,
      );
      final rows = _monthRows(template, template.date);
      final rowHeight = (bottom - top) / rows.length;
      final most = ((rowHeight - 18) / 9).floor().clamp(1, 6);
      for (final (r, row) in rows.indexed) {
        for (final (d, column) in columns) {
          final day = row[d];
          if (day == null) continue;
          final cell = column.width;
          final x = column.left + 3;
          var y = top + r * rowHeight + 16;
          final entries = _entriesOn(byDay, day, daysOff);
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
                _fit(
                  _entryText(item, day, clock24: template.clock24, time: false),
                  cell - 6,
                  6.5,
                ),
                x,
                y,
                size: 6.5,
                color: _entryColor(item, _dayPaper(template, d)),
                width: cell - 6,
              ),
            );
            y += 9;
          }
          if (studied(day) case final time?) {
            labels.add(
              _label(
                // "1h 55m", to stay on one line in its corner.
                time
                    .replaceFirst(' studied', '')
                    .replaceFirst(' h', 'h')
                    .replaceFirst(' min', 'm'),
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
      for (final (i, box) in _weekBoxesOf(template, body)) {
        if (i == 7) continue;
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
        for (final item in _entriesOn(byDay, day, daysOff)) {
          if (y + 9 > box.bottom) break;
          labels.add(
            _label(
              _fit(
                _entryText(item, day, clock24: template.clock24),
                box.width - 8,
                8,
              ),
              box.left + 4,
              y,
              size: 8,
              color: _entryColor(item, _dayPaper(template, i)),
              width: box.width - 8,
            ),
          );
          y += 20;
        }
      }
    case PlannerPageKind.day:
      final day = template.date;
      final parts = dayParts(template, body);
      final schedule = parts.schedule;
      final ink = _headingInk(template.accent);
      if (studied(day) case final time?) {
        final names = {for (final subject in subjects) subject.id: subject};
        final bySubject = [
          for (final MapEntry(key: id, value: seconds)
              in (stats.subjectSecondsOn(day).entries.toList()
                ..sort((a, b) => b.value.compareTo(a.value))))
            if ((names[id], seconds ~/ 60) case (final subject?, final m)
                when m > 0)
              '${subject.name} ${m < 60 ? '$m min' : '${m ~/ 60} h ${m % 60} min'}',
        ];
        final text = bySubject.isEmpty
            ? time
            : '$time: ${bySubject.join(', ')}';
        if (schedule == null || parts.stack == null) {
          // The schedule's heading has no room, so at the right of the
          // page's.
          final area = _area(template, page);
          final fitted = _fit(text, area.width * 0.45, 8);
          final width = math.min(
            area.width * 0.45,
            fitted.length * 8 * 0.56 + 4,
          );
          labels.add(
            _label(
              fitted,
              area.right - width - (template.binder ? 0 : 12),
              area.top + (template.binder ? 9 : 17),
              size: 8,
              color: template.binder
                  ? ink
                  : textOn(Color(template.accent)).toARGB32(),
              width: width,
            ),
          );
        } else if (bySubject.isEmpty) {
          labels.add(
            _label(
              time,
              schedule.right - 120,
              body.top,
              size: 8,
              color: ink,
              width: 120,
            ),
          );
        } else {
          // Past "Schedule", as much of it as fits.
          final left = schedule.left + 58;
          labels.add(
            _label(
              _fit(text, schedule.right - left, 7.5),
              left,
              body.top + 0.5,
              size: 7.5,
              color: ink,
              width: schedule.right - left,
            ),
          );
        }
      }
      final (:timed, :rows) = _dayEntries(template, parts, items, day);
      if (schedule != null) {
        final first = template.day.firstHour;
        for (final (:item, :hour, :shift) in timed) {
          final top = schedule.top + (hour - first) * parts.rowHeight;
          final y = top + 3 + shift * 10;
          if (y + 9 > top + parts.rowHeight) continue;
          labels.add(
            _label(
              _fit(
                _entryText(item, day, clock24: template.clock24),
                schedule.width - 40,
                8,
              ),
              schedule.left + 38,
              y,
              size: 8,
              color: _entryColor(item),
              width: schedule.width - 40,
            ),
          );
        }
      }
      if (parts.todo case final todo?) {
        for (final (row, item) in rows.indexed) {
          final y = todo.top + row * dayRow;
          // A to-do done is ticked in its box.
          final ticked = item.done && _canTick(item);
          if (ticked) {
            labels.add(
              _label(
                '✓',
                todo.left + 1,
                y + 4.5,
                size: 10,
                color: ink,
                width: 12,
              ),
            );
          }
          labels.add(
            _label(
              _fit(
                _entryText(item, day, clock24: template.clock24, tick: !ticked),
                todo.width - 18,
                8,
              ),
              todo.left + 16,
              y + 7,
              size: 8,
              color: _entryColor(item),
              width: todo.width - 18,
            ),
          );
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
