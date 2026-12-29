import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/class_schedule.dart';
import '../../core/ask.dart';
import '../../core/even.dart';
import '../../core/form_buttons.dart';
import '../../core/keyboard.dart';
import '../../core/layout/window_size.dart';
import '../../core/name_field.dart';
import '../../core/pick_field.dart';
import '../../core/problem_text.dart';
import '../../core/sheet.dart';
import '../../core/time_text.dart';
import '../../core/unsaved_form.dart';
import '../../core/weekday_choice.dart';
import 'meeting_text.dart';

/// What was done to a class in [showClassSheet]: saved as [saved], or
/// [deleted].
class ClassEdit {
  const ClassEdit({this.saved, this.deleted = false});

  final ScheduleClass? saved;
  final bool deleted;
}

/// Opens [each] to change its name, code, teacher, color and times. Asks
/// before it's saved at the same time as any of [others], and before what's
/// changed is lost. Null if the user closed it without saving.
Future<ClassEdit?> showClassSheet(
  BuildContext context,
  ScheduleClass each, {
  List<ScheduleClass> others = const [],
}) => showSheet<ClassEdit>(
  context,
  builder: (context) => _ClassSheet(each: each, others: others),
);

class _ClassSheet extends StatefulWidget {
  const _ClassSheet({required this.each, required this.others});

  final ScheduleClass each;
  final List<ScheduleClass> others;

  @override
  State<_ClassSheet> createState() => _ClassSheetState();
}

class _ClassSheetState extends State<_ClassSheet> {
  late final _name = TextEditingController(text: widget.each.name);
  late final _code = TextEditingController(text: widget.each.code);
  late final _teacher = TextEditingController(text: widget.each.teacher);
  late int _color = widget.each.color;
  late final _meetings = [
    for (final meeting in widget.each.meetings) _MeetingDraft(meeting),
  ];

  /// Whether to say what's still missing: not before the user is done, but at
  /// once for a class that was left unfinished.
  late bool _tried =
      !_isNew && widget.each.meetings.any((meeting) => !meeting.isComplete);
  final _nameField = GlobalKey();

  /// The class as the form had it at first.
  late final ScheduleClass _before;

  @override
  void initState() {
    super.initState();
    _before = _entered;
  }

  /// The class as the form has it now.
  ScheduleClass get _entered => widget.each.copyWith(
    name: _name.text.trim(),
    code: _code.text.trim(),
    teacher: _teacher.text.trim(),
    color: _color,
    meetings: [for (final meeting in _meetings) meeting.meeting],
  );

  bool get _isNew => widget.each.id.isEmpty;

  /// A code is a name too: a photo may have nothing else.
  bool get _needsName => _name.text.trim().isEmpty && _code.text.trim().isEmpty;

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _teacher.dispose();
    for (final meeting in _meetings) {
      meeting.dispose();
    }
    super.dispose();
  }

  /// Saves the class, or brings what's missing or wrong into view. Asks first
  /// if it's now at the same time as another.
  Future<void> _save() async {
    final wrong = _needsName
        ? _nameField
        : _meetings
              .where((draft) => !draft.meeting.isComplete)
              .firstOrNull
              ?.key;
    if (wrong != null) {
      closeKeyboard();
      setState(() => _tried = true);
      // Once it says so, as that takes room.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final context = wrong.currentContext;
        if (context == null) return;
        Scrollable.ensureVisible(
          context,
          alignment: 0.5,
          duration: const Duration(milliseconds: 200),
        );
      });
      return;
    }
    final saved = _entered;
    // Not those the user knows of already.
    final known = {
      if (!_isNew)
        for (final (other, meeting) in _before.clashesWith(widget.others))
          (other.id, meeting),
    };
    final clashes = [
      for (final (other, meeting) in saved.clashesWith(widget.others))
        if (!known.contains((other.id, meeting))) (other, meeting),
    ];
    if (clashes.isNotEmpty) {
      closeKeyboard();
      final sure = await ask(
        context,
        title: 'Two classes at the same time?',
        text: [
          'These are on then too:',
          for (final (other, meeting) in clashes.take(_mostClashes))
            '${other.id == saved.id ? 'This class' : other.title}, '
                '${describeMeeting(context, meeting.copyWith(room: ''))}',
          if (clashes.length > _mostClashes)
            'And ${clashes.length - _mostClashes} more',
        ].join('\n'),
        yes: 'Save anyway',
        no: 'Change it',
      );
      if (!sure || !mounted) return;
    }
    Navigator.pop(context, ClassEdit(saved: saved));
  }

  /// The most classes at the same time to name.
  static const _mostClashes = 4;

  Future<void> _delete() async {
    final sure = await ask(
      context,
      title: 'Delete this class?',
      text:
          'It goes from this schedule. If your classes are in your calendar, '
          'tap Update afterwards and it goes from there too.',
      yes: 'Delete',
    );
    if (sure && mounted) {
      Navigator.pop(context, const ClassEdit(deleted: true));
    }
  }

  @override
  Widget build(BuildContext context) => UnsavedForm<ClassEdit>(
    isChanged: () => _entered != _before,
    child: _form(context),
  );

  Widget _form(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: coveredBottom(context)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _isNew ? 'New class' : 'Edit class',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            NameField(
              key: _nameField,
              controller: _name,
              color: _color,
              onColor: (color) => setState(() => _color = color),
              colorTitle: 'Class color',
              autofocus: _isNew,
              maxLength: ScheduleClass.maxNameLength,
              capitalization: TextCapitalization.words,
              hint: 'Such as Data Structures',
              problem: _tried && _needsName
                  ? 'Type the name of the class.'
                  : null,
              onChanged: (_) => _tried ? setState(() {}) : null,
            ),
            const SizedBox(height: 16),
            EvenRow.fields(
              children: [
                TextField(
                  controller: _code,
                  maxLength: ScheduleClass.maxCodeLength,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Code',
                    hintText: 'IT 101',
                    counterText: '',
                  ),
                  onChanged: (_) => _tried ? setState(() {}) : null,
                ),
                TextField(
                  controller: _teacher,
                  maxLength: ScheduleClass.maxTeacherLength,
                  textCapitalization: TextCapitalization.words,
                  decoration: const InputDecoration(
                    labelText: 'Teacher',
                    counterText: '',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('When it meets', style: theme.textTheme.titleMedium),
            const SizedBox(height: 4),
            for (var i = 0; i < _meetings.length; i++)
              _MeetingEditor(
                key: _meetings[i].key,
                draft: _meetings[i],
                tried: _tried,
                onChanged: () => setState(() {}),
                onRemove: () => setState(() => _meetings.removeAt(i).dispose()),
              ),
            if (_meetings.length < ScheduleClass.maxMeetings)
              Align(
                alignment: Alignment.centerLeft,
                child: OutlinedButton.icon(
                  icon: const Icon(LucideIcons.plus),
                  label: Text(
                    _meetings.isEmpty ? 'Add a time' : 'Add another time',
                  ),
                  onPressed: () => setState(
                    () => _meetings.add(
                      _MeetingDraft(
                        _meetings.lastOrNull?.meeting.copyWith(weekdays: {}) ??
                            const ClassMeeting(
                              weekdays: {},
                              start: 8 * 60,
                              end: 9 * 60 + 30,
                            ),
                      ),
                    ),
                  ),
                ),
              ),
            const SizedBox(height: 16),
            FormButtons(onSave: _save, onDelete: _isNew ? null : _delete),
          ],
        ),
      ),
    );
  }
}

