import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/class_schedule.dart';
import '../../core/color_choice.dart';
import '../../core/keyboard.dart';
import '../../core/layout/window_size.dart';

/// What was done to a class in [showClassSheet]: saved as [saved], or
/// [deleted].
class ClassEdit {
  const ClassEdit({this.saved, this.deleted = false});

  final ScheduleClass? saved;
  final bool deleted;
}

/// Opens [each] to change its name, code, teacher, color and times. Null
/// if the user closed it without saving.
Future<ClassEdit?> showClassSheet(BuildContext context, ScheduleClass each) =>
    showModalBottomSheet<ClassEdit>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => _ClassSheet(each: each),
    );

class _ClassSheet extends StatefulWidget {
  const _ClassSheet({required this.each});

  final ScheduleClass each;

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

  bool get _isNew => widget.each.id.isEmpty;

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

  void _save() {
    Navigator.pop(
      context,
      ClassEdit(
        saved: widget.each.copyWith(
          name: _name.text.trim(),
          code: _code.text.trim(),
          teacher: _teacher.text.trim(),
          color: _color,
          meetings: [for (final meeting in _meetings) meeting.meeting],
        ),
      ),
    );
  }

  Future<void> _delete() async {
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this class?'),
        content: const Text(
          'It goes from the schedule. If the schedule is in your calendar, '
          'tap Update there afterwards.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if ((sure ?? false) && mounted) {
      Navigator.pop(context, const ClassEdit(deleted: true));
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.only(bottom: coveredBottom(context)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              _isNew ? 'New class' : 'Class',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _name,
                    autofocus: _isNew,
                    maxLength: ScheduleClass.maxNameLength,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Name',
                      hintText: 'Such as Data Structures',
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                ColorDot(
                  color: _color,
                  onTap: () async {
                    closeKeyboard();
                    final color = await showColorChoice(
                      context,
                      initial: _color,
                      title: 'Class color',
                    );
                    if (color != null) setState(() => _color = color);
                  },
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _code,
                    maxLength: ScheduleClass.maxCodeLength,
                    textCapitalization: TextCapitalization.characters,
                    decoration: const InputDecoration(
                      labelText: 'Code (optional)',
                      hintText: 'Such as IT 101',
                      counterText: '',
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    controller: _teacher,
                    maxLength: ScheduleClass.maxTeacherLength,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Teacher (optional)',
                      counterText: '',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text('When it meets', style: theme.textTheme.titleMedium),
            for (var i = 0; i < _meetings.length; i++)
              _MeetingEditor(
                key: ObjectKey(_meetings[i]),
                draft: _meetings[i],
                onChanged: () => setState(() {}),
                onRemove: () => setState(() => _meetings.removeAt(i).dispose()),
              ),
            if (_meetings.length < ScheduleClass.maxMeetings)
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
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
            const SizedBox(height: 12),
            Row(
              children: [
                if (!_isNew)
                  TextButton.icon(
                    icon: const Icon(LucideIcons.trash2),
                    label: const Text('Delete'),
                    onPressed: _delete,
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

/// A time a class meets, as it's being changed.
class _MeetingDraft {
  _MeetingDraft(ClassMeeting meeting)
    : meeting = meeting,
      room = TextEditingController(text: meeting.room);

  ClassMeeting meeting;
  final TextEditingController room;

  void dispose() => room.dispose();
}

class _MeetingEditor extends StatelessWidget {
  const _MeetingEditor({
    super.key,
    required this.draft,
    required this.onChanged,
    required this.onRemove,
  });

  final _MeetingDraft draft;
  final VoidCallback onChanged;
  final VoidCallback onRemove;

  static const _days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final meeting = draft.meeting;
    final localizations = MaterialLocalizations.of(context);
    String time(int minutes) => localizations.formatTimeOfDay(
      TimeOfDay(hour: minutes ~/ 60 % 24, minute: minutes % 60),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    Future<void> pick({required bool start}) async {
      closeKeyboard();
      final minutes = start ? meeting.start : meeting.end;
      final picked = await showTimePicker(
        context: context,
        initialTime: TimeOfDay(hour: minutes ~/ 60 % 24, minute: minutes % 60),
      );
      if (picked == null) return;
      final at = picked.hour * 60 + picked.minute;
      if (start) {
        // Keeps the class as long as it was.
        final length = meeting.end > meeting.start
            ? meeting.end - meeting.start
            : 90;
        draft.meeting = meeting.copyWith(
          start: at,
          end: (at + length).clamp(at + 5, minutesInDay),
        );
      } else {
        draft.meeting = meeting.copyWith(end: at == 0 ? minutesInDay : at);
      }
      onChanged();
    }

    final wrongTime = meeting.end <= meeting.start;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 6),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 8, 4, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (var day = 1; day <= 7; day++)
                        FilterChip(
                          label: Text(_days[day - 1]),
                          visualDensity: VisualDensity.compact,
                          selected: meeting.weekdays.contains(day),
                          onSelected: (on) {
                            final days = draft.meeting.weekdays;
                            draft.meeting = draft.meeting.copyWith(
                              weekdays: on
                                  ? {...days, day}
                                  : ({...days}..remove(day)),
                            );
                            onChanged();
                          },
                        ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Remove this time',
                  icon: const Icon(LucideIcons.x),
                  onPressed: onRemove,
                ),
              ],
            ),
            if (meeting.weekdays.isEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'Pick the days it meets.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) {
                final times = [
                  OutlinedButton(
                    onPressed: () => pick(start: true),
                    child: Text(time(meeting.start)),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Text('to'),
                  ),
                  OutlinedButton(
                    onPressed: () => pick(start: false),
                    child: Text(time(meeting.end % minutesInDay)),
                  ),
                ];
                final room = TextField(
                  controller: draft.room,
                  maxLength: ClassMeeting.maxRoomLength,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: 'Room',
                    counterText: '',
                    isDense: true,
                  ),
                  onChanged: (room) =>
                      draft.meeting = draft.meeting.copyWith(room: room),
                );
                // Beside the times there'd be no room to type it on a phone.
                final narrow =
                    constraints.maxWidth <
                    MediaQuery.textScalerOf(context).scale(400);
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: narrow
                      ? Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: times,
                            ),
                            const SizedBox(height: 8),
                            room,
                          ],
                        )
                      : Row(
                          children: [
                            ...times,
                            const SizedBox(width: 12),
                            Expanded(child: room),
                          ],
                        ),
                );
              },
            ),
            if (wrongTime)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  'It has to end after it starts.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: theme.colorScheme.error,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
