import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/notebook.dart';
import '../../../domain/models/plan_item.dart';
import '../../../domain/models/repeat.dart';
import '../../../domain/models/subject.dart';
import '../../alarms/widgets/reminder_fields.dart';
import '../../core/ask.dart';
import '../../core/even.dart';
import '../../core/form_buttons.dart';
import '../../core/keyboard.dart';
import '../../core/layout/window_size.dart';
import '../../core/pick_field.dart';
import '../../core/time_text.dart';
import '../../core/weekday_choice.dart';
import '../../subjects/widgets/subject_field.dart';
import '../view_models/plan_item_form.dart';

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
/// starts [start] minutes after midnight and is of [kind], if given, all day
/// if [allDay], with a reminder [remindBefore] it starts if that can still
/// come. A reminder it gets here rings if [ring] says so and the user doesn't
/// change it. [kinds] are the kinds offered; [editKinds] opens the list of
/// kinds to change them, and returns them as they are after.
Future<PlanEdit?> showPlanItemSheet(
  BuildContext context, {
  PlanItem? item,
  required DateTime day,
  int? start,
  PlanKind? kind,
  bool allDay = false,
  Duration? remindBefore,
  required bool ring,
  required List<Notebook> notebooks,
  required List<PlanKind> kinds,
  Future<List<PlanKind>> Function()? editKinds,
  List<Subject> subjects = const [],
  DateTime Function()? clock,
}) => showModalBottomSheet<PlanEdit>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (context) => _PlanItemSheet(
    form: () => PlanItemForm(
      item: item,
      day: day,
      start: start,
      kind: kind,
      allDay: allDay,
      remindBefore: remindBefore,
      ring: ring,
      kinds: kinds,
      subjects: subjects,
      notebookIds: [for (final notebook in notebooks) notebook.id],
      clock: clock,
    ),
    notebooks: notebooks,
    editKinds: editKinds,
  ),
);

class _PlanItemSheet extends StatefulWidget {
  const _PlanItemSheet({
    required this.form,
    required this.notebooks,
    required this.editKinds,
  });

  /// Makes what the form has at first.
  final PlanItemForm Function() form;
  final List<Notebook> notebooks;
  final Future<List<PlanKind>> Function()? editKinds;

  @override
  State<_PlanItemSheet> createState() => _PlanItemSheetState();
}

class _PlanItemSheetState extends State<_PlanItemSheet> {
  late final PlanItemForm _form = widget.form();
  late final _title = TextEditingController(
    text: switch (_form.item) {
      // No reason was given, so there's none to erase to give one.
      PlanItem(:final kind, :final title)
          when kind.isDayOff && title == kind.label =>
        '',
      final item => item?.title ?? '',
    },
  );
  late final _note = TextEditingController(text: _form.item?.note ?? '');

  // What can be wrong, to bring it into view.
  final _ends = GlobalKey();
  final _until = GlobalKey();
  final _reminder = GlobalKey();

  @override
  void dispose() {
    _title.dispose();
    _note.dispose();
    _form.dispose();
    super.dispose();
  }

  /// Saves what's right. What's wrong is brought into view instead, and for a
  /// reminder that can't come the user is asked first.
  Future<void> _save() async {
    if (_form.endProblem != null) return _show(_ends);
    if (_form.stopsBeforeStart) return _show(_until);
    if (_form.lateReminder case final late?) {
      final without = await _askWithoutReminder(late);
      if (!mounted) return;
      if (!without) return _show(_reminder);
      _form.pickReminder(null, alarm: _form.alarm);
    }
    Navigator.pop(
      context,
      SavePlan(_form.entered(title: _title.text, note: _note.text)),
    );
  }

  Future<void> _show(GlobalKey field) async {
    closeKeyboard();
    final context = field.currentContext;
    if (context == null) return;
    await Scrollable.ensureVisible(
      context,
      alignment: 0.5,
      duration: const Duration(milliseconds: 200),
    );
  }

