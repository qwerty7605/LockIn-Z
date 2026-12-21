import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/notebook.dart';
import '../../../domain/models/plan_item.dart';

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

/// Opens the form for a new entry on [day], or for [item].
Future<PlanEdit?> showPlanItemSheet(
  BuildContext context, {
  PlanItem? item,
  required DateTime day,
  required List<Notebook> notebooks,
}) => showModalBottomSheet<PlanEdit>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  useSafeArea: true,
  builder: (context) =>
      _PlanItemForm(item: item, day: day, notebooks: notebooks),
);

class _PlanItemForm extends StatefulWidget {
  const _PlanItemForm({
    required this.item,
    required this.day,
    required this.notebooks,
  });

  final PlanItem? item;
  final DateTime day;
  final List<Notebook> notebooks;

  @override
  State<_PlanItemForm> createState() => _PlanItemFormState();
}

class _PlanItemFormState extends State<_PlanItemForm> {
  late final TextEditingController _title;
  late final TextEditingController _note;
  late PlanKind _kind;
  late DateTime _date;
  late bool _allDay;
  late TimeOfDay _start;
  TimeOfDay? _end;
  late bool _repeatsWeekly;
  String? _notebookId;
  int? _remindBefore;

  @override
  void initState() {
    super.initState();
    final item = widget.item;
    _title = TextEditingController(text: item?.title ?? '');
    _note = TextEditingController(text: item?.note ?? '');
    _kind = item?.kind ?? PlanKind.study;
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
      _start = TimeOfDay(hour: isToday ? (now.hour + 1) % 24 : 9, minute: 0);
      _end = TimeOfDay(hour: (_start.hour + 1) % 24, minute: 0);
    }
    _allDay = item?.allDay ?? false;
    _repeatsWeekly = item?.repeatsWeekly ?? false;
    _notebookId = item?.notebookId;
    _remindBefore = item?.remindBefore?.inMinutes;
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

  void _save() {
    final startsAt = DateTime(
      _date.year,
      _date.month,
      _date.day,
      _allDay ? 0 : _start.hour,
      _allDay ? 0 : _start.minute,
    ).toUtc();
    DateTime? endsAt;
    if (!_allDay && _end != null) {
      final end = DateTime(
        _date.year,
        _date.month,
        _date.day,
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
    Navigator.pop(
      context,
      SavePlan(
        base.copyWith(
          title: _title.text,
          kind: _kind,
          startsAt: startsAt,
          endsAt: endsAt,
          allDay: _allDay,
          repeatsWeekly: _repeatsWeekly,
          notebookId: _notebookId,
          // Repeating entries aren't ticked off.
          done: _repeatsWeekly ? false : null,
          note: _note.text,
          remindBefore: _remindBefore == null
              ? null
              : Duration(minutes: _remindBefore!),
        ),
      ),
    );
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) setState(() => _date = picked);
  }

  Future<void> _pickTime({required bool end}) async {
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

  static String _reminderLabel(int? minutes) => switch (minutes) {
    null => 'No reminder',
    0 => 'When it starts',
    60 => '1 hour before',
    1440 => '1 day before',
    final m => '$m minutes before',
  };

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    final isNew = widget.item == null;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              isNew ? 'Add to planner' : 'Edit',
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _title,
              autofocus: isNew,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'What',
                hintText: 'Biology class, chapter 3 quiz…',
              ),
            ),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final kind in PlanKind.values)
                  ChoiceChip(
                    avatar: CircleAvatar(
                      backgroundColor: Color(kind.color),
                      radius: 6,
                    ),
                    label: Text(kind.label),
                    selected: kind == _kind,
                    onSelected: (_) => setState(() => _kind = kind),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(LucideIcons.calendar),
              title: Text(localizations.formatFullDate(_date)),
              onTap: _pickDate,
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('All day'),
              value: _allDay,
              onChanged: (value) => setState(() => _allDay = value),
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
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Every week'),
              subtitle: Text(
                'On ${localizations.formatFullDate(_date).split(',').first}s',
              ),
              value: _repeatsWeekly,
              onChanged: (value) => setState(() => _repeatsWeekly = value),
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<int?>(
              initialValue: _remindBefore,
              decoration: const InputDecoration(
                labelText: 'Reminder',
                prefixIcon: Icon(LucideIcons.bell),
              ),
              items: [
                for (final minutes in [null, ...PlanItem.reminderChoices])
                  DropdownMenuItem(
                    value: minutes,
                    child: Text(_reminderLabel(minutes)),
                  ),
              ],
              onChanged: (value) => setState(() => _remindBefore = value),
            ),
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
              onChanged: (value) => setState(() => _notebookId = value),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _note,
              minLines: 1,
              maxLines: 4,
              textCapitalization: TextCapitalization.sentences,
              decoration: const InputDecoration(
                labelText: 'Notes',
                hintText: 'Room, pages to read, what to bring…',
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