/// A time a class meets, as it's being changed.
class _MeetingDraft {
  _MeetingDraft(ClassMeeting meeting)
    : meeting = meeting,
      room = TextEditingController(text: meeting.room);

  /// Of what shows it, to bring it into view.
  final key = GlobalKey();
  ClassMeeting meeting;
  final TextEditingController room;

  void dispose() => room.dispose();
}

class _MeetingEditor extends StatelessWidget {
  const _MeetingEditor({
    super.key,
    required this.draft,
    required this.tried,
    required this.onChanged,
    required this.onRemove,
  });

  final _MeetingDraft draft;

  /// Whether the user has tried to save it, and missing days are told.
  final bool tried;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  /// The room at the sides of its card, and of a row in it that ends in a
  /// button, which has 12 of its own there.
  static const _sides = EdgeInsets.symmetric(horizontal: 12);
  static const _sidesWithButton = EdgeInsetsDirectional.only(start: 12);

  Future<void> _pickStart(BuildContext context) async {
    final at = await pickMinute(context, draft.meeting.start);
    if (at == null) return;
    // Keeps the class as long as it was.
    final ClassMeeting(:start, :end) = draft.meeting;
    draft.meeting = draft.meeting.copyWith(
      start: at,
      end: math.min(at + (end > start ? end - start : 90), minutesInDay),
    );
    onChanged();
  }

  Future<void> _pickEnd(BuildContext context) async {
    final at = await pickMinute(context, draft.meeting.end);
    if (at == null) return;
    // Midnight is the end of the day, not its beginning.
    draft.meeting = draft.meeting.copyWith(end: at == 0 ? minutesInDay : at);
    onChanged();
  }

  @override
  Widget build(BuildContext context) {
    final meeting = draft.meeting;
    final times = EvenRow.fields(
      children: [
        PickField(
          label: 'Starts',
          text: minuteText(context, meeting.start),
          onTap: () => _pickStart(context),
        ),
        PickField(
          label: 'Ends',
          text: minuteText(context, meeting.end),
          problem: meeting.end > meeting.start
              ? null
              : "That's not after it starts. Check AM and PM.",
          onTap: () => _pickEnd(context),
        ),
      ],
    );
    final room = Row(
      children: [
        Expanded(
          child: TextField(
            controller: draft.room,
            maxLength: ClassMeeting.maxRoomLength,
            textCapitalization: TextCapitalization.characters,
            decoration: const InputDecoration(
              labelText: 'Room',
              counterText: '',
            ),
            onChanged: (room) =>
                draft.meeting = draft.meeting.copyWith(room: room),
          ),
        ),
        const SizedBox(width: 4),
        IconButton(
          tooltip: 'Remove this time',
          icon: const Icon(LucideIcons.x),
          onPressed: onRemove,
        ),
      ],
    );
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: _sides,
              child: WeekdayChoice(
                picked: meeting.weekdays,
                onChanged: (day, on) {
                  final days = draft.meeting.weekdays;
                  draft.meeting = draft.meeting.copyWith(
                    weekdays: on ? {...days, day} : ({...days}..remove(day)),
                  );
                  onChanged();
                },
              ),
            ),
            if (tried && meeting.weekdays.isEmpty)
              const Padding(
                padding: EdgeInsets.fromLTRB(12, 8, 12, 0),
                child: ProblemText('Pick the days it meets.'),
              ),
            const SizedBox(height: 16),
            LayoutBuilder(
              // Beside the times there'd be no room to type it on a phone.
              builder: (context, constraints) =>
                  constraints.maxWidth - _sides.horizontal <
                      MediaQuery.textScalerOf(context).scale(440)
                  ? Column(
                      spacing: 16,
                      children: [
                        Padding(padding: _sides, child: times),
                        Padding(padding: _sidesWithButton, child: room),
                      ],
                    )
                  : Padding(
                      padding: _sidesWithButton,
                      child: Row(
                        spacing: 12,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(child: times),
                          Expanded(child: room),
                        ],
                      ),
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
