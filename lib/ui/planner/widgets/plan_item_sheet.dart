import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/day_reminder.dart';
import '../../../domain/models/notebook.dart';
import '../../../domain/models/plan_item.dart';
import '../../../domain/models/repeat.dart';
import '../../../domain/models/subject.dart';
import '../../alarms/widgets/reminder_fields.dart';
import '../../core/keyboard.dart';
import '../../core/layout/window_size.dart';

/// What the user did in the entry form.
sealed class PlanEdit {
  const PlanEdit();
}

class SavePlan extends PlanEdit {
  const SavePlan(this.item);

  final PlanItem item;
}

class DeletePlan extends PlanEdit {
  const DeletePlan();
}

/// Opens the form for a new entry on [day], or for [item]. A new entry
/// starts at [at] and is of [kind], if given, all day if [allDay], with a
/// reminder [remindBefore] it starts. A reminder it gets here rings if
/// [ring] says so and the user doesn't change it. [kinds] are the kinds
/// offered;
/// [editKinds] opens the list of kinds to change them, and returns them as
/// they are after.
Future<PlanEdit?> showPlanItemSheet(
  BuildContext context, {
  PlanItem? item,
  required DateTime day,
  TimeOfDay? at,
  PlanKind? kind,
  bool allDay = false,
  Duration? remindBefore,
  required bool ring,
  required List<Notebook> notebooks,
  required List<PlanKind> kinds,
  Future<List<PlanKind>> Function()? editKinds,
  List<Subject> subjects = const [],
}) => showModalBottomSheet<PlanEdit>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (context) => _PlanItemForm(
    item: item,
    day: day,
    at: at,
    kind: kind,
    allDay: allDay,
    remindBefore: remindBefore,
    ring: ring,
    notebooks: notebooks,
    kinds: kinds,
    editKinds: editKinds,
    subjects: subjects,
  ),
);

class _PlanItemForm extends StatefulWidget {
  const _PlanItemForm({
    required this.item,
    required this.day,
    this.at,
    this.kind,
    this.allDay = false,
    this.remindBefore,
    required this.ring,
    required this.notebooks,
    required this.kinds,
    required this.editKinds,
    required this.subjects,
  });

  final PlanItem? item;
  final TimeOfDay? at;
  final PlanKind? kind;
  final bool allDay;
  final Duration? remindBefore;
  final bool ring;
  final DateTime day;
  final List<Notebook> notebooks;
  final List<PlanKind> kinds;
  final Future<List<PlanKind>> Function()? editKinds;
  final List<Subject> subjects;

  @override
  State<_PlanItemForm> createState() => _PlanItemFormState();
}

class _PlanItemFormState extends State<_PlanItemForm> {
  late final TextEditingController _title;
  late final TextEditingController _note;
  late PlanKind _kind;
  late List<PlanKind> _kinds = widget.kinds;
  late DateTime _date;
  late bool _allDay;

  /// Whether the user switched [_allDay] themselves.
  bool _allDayPicked = false;
  late TimeOfDay _start;
  TimeOfDay? _end;
  Repeat? _repeat;
  String? _notebookId;
  String? _subjectId;
  Duration? _remindBefore;