  /// Says that a reminder at [late] won't come, and asks whether to save
  /// without it.
  Future<bool> _askWithoutReminder(DateTime late) async {
    closeKeyboard();
    final when = dayAndTime(context, late, now: _form.now);
    final alarm = _form.alarm;
    final sure = await ask(
      context,
      title: alarm ? "This alarm won't ring" : "This reminder won't come",
      text: 'It was set for $when, and that has passed.',
      yes: 'Save without it',
      no: 'Change it',
    );
    return sure;
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _form.date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) _form.pickDate(picked);
  }

  Future<void> _pickLastDay() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _form.lastDay ?? _form.date,
      firstDate: _form.date,
      lastDate: DateTime(2100),
      helpText: 'Last day off',
    );
    if (picked != null) _form.pickLastDay(picked);
  }

  Future<void> _pickStart() async {
    final picked = await pickMinute(context, _form.start);
    if (picked != null) _form.pickStart(picked);
  }

  Future<void> _pickEnd() async {
    final picked = await pickMinute(context, _form.end ?? _form.start + 60);
    if (picked != null) _form.pickEnd(picked);
  }

  Future<void> _editKinds(Future<List<PlanKind>> Function() editKinds) async {
    closeKeyboard();
    final kinds = await editKinds();
    if (mounted) _form.setKinds(kinds);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: coveredBottom(context)),
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
      child: ListenableBuilder(
        listenable: _form,
        builder: (context, _) => _fields(context),
      ),
    ),
  );

  Widget _fields(BuildContext context) {
    final theme = Theme.of(context);
    final isNew = _form.item == null;
    final isDayOff = _form.kind.isDayOff;
    return Column(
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
        _kinds(),
        if (isDayOff) ...[
          const SizedBox(height: 8),
          Text(
            'Classes are off then, and their reminders stay quiet.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ],
        const SizedBox(height: 16),
        ..._when(context),
        if (!isDayOff) ...[
          const SizedBox(height: 16),
          ReminderFields(
            key: _reminder,
            before: _form.remindBefore,
            alarm: _form.alarm,
            allDay: _form.allDay,
            next: _form.nextReminder,
            late: _form.lateReminder,
            now: _form.now,
            closest: _form.closestReminder,
            onChanged: (before, alarm) =>
                _form.pickReminder(before, alarm: alarm),
          ),
        ],
        if (_form.subjects.isNotEmpty) ...[
          const SizedBox(height: 16),
          SubjectField(
            subjects: _form.subjects,
            picked: _form.subjectId,
            label: isDayOff ? 'Which classes' : 'Subject',
            none: isDayOff ? 'All of them' : 'None',
            onPicked: _form.pickSubject,
          ),
        ],
        if (!isDayOff) ...[const SizedBox(height: 16), _notebook()],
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
        FormButtons(
          onSave: _save,
          onDelete: isNew
              ? null
              : () => Navigator.pop(context, const DeletePlan()),
        ),
      ],
    );
  }

  Widget _kinds() => Wrap(
    spacing: 8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      for (final kind in _form.kinds)
        ChoiceChip(
          avatar: CircleAvatar(backgroundColor: Color(kind.color), radius: 6),
          label: Text(kind.label),
          selected: kind == _form.kind,
          onSelected: (_) => _form.pickKind(kind),
        ),
      if (widget.editKinds case final editKinds?)
        IconButton(
          tooltip: 'Edit kinds',
          onPressed: () => _editKinds(editKinds),
          icon: const Icon(LucideIcons.pencil, size: 20),
        ),
    ],
  );

  /// The day, the times and how it repeats.
  List<Widget> _when(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final lastDay = _form.lastDay;
    return [
      PickField(
        label: 'Date',
        icon: LucideIcons.calendar,
        text: localizations.formatFullDate(_form.date),
        onTap: _pickDate,
      ),
      // A break is many days off in a row.
      if (_form.kind.isDayOff &&
          _form.allDay &&
          (_form.repeat == null || lastDay != null)) ...[
        const SizedBox(height: 16),
        PickField(
          label: 'Last day',
          icon: LucideIcons.calendarRange,
          text: localizations.formatFullDate(lastDay ?? _form.date),
          helper: lastDay == null ? 'For more days, pick the last one.' : null,
          onTap: _pickLastDay,
          onClear: lastDay == null ? null : () => _form.pickLastDay(null),
          clearLabel: 'This day only',
        ),
      ],
      const SizedBox(height: 4),
      SwitchListTile(
        contentPadding: EdgeInsets.zero,
        title: const Text('All day'),
        value: _form.allDay,
        onChanged: _form.setAllDay,
      ),
      const SizedBox(height: 4),
      if (!_form.allDay) ...[
        EvenRow(
          spacing: 12,
          children: [
            PickField(
              label: 'Starts',
              text: minuteText(context, _form.start),
              onTap: _pickStart,
            ),
            PickField(
              key: _ends,
              label: 'Ends',
              text: switch (_form.end) {
                null => 'No end',
                final end => minuteText(context, end),
              },
              helper: _form.endsNextDay ? 'The next day' : null,
              problem: switch (_form.endProblem) {
                EndProblem.sameTime => 'It ends when it starts.',
                EndProblem.before =>
                  "That's before it starts. Check AM and PM.",
                null => null,
              },
              onTap: _pickEnd,
              onClear: _form.end == null ? null : () => _form.pickEnd(null),
              clearLabel: 'No end',
            ),
          ],
        ),
        const SizedBox(height: 16),
      ],
      // With a last day picked, that's how it repeats.
      if (lastDay == null) _RepeatFields(form: _form, untilKey: _until),
    ];
  }

  Widget _notebook() => DropdownButtonFormField<String?>(
    initialValue: _form.notebookId,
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
          child: Text(notebook.title, overflow: TextOverflow.ellipsis),
        ),
    ],
    onTap: closeKeyboard,
    onChanged: _form.pickNotebook,
  );
}