  /// Whether [_remindBefore] is an alarm, or would be if there were one.
  late bool _alarm;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _title = TextEditingController(
      text: switch (item) {
        // No reason was given, so there's none to erase to give one.
        PlanItem(:final kind, :final title)
            when kind.isDayOff && title == kind.label =>
          '',
        _ => item?.title ?? '',
      },
    );
    _note = TextEditingController(text: item?.note ?? '');
    _kind =
        item?.kind ??
        (widget.kinds.contains(widget.kind) ? widget.kind : null) ??
        (widget.kinds.contains(PlanKind.study)
            ? PlanKind.study
            : widget.kinds.firstOrNull ?? PlanKind.study);
    if (item != null) {
      final start = item.startsAt.toLocal();
      _date = DateTime(start.year, start.month, start.day);
      _start = TimeOfDay.fromDateTime(start);
      _end = item.endsAt == null
          ? null
          : TimeOfDay.fromDateTime(item.endsAt!.toLocal());
    } else {
      _date = widget.day;
      final now = DateTime.now();
      final isToday = widget.day == DateTime(now.year, now.month, now.day);
      _start =
          widget.at ??
          TimeOfDay(hour: isToday ? (now.hour + 1) % 24 : 9, minute: 0);
      _end = TimeOfDay(hour: (_start.hour + 1) % 24, minute: _start.minute);
    }
    _allDay = item?.allDay ?? (widget.allDay || _kind.isDayOff);
    _repeat = item?.repeat;
    _notebookId = item?.notebookId;
    _subjectId = item?.subjectId;
    if (_subjectId != null &&
        !widget.subjects.any((subject) => subject.id == _subjectId)) {
      _subjectId = null;
    }
    _remindBefore = item == null ? widget.remindBefore : item.remindBefore;
    _alarm = item?.remindBefore == null ? widget.ring : item!.alarm;
    if (_notebookId != null &&
        !widget.notebooks.any((notebook) => notebook.id == _notebookId)) {
      _notebookId = null;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    super.dispose();
  }

  void _pickKind(PlanKind kind) => setState(() {
    _kind = kind;
    // A day off is for the whole day, unless the user says otherwise.
    if (widget.item == null && !_allDayPicked) {
      _setAllDay(widget.allDay || kind.isDayOff);
    }
  });

  /// Reminders of a whole day come at a time of day, not some minutes before
  /// midnight, so one there is starts over.
  void _setAllDay(bool allDay) {
    if (allDay == _allDay) return;
    _allDay = allDay;
    if (_remindBefore == null) return;
    _remindBefore = allDay
        ? const DayReminder(0).before
        : widget.remindBefore ?? PlanItem.firstAlarmBefore;
  }

  /// The last day of a day off that lasts more days; null when it's one day,
  /// or repeats in another way.
  DateTime? get _lastDay => switch (_repeat) {
    Repeat(every: RepeatEvery.day, interval: 1, :final until?)
        when _kind.isDayOff && _allDay =>
      until,
    _ => null,
  };

  /// The entry as the form has it now.
  PlanItem get _entered {
    var date = _date;
    // A week that skips the date picked starts on the next day it has.
    if (_repeat case Repeat(every: RepeatEvery.week, :final weekdays)
        when weekdays.isNotEmpty) {
      while (!weekdays.contains(date.weekday)) {
        date = DateTime(date.year, date.month, date.day + 1);
      }
    }
    final startsAt = DateTime(
      date.year,
      date.month,
      date.day,
      _allDay ? 0 : _start.hour,
      _allDay ? 0 : _start.minute,
    ).toUtc();
    DateTime? endsAt;
    if (!_allDay && _end != null) {
      final end = DateTime(
        date.year,
        date.month,
        date.day,
        _end!.hour,
        _end!.minute,
      ).toUtc();
      if (end.isAfter(startsAt)) endsAt = end;
    }
    final now = DateTime.now().toUtc();
    final base =
        widget.item ??
        PlanItem(
          id: '',
          title: '',
          kind: _kind,
          startsAt: startsAt,
          createdAt: now,
          updatedAt: now,
        );
    final remindBefore = _kind.isDayOff ? null : _remindBefore;
    return base.copyWith(
      // A day off needs no reason.
      title: _kind.isDayOff && _title.text.trim().isEmpty
          ? _kind.label
          : _title.text,
      kind: _kind,
      startsAt: startsAt,
      endsAt: endsAt,
      allDay: _allDay,
      repeat: _repeat,
      notebookId: _kind.isDayOff ? null : _notebookId,
      subjectId: _subjectId,
      // Repeating entries aren't ticked off.
      done: _repeat != null ? false : null,
      note: _note.text,
      remindBefore: remindBefore,
      alarm: _alarm && remindBefore != null,
    );
  }

  void _save() => Navigator.pop(context, SavePlan(_entered));

  Widget _reminder() {
    // What's done doesn't remind any more, so there's nothing to say.
    final entered = _entered;
    final next = entered.done
        ? null
        : entered.nextReminder(DateTime.now().toUtc());
    return ReminderFields(
      before: _remindBefore,
      alarm: _alarm,
      allDay: _allDay,
      next: next,
      isLate: next == null && !entered.done,
      onChanged: (before, alarm) => setState(() {
        _remindBefore = before;
        _alarm = alarm;
      }),
    );
  }

  Future<void> _pickDate() async {
    closeKeyboard();
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      // A week on the old date's weekday alone moves to the new one's.
      if (_repeat case final repeat?
          when repeat.weekdays.length == 1 &&
              repeat.weekdays.single == _date.weekday) {
        _repeat = repeat.copyWith(weekdays: {picked.weekday});
      }
      // Days off in a row stay as many.
      if (_lastDay case final last?) {
        final days = DateTime.utc(
          last.year,
          last.month,
          last.day,
        ).difference(DateTime.utc(_date.year, _date.month, _date.day)).inDays;
        _repeat = _repeat?.copyWith(
          until: DateTime(picked.year, picked.month, picked.day + days),
        );
      }
      _date = picked;
    });
  }

  Future<void> _pickLastDay() async {
    closeKeyboard();
    final picked = await showDatePicker(
      context: context,
      initialDate: _lastDay ?? _date,
      firstDate: _date,
      lastDate: DateTime(2100),
      helpText: 'Last day off',
    );
    if (picked == null) return;
    setState(
      () => _repeat = picked.isAfter(_date)
          ? Repeat(every: RepeatEvery.day, until: picked)
          : null,
    );
  }

  Future<void> _pickUntil() async {
    closeKeyboard();
    final picked = await showDatePicker(
      context: context,
      initialDate:
          _repeat?.until ?? DateTime(_date.year, _date.month + 4, _date.day),
      firstDate: _date,
      lastDate: DateTime(2100),
      helpText: 'Repeat until',
    );
    if (picked == null) return;
    setState(() => _repeat = _repeat?.copyWith(until: picked));
  }

  void _setEvery(RepeatEvery? every) => setState(() {
    if (every == null) {
      _repeat = null;
    } else if (_repeat case final repeat?) {
      _repeat = repeat.copyWith(
        every: every,
        weekdays: every == RepeatEvery.week ? {_date.weekday} : const {},
      );
    } else {
      _repeat = Repeat(
        every: every,
        weekdays: every == RepeatEvery.week ? {_date.weekday} : const {},
      );
    }
  });

  void _toggleWeekday(int day) => setState(() {
    final repeat = _repeat;
    if (repeat == null) return;
    final days = {...repeat.daysOfWeek(_date)};
    if (!days.remove(day)) days.add(day);
    // At least one day stays.
    if (days.isNotEmpty) _repeat = repeat.copyWith(weekdays: days);
  });

  Future<void> _pickTime({required bool end}) async {
    closeKeyboard();
    final picked = await showTimePicker(
      context: context,
      initialTime: end ? (_end ?? _start) : _start,
    );
    if (picked == null) return;
    setState(() {
      if (end) {
        _end = picked;
      } else {
        // Keeps the length the same.
        if (_end case final oldEnd?) {
          final length =
              (oldEnd.hour * 60 + oldEnd.minute) -
              (_start.hour * 60 + _start.minute);
          final minutes = picked.hour * 60 + picked.minute + length;
          _end = length > 0 && minutes < 24 * 60
              ? TimeOfDay(hour: minutes ~/ 60, minute: minutes % 60)
              : null;
        }
        _start = picked;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final isNew = widget.item == null;
    final isDayOff = _kind.isDayOff;
    final lastDay = _lastDay;
    return Padding(
      padding: EdgeInsets.only(bottom: coveredBottom(context)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isNew ? 'Add to calendar' : 'Edit',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _title,
              autofocus: isNew,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: isDayOff ? 'Reason (optional)' : 'What',
                hintText: isDayOff
                    ? 'Christmas break, typhoon…'
                    : 'Biology class, chapter 3 quiz…',
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final kind in [
                  ..._kinds,
                  // A hidden kind still shows for an entry of that kind.
                  if (!_kinds.contains(_kind)) _kind,
                ])
                  ChoiceChip(
                    avatar: CircleAvatar(
                      backgroundColor: Color(kind.color),
                      radius: 6,
                    ),
                    label: Text(kind.label),
                    selected: kind == _kind,
                    onSelected: (_) => _pickKind(kind),
                  ),
                if (widget.editKinds case final editKinds?)
                  ActionChip(
                    avatar: const Icon(LucideIcons.pencil, size: 16),
                    label: const Text('Edit kinds'),
                    onPressed: () async {
                      final kinds = await editKinds();
                      if (!mounted) return;
                      setState(() {
                        _kinds = [
                          for (final kind in kinds)
                            if (!kind.hidden) kind,
                        ];
                        // The kind picked, as it is now.
                        _kind = kinds.firstWhere(
                          (kind) => kind == _kind,
                          orElse: () => _kinds.firstOrNull ?? PlanKind.event,
                        );
                      });
                    },
                  ),
              ],
            ),
            if (isDayOff) ...[
              const SizedBox(height: 12),
              Text(
                'Classes are off then, and their reminders stay quiet.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
            ],
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(LucideIcons.calendar),
              title: Text(localizations.formatFullDate(_date)),
              onTap: _pickDate,
            ),
            // A break is many days off in a row.
            if (isDayOff && _allDay && (_repeat == null || lastDay != null))
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(LucideIcons.calendarRange),
                title: Text(
                  lastDay == null
                      ? 'For this day only'
                      : 'Until ${localizations.formatFullDate(lastDay)}',
                ),
                subtitle: lastDay == null
                    ? const Text('For more days, pick the last one')
                    : null,
                trailing: lastDay == null
                    ? null
                    : IconButton(
                        tooltip: 'This day only',
                        onPressed: () => setState(() => _repeat = null),
                        icon: const Icon(LucideIcons.x),
                      ),
                onTap: _pickLastDay,
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('All day'),
              value: _allDay,
              onChanged: (value) => setState(() {
                _setAllDay(value);
                _allDayPicked = true;
              }),
            ),
            if (!_allDay)
              Row(
                children: [
                  const Icon(LucideIcons.clock),
                  const SizedBox(width: 16),
                  TextButton(
                    onPressed: () => _pickTime(end: false),
                    child: Text(localizations.formatTimeOfDay(_start)),
                  ),
                  const Text('to'),
                  TextButton(
                    onPressed: () => _pickTime(end: true),
                    child: Text(
                      _end == null
                          ? 'No end'
                          : localizations.formatTimeOfDay(_end!),
                    ),
                  ),
                ],
              ),
            // With a last day picked, that's how it repeats.
            if (lastDay == null)
              _RepeatChoice(
                repeat: _repeat,
                date: _date,
                onEvery: _setEvery,
                onInterval: (interval) => setState(
                  () => _repeat = _repeat?.copyWith(interval: interval),
                ),
                onWeekday: _toggleWeekday,
                onPickUntil: _pickUntil,
                onClearUntil: () =>
                    setState(() => _repeat = _repeat?.copyWith(until: null)),
              ),
            if (!isDayOff) ...[const SizedBox(height: 8), _reminder()],
            if (widget.subjects.isNotEmpty) ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<String?>(
                initialValue: _subjectId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: isDayOff ? 'Which classes' : 'Subject',
                  prefixIcon: const Icon(LucideIcons.bookOpen),
                ),
                items: [
                  DropdownMenuItem(
                    value: null,
                    child: Text(isDayOff ? 'All of them' : 'None'),
                  ),
                  for (final subject in widget.subjects)
                    DropdownMenuItem(
                      value: subject.id,
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: Color(subject.color),
                            radius: 6,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              subject.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
                onTap: closeKeyboard,
                onChanged: (value) => setState(() => _subjectId = value),
              ),
            ],
            if (!isDayOff) ...[
              const SizedBox(height: 16),
              DropdownButtonFormField<String?>(
                initialValue: _notebookId,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Notebook',
                  prefixIcon: Icon(LucideIcons.notebook),
                ),
                items: [
                  const DropdownMenuItem(value: null, child: Text('None')),
                  for (final notebook in widget.notebooks)
                    DropdownMenuItem(
                      value: notebook.id,
                      child: Text(
                        notebook.title,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onTap: closeKeyboard,
                onChanged: (value) => setState(() => _notebookId = value),
              ),
            ],
            const SizedBox(height: 16),
            TextField(
              controller: _note,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: InputDecoration(
                labelText: 'Notes',
                hintText: isDayOff
                    ? 'Work to do at home, when it resumes…'
                    : 'Room, pages to read, what to bring…',
              ),
            ),
            const SizedBox(height: 24),
            Row(
              children: [
                if (!isNew)
                  TextButton.icon(
                    onPressed: () => Navigator.pop(context, const DeletePlan()),
                    icon: const Icon(LucideIcons.trash2),
                    label: const Text('Delete'),
                  ),
                const Spacer(),
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancel'),
                ),
                const SizedBox(width: 8),
                FilledButton(onPressed: _save, child: const Text('Save')),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// How often an entry repeats: never, or every so many days, weeks, months
/// or years, on chosen weekdays, until a date.
class _RepeatChoice extends StatelessWidget {
  const _RepeatChoice({
    required this.repeat,
    required this.date,
    required this.onEvery,
    required this.onInterval,
    required this.onWeekday,
    required this.onPickUntil,
    required this.onClearUntil,
  });

  final Repeat? repeat;
  final DateTime date;
  final ValueChanged<RepeatEvery?> onEvery;
  final ValueChanged<int> onInterval;
  final ValueChanged<int> onWeekday;
  final VoidCallback onPickUntil;
  final VoidCallback onClearUntil;

  @override
  Widget build(BuildContext context) {
    final repeat = this.repeat;
    final localizations = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            const Icon(LucideIcons.repeat),
            const SizedBox(width: 16),
            Expanded(
              child: DropdownButtonFormField<RepeatEvery?>(
                key: const ValueKey('repeat'),
                initialValue: repeat?.every,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Repeats'),
                items: [
                  const DropdownMenuItem(
                    value: null,
                    child: Text("Doesn't repeat"),
                  ),
                  for (final every in RepeatEvery.values)
                    DropdownMenuItem(
                      value: every,
                      child: Text('Every ${every.one}'),
                    ),
                ],
                onTap: closeKeyboard,
                onChanged: onEvery,
              ),
            ),
          ],
        ),
        if (repeat != null) ...[
          Padding(
            padding: const EdgeInsets.only(left: 40, top: 4),
            child: Row(
              children: [
                const Text('Every'),
                IconButton(
                  tooltip: 'Fewer',
                  onPressed: repeat.interval > 1
                      ? () => onInterval(repeat.interval - 1)
                      : null,
                  icon: const Icon(LucideIcons.minus),
                ),
                Text('${repeat.interval}', style: theme.textTheme.titleMedium),
                IconButton(
                  tooltip: 'More',
                  onPressed: repeat.interval < Repeat.maxInterval
                      ? () => onInterval(repeat.interval + 1)
                      : null,
                  icon: const Icon(LucideIcons.plus),
                ),
                Text(
                  repeat.interval == 1 ? repeat.every.one : repeat.every.many,
                ),
              ],
            ),
          ),
          if (repeat.every == RepeatEvery.week)
            Padding(
              padding: const EdgeInsets.only(left: 40),
              child: Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (var day = DateTime.monday; day <= DateTime.sunday; day++)
                    FilterChip(
                      label: Text(Repeat.weekdayNames[day - 1].substring(0, 3)),
                      tooltip: Repeat.weekdayNames[day - 1],
                      showCheckmark: false,
                      selected: repeat.daysOfWeek(date).contains(day),
                      onSelected: (_) => onWeekday(day),
                    ),
                ],
              ),
            ),
          Padding(
            padding: const EdgeInsets.only(left: 40),
            child: Row(
              children: [
                const Text('Until'),
                TextButton(
                  onPressed: onPickUntil,
                  child: Text(
                    repeat.until == null
                        ? 'No end'
                        : localizations.formatMediumDate(repeat.until!),
                  ),
                ),
                if (repeat.until != null)
                  IconButton(
                    tooltip: 'No end',
                    onPressed: onClearUntil,
                    icon: const Icon(LucideIcons.x),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(left: 40, bottom: 4),
            child: Text(
              repeat.describe(date),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ],
    );
  }
}