/// How often an entry repeats: never, or every so many days, weeks, months
/// or years, on chosen weekdays, until a date.
class _RepeatFields extends StatelessWidget {
  const _RepeatFields({required this.form, required this.untilKey});

  final PlanItemForm form;

  /// Of the field for the last day.
  final Key untilKey;

  Future<void> _pickUntil(BuildContext context) async {
    final first = form.firstDate;
    final until = form.repeat?.until;
    final picked = await showDatePicker(
      context: context,
      initialDate: until == null
          ? DateTime(first.year, first.month + 4, first.day)
          : until.isBefore(first)
          ? first
          : until,
      firstDate: first,
      lastDate: DateTime(2100),
      helpText: 'Repeat until',
    );
    if (picked != null) form.pickUntil(picked);
  }

  @override
  Widget build(BuildContext context) {
    final repeat = form.repeat;
    final localizations = MaterialLocalizations.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DropdownButtonFormField<RepeatEvery?>(
          key: const ValueKey('repeat'),
          initialValue: repeat?.every,
          isExpanded: true,
          decoration: InputDecoration(
            labelText: 'Repeats',
            prefixIcon: const Icon(LucideIcons.repeat),
            helperText: repeat?.describe(form.date),
            helperMaxLines: 3,
          ),
          items: [
            const DropdownMenuItem(value: null, child: Text("Doesn't repeat")),
            for (final every in RepeatEvery.values)
              DropdownMenuItem(value: every, child: Text('Every ${every.one}')),
          ],
          onTap: closeKeyboard,
          onChanged: form.pickEvery,
        ),
        if (repeat != null) ...[
          const SizedBox(height: 8),
          Row(
            children: [
              const Expanded(child: Text('Every')),
              IconButton(
                tooltip: 'Fewer',
                onPressed: repeat.interval > 1
                    ? () => form.pickInterval(repeat.interval - 1)
                    : null,
                icon: const Icon(LucideIcons.minus),
              ),
              SizedBox(
                // Wide enough for any, so the buttons stay where they are.
                width: MediaQuery.textScalerOf(context).scale(76),
                child: Text(
                  repeat.interval == 1
                      ? '1 ${repeat.every.one}'
                      : '${repeat.interval} ${repeat.every.many}',
                  textAlign: TextAlign.center,
                ),
              ),
              IconButton(
                tooltip: 'More',
                onPressed: repeat.interval < Repeat.maxInterval
                    ? () => form.pickInterval(repeat.interval + 1)
                    : null,
                icon: const Icon(LucideIcons.plus),
              ),
            ],
          ),
          if (repeat.every == RepeatEvery.week) ...[
            const SizedBox(height: 8),
            WeekdayChoice(
              picked: repeat.daysOfWeek(form.date),
              onChanged: (day, _) => form.toggleWeekday(day),
            ),
          ],
          const SizedBox(height: 16),
          PickField(
            key: untilKey,
            label: 'Until',
            icon: LucideIcons.calendarRange,
            text: switch (repeat.until) {
              null => 'No end',
              final until => localizations.formatMediumDate(until),
            },
            problem: form.stopsBeforeStart
                ? "That's before it first happens, on "
                      '${localizations.formatMediumDate(form.firstDate)}.'
                : null,
            onTap: () => _pickUntil(context),
            onClear: repeat.until == null ? null : () => form.pickUntil(null),
            clearLabel: 'No end',
          ),
        ],
      ],
    );
  }
}
