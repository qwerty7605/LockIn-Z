import 'dart:async';
import 'dart:math' as math;

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/class_schedule.dart';
import '../../alarms/widgets/alarm_switch.dart';
import '../../alarms/widgets/late_words.dart';
import '../../alarms/widgets/reminder_fields.dart';
import '../../core/ask.dart';
import '../../core/color_choice.dart';
import '../../core/form_buttons.dart';
import '../../core/layout/window_size.dart';
import '../../core/pick_field.dart';
import '../../core/screen_title.dart';
import '../../core/sheet.dart';
import '../../core/time_text.dart';
import '../view_models/schedule_view_model.dart';
import 'class_sheet.dart';
import 'picture_tab.dart';

/// Makes a picture of the user's class schedule from a photo of their
/// study load, and can put the classes in the planner.
class ScheduleScreen extends StatelessWidget {
  const ScheduleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ScheduleViewModel>();
    final schedule = viewModel.schedule;
    // The classes and the picture at once where both fit, as on tablets.
    final window = MediaQuery.sizeOf(context);
    final wide = window.width >= 760 && window.height >= 600;
    final body = switch ((viewModel.isLoading, schedule)) {
      (true, _) => const Center(child: CircularProgressIndicator()),
      (false, null) => const _Start(),
      (false, final ClassSchedule schedule) when wide => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: math.max(360, window.width * 0.3),
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              removeRight: true,
              child: _Classes(schedule: schedule),
            ),
          ),
          const VerticalDivider(width: 1),
          Expanded(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              removeLeft: true,
              child: PictureTab(schedule: schedule),
            ),
          ),
        ],
      ),
      (false, final ClassSchedule schedule) => TabBarView(
        children: [
          _Classes(schedule: schedule),
          PictureTab(schedule: schedule),
        ],
      ),
    };
    final tabs = schedule != null && !wide;
    final scaffold = Scaffold(
      appBar: AppBar(
        title: const ScreenTitle('Class schedule'),
        actions: [if (schedule != null) _ScheduleMenu(viewModel: viewModel)],
        bottom: switch ((tabs, viewModel.isBusy)) {
          (true, final busy) => PreferredSize(
            preferredSize: const Size.fromHeight(52),
            child: Column(
              children: [
                const TabBar(
                  tabs: [
                    Tab(text: 'Classes'),
                    Tab(text: 'Picture'),
                  ],
                ),
                SizedBox(
                  height: 4,
                  child: busy ? const LinearProgressIndicator() : null,
                ),
              ],
            ),
          ),
          (false, true) => const PreferredSize(
            preferredSize: Size.fromHeight(4),
            child: LinearProgressIndicator(),
          ),
          _ => null,
        },
      ),
      body: body,
    );
    return tabs ? DefaultTabController(length: 2, child: scaffold) : scaffold;
  }
}

enum _MenuAction { create, delete }

class _ScheduleMenu extends StatelessWidget {
  const _ScheduleMenu({required this.viewModel});

  final ScheduleViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final shown = viewModel.schedule;
    return PopupMenuButton<Object>(
      tooltip: 'Schedules',
      icon: const Icon(LucideIcons.ellipsisVertical),
      onSelected: (choice) async {
        switch (choice) {
          case final String id:
            viewModel.show(id);
          case _MenuAction.create:
            await viewModel.create();
          case _MenuAction.delete:
            await _delete(context, viewModel);
        }
      },
      itemBuilder: (context) => [
        if (viewModel.schedules.length > 1) ...[
          for (final schedule in viewModel.schedules)
            CheckedPopupMenuItem<Object>(
              value: schedule.id,
              checked: schedule.id == shown?.id,
              child: Text(
                schedule.title.isEmpty ? 'Untitled schedule' : schedule.title,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          const PopupMenuDivider(),
        ],
        const PopupMenuItem(
          value: _MenuAction.create,
          child: ListTile(
            leading: Icon(LucideIcons.plus),
            title: Text('New schedule'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
        const PopupMenuItem(
          value: _MenuAction.delete,
          child: ListTile(
            leading: Icon(LucideIcons.trash2),
            title: Text('Delete this schedule'),
            contentPadding: EdgeInsets.zero,
          ),
        ),
      ],
    );
  }

  static Future<void> _delete(
    BuildContext context,
    ScheduleViewModel viewModel,
  ) async {
    final inPlanner = viewModel.schedule?.isInPlanner ?? false;
    final sure = await ask(
      context,
      title: 'Delete this schedule?',
      text: inPlanner
          ? 'Its classes are removed from your calendar too.'
          : "Its classes and its picture's design are deleted.",
      yes: 'Delete',
    );
    if (sure) await viewModel.deleteSchedule();
  }
}

/// The ways to start: a photo, a picture, pasted text, or typing.
class _Start extends StatelessWidget {
  const _Start();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (context.watch<ScheduleViewModel>().isBusy) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(
              'Reading your study load…',
              style: theme.textTheme.titleMedium,
            ),
          ],
        ),
      );
    }
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24) + MediaQuery.paddingOf(context),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Icon(
                LucideIcons.calendarRange,
                size: 56,
                color: theme.colorScheme.primary,
              ),
              const SizedBox(height: 16),
              Text(
                'Make a picture of your class schedule',
                textAlign: TextAlign.center,
                style: theme.textTheme.headlineSmall,
              ),
              const SizedBox(height: 8),
              Text(
                'Take a photo of your study load or enrolment form. LockIn Z '
                'reads it on your ${deviceName(context)}, even offline. Then '
                'check the classes, pick a design, and save the picture.',
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: theme.colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 24),
              FilledButton.icon(
                icon: const Icon(LucideIcons.camera),
                label: const Text('Take a photo'),
                onPressed: () => _readPhoto(context, PhotoSource.camera),
              ),
              const SizedBox(height: 8),
              FilledButton.tonalIcon(
                icon: const Icon(LucideIcons.image),
                label: const Text('Choose a picture'),
                onPressed: () => _readPhoto(context, PhotoSource.gallery),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                icon: const Icon(LucideIcons.clipboardPaste),
                label: const Text('Paste text'),
                onPressed: () => _pasteText(context),
              ),
              const SizedBox(height: 8),
              TextButton.icon(
                icon: const Icon(LucideIcons.pencil),
                label: const Text('Type it in'),
                onPressed: () => _addClass(context),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The schedule's name, its place in the planner, and its classes.
class _Classes extends StatefulWidget {
  const _Classes({required this.schedule});

  final ClassSchedule schedule;

  @override
  State<_Classes> createState() => _ClassesState();
}

class _ClassesState extends State<_Classes> {
  late final _title = TextEditingController(text: widget.schedule.title);

  @override
  void didUpdateWidget(_Classes oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Another schedule shown.
    if (oldWidget.schedule.id != widget.schedule.id) {
      _title.text = widget.schedule.title;
    }
  }

  @override
  void dispose() {
    _title.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.read<ScheduleViewModel>();
    final schedule = widget.schedule;
    final theme = Theme.of(context);
    final unfinished = context.select<ScheduleViewModel, int>(
      (viewModel) => viewModel.unfinished,
    );
    return ListView(
      // Nothing is left under the phone's own bars.
      padding:
          const EdgeInsets.only(top: 16, bottom: 32) +
          MediaQuery.paddingOf(context),
      children: [
        Padding(
          padding: _sides,
          child: TextField(
            controller: _title,
            maxLength: ClassSchedule.maxTitleLength,
            decoration: const InputDecoration(
              labelText: 'Name',
              hintText: 'Such as First semester 2026–2027',
              counterText: '',
            ),
            onChanged: viewModel.setTitle,
          ),
        ),
        const SizedBox(height: 12),
        _PlannerCard(schedule: schedule),
        if (unfinished > 0) ...[
          const SizedBox(height: 12),
          Card(
            margin: _sides,
            color: theme.colorScheme.errorContainer,
            child: ListTile(
              leading: Icon(
                LucideIcons.triangleAlert,
                color: theme.colorScheme.onErrorContainer,
              ),
              title: Text(
                unfinished == 1
                    ? 'A class needs a day or a time'
                    : '$unfinished classes need a day or a time',
                style: TextStyle(color: theme.colorScheme.onErrorContainer),
              ),
              subtitle: Text(
                'Tap one to fix it.',
                style: TextStyle(color: theme.colorScheme.onErrorContainer),
              ),
            ),
          ),
        ],
        const SizedBox(height: 16),
        Padding(
          padding: rowWithButton,
          child: Row(
            children: [
              Expanded(
                child: Text(
                  schedule.classes.isEmpty
                      ? 'No classes yet'
                      : schedule.classes.length == 1
                      ? '1 class'
                      : '${schedule.classes.length} classes',
                  style: theme.textTheme.titleMedium,
                ),
              ),
              PopupMenuButton<PhotoSource?>(
                tooltip: 'Add from a photo or text',
                icon: const Icon(LucideIcons.scanText),
                onSelected: (source) => source == null
                    ? _pasteText(context)
                    : _readPhoto(context, source),
                itemBuilder: (context) => const [
                  PopupMenuItem(
                    value: PhotoSource.camera,
                    child: ListTile(
                      leading: Icon(LucideIcons.camera),
                      title: Text('Take a photo'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  PopupMenuItem(
                    value: PhotoSource.gallery,
                    child: ListTile(
                      leading: Icon(LucideIcons.image),
                      title: Text('Choose a picture'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                  PopupMenuItem(
                    child: ListTile(
                      leading: Icon(LucideIcons.clipboardPaste),
                      title: Text('Paste text'),
                      contentPadding: EdgeInsets.zero,
                    ),
                  ),
                ],
              ),
              IconButton(
                tooltip: 'Add a class',
                icon: const Icon(LucideIcons.plus),
                onPressed: () => _addClass(context),
              ),
            ],
          ),
        ),
        for (final each in schedule.classes)
          _ClassTile(each: each, key: ValueKey(each.id)),
        if (schedule.classes.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24) + _sides,
            child: Text(
              'Add classes from a photo of your study load, from pasted '
              'text, or one at a time with +.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
      ],
    );
  }
}

/// The sides of what isn't a row, which has them of its own.
const _sides = EdgeInsets.symmetric(horizontal: 16);

/// Whether the classes are in the planner, and buttons to change that.
class _PlannerCard extends StatelessWidget {
  const _PlannerCard({required this.schedule});

  final ClassSchedule schedule;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.read<ScheduleViewModel>();
    final remindersLate = context.select<ScheduleViewModel, bool>(
      (viewModel) => viewModel.remindersLate,
    );
    final localizations = MaterialLocalizations.of(context);
    if (!schedule.isInPlanner) {
      return Card(
        margin: _sides,
        child: ListTile(
          leading: const Icon(LucideIcons.calendarPlus),
          title: const Text('Add classes to your calendar'),
          subtitle: const Text('Every week, with a reminder if you like'),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: schedule.meetings.isEmpty
              ? null
              : () => _addToPlanner(context, viewModel),
        ),
      );
    }
    final first = schedule.firstDay;
    final last = schedule.lastDay;
    return Card(
      margin: _sides,
      child: Padding(
        // The buttons have 12 of their own beside their words.
        padding: const EdgeInsets.fromLTRB(16, 12, 4, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Row(
                children: [
                  const Icon(LucideIcons.calendarCheck),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Text(
                      first != null && last != null
                          ? 'In your calendar, '
                                '${localizations.formatMediumDate(first)} to '
                                '${localizations.formatMediumDate(last)}'
                          : 'In your calendar',
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: AlarmSwitch(
                title: 'Alarm before each class',
                subtitle: schedule.alarm
                    ? '${reminderText(schedule.remindBefore)}, until you stop '
                          'it.'
                    : 'Rings until you stop it, even with the app closed.',
                value: schedule.alarm,
                onChanged: viewModel.setAlarm,
              ),
            ),
            if (remindersLate)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(LucideIcons.bellRing),
                title: Text(lateTitle(rings: schedule.alarm)),
                subtitle: Text(lateText(context, rings: schedule.alarm)),
                trailing: TextButton(
                  onPressed: viewModel.allowExactReminders,
                  child: const Text('Allow'),
                ),
              ),
            OverflowBar(
              alignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => _removeFromPlanner(context, viewModel),
                  child: const Text('Remove'),
                ),
                TextButton(
                  onPressed: () => _addToPlanner(context, viewModel),
                  child: const Text('Change'),
                ),
                TextButton(
                  onPressed: () => _tryOrTell(context, () async {
                    final count = await viewModel.updatePlanner();
                    return 'Updated the calendar: $count '
                        '${count == 1 ? 'class time' : 'class times'}.';
                  }, "Couldn't update the calendar."),
                  child: const Text('Update'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A class, its times and room; tapping it opens it to change.
class _ClassTile extends StatelessWidget {
  const _ClassTile({super.key, required this.each});

  final ScheduleClass each;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final unfinished =
        each.meetings.isEmpty ||
        each.meetings.any((meeting) => !meeting.isComplete);
    final times = [
      for (final meeting in each.meetings) describeMeeting(context, meeting),
    ];
    final title = each.title.isEmpty ? 'Untitled class' : each.title;
    return Card(
      margin: const EdgeInsets.symmetric(vertical: 4) + _sides,
      child: ListTile(
        leading: ColorDot(color: each.color, size: 28),
        title: Text(
          each.code.isNotEmpty && each.name.isNotEmpty
              ? '$title · ${each.code}'
              : title,
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
        ),
        subtitle: Text(
          times.isEmpty ? 'No time yet' : times.join('\n'),
          style: theme.textTheme.bodySmall,
        ),
        trailing: unfinished
            ? Icon(
                LucideIcons.triangleAlert,
                color: theme.colorScheme.error,
                semanticLabel: 'Needs a day or time',
              )
            : null,
        onTap: () => _editClass(context, each),
      ),
    );
  }
}

/// "Mon, Thu · 7:30–9:00 AM · CON101A", or what's still missing.
String describeMeeting(BuildContext context, ClassMeeting meeting) {
  String time(int minute) => minuteText(context, minute);
  const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  return [
    if (meeting.weekdays.isEmpty)
      'No day'
    else
      [for (final day in meeting.days) names[day - 1]].join(', '),
    if (meeting.end > meeting.start)
      '${time(meeting.start)}–${time(meeting.end)}'
    else
      'No time',
    if (meeting.room.isNotEmpty) meeting.room,
  ].join(' · ');
}

Future<void> _readPhoto(BuildContext context, PhotoSource source) async {
  final viewModel = context.read<ScheduleViewModel>();
  final messenger = ScaffoldMessenger.of(context);
  try {
    final found = await viewModel.readPhoto(source);
    if (found == null) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          found.found == 0
              ? 'No classes found. Try a sharper photo taken straight on, '
                    'or add them with +.'
              : _foundMessage(found),
        ),
      ),
    );
  } catch (error, stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stackTrace),
    );
    messenger.showSnackBar(
      const SnackBar(content: Text("Couldn't read the photo.")),
    );
  }
}

Future<void> _pasteText(BuildContext context) async {
  final viewModel = context.read<ScheduleViewModel>();
  final messenger = ScaffoldMessenger.of(context);
  final text = await showDialog<String>(
    context: context,
    builder: (context) => const _PasteDialog(),
  );
  if (text == null || text.trim().isEmpty) return;
  final found = await viewModel.readText(text);
  messenger.showSnackBar(
    SnackBar(
      content: Text(
        found.found == 0
            ? 'No classes found in the text. Add them with + instead.'
            : _foundMessage(found),
      ),
    ),
  );
}

String _foundMessage(Found found) {
  String classes(int count) => count == 1 ? '1 class' : '$count classes';
  return switch (found) {
    (found: final all, added: 0) =>
      'Found ${classes(all)}, all already in this schedule.',
    (found: final all, added: final added) when added < all =>
      'Found ${classes(all)}. Added the ${classes(added)} not here yet. '
          'Check that their days, times and rooms are right.',
    (found: final all, added: _) =>
      'Found ${classes(all)}. Check that the days, times and rooms are '
          'right.',
  };
}

class _PasteDialog extends StatefulWidget {
  const _PasteDialog();

  @override
  State<_PasteDialog> createState() => _PasteDialogState();
}

class _PasteDialogState extends State<_PasteDialog> {
  final _text = TextEditingController();

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Paste your schedule'),
    content: SizedBox(
      width: 480,
      child: TextField(
        controller: _text,
        autofocus: true,
        minLines: 6,
        maxLines: 12,
        decoration: const InputDecoration(
          hintText:
              'Copy it from your school\'s website, a class a line, such '
              'as:\nIT 101  Intro to Computing  MTh 7:30-9 am  CON101A',
        ),
      ),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(
        onPressed: () => Navigator.pop(context, _text.text),
        child: const Text('Read'),
      ),
    ],
  );
}

Future<void> _addClass(BuildContext context) async {
  final viewModel = context.read<ScheduleViewModel>();
  final added = await showClassSheet(context, viewModel.newClass());
  if (added case ClassEdit(:final saved?)) await viewModel.saveClass(saved);
}

Future<void> _editClass(BuildContext context, ScheduleClass each) async {
  final viewModel = context.read<ScheduleViewModel>();
  final edit = await showClassSheet(context, each);
  switch (edit) {
    case ClassEdit(deleted: true):
      await viewModel.deleteClass(each.id);
    case ClassEdit(:final saved?):
      await viewModel.saveClass(saved);
    case _:
  }
}

Future<void> _addToPlanner(
  BuildContext context,
  ScheduleViewModel viewModel,
) async {
  final ring = await viewModel.newOnesRing();
  if (!context.mounted) return;
  final choice = await showSheet<_PlannerChoice>(
    context,
    builder: (context) => _PlannerSheet(viewModel: viewModel, ring: ring),
  );
  if (choice == null || !context.mounted) return;
  await _tryOrTell(context, () async {
    final count = await viewModel.addToPlanner(
      firstDay: choice.first,
      lastDay: choice.last,
      remindBefore: choice.remindBefore,
      alarm: choice.alarm,
      makeSubjects: choice.makeSubjects,
    );
    return 'Added $count ${count == 1 ? 'class time' : 'class times'} to '
        'your calendar, every week.';
  }, "Couldn't add the classes to the calendar.");
  if (choice.alarm && context.mounted) await askToRing(context);
}

Future<void> _removeFromPlanner(
  BuildContext context,
  ScheduleViewModel viewModel,
) async {
  final sure = await ask(
    context,
    title: 'Remove the classes from your calendar?',
    text:
        'What this schedule added to your calendar is deleted, with its '
        'reminders, even if you changed it. The schedule stays.',
    yes: 'Remove',
  );
  if (!sure || !context.mounted) return;
  await _tryOrTell(context, () async {
    await viewModel.removeFromPlanner();
    return 'Removed the classes from your calendar.';
  }, "Couldn't remove the classes.");
}

typedef _PlannerChoice = ({
  DateTime first,
  DateTime last,
  Duration? remindBefore,
  bool alarm,
  bool makeSubjects,
});

/// The days of classes, a reminder, and whether to make subjects.
class _PlannerSheet extends StatefulWidget {
  const _PlannerSheet({required this.viewModel, required this.ring});

  final ScheduleViewModel viewModel;

  /// Whether a reminder rings unless the user changes it.
  final bool ring;

  @override
  State<_PlannerSheet> createState() => _PlannerSheetState();
}

class _PlannerSheetState extends State<_PlannerSheet> {
  late DateTime _first = widget.viewModel.suggestedDays.$1;
  late DateTime _last = widget.viewModel.suggestedDays.$2;
  late Duration? _remind =
      widget.viewModel.schedule?.remindBefore ?? const Duration(hours: 1);
  late bool _alarm = switch (widget.viewModel.schedule) {
    ClassSchedule(remindBefore: _?, :final alarm) => alarm,
    _ => widget.ring,
  };
  bool _makeSubjects = true;
  final _lastField = GlobalKey();

  /// Whether they're there already, and this changes them.
  bool get _isIn => widget.viewModel.schedule?.isInPlanner ?? false;

  Future<DateTime?> _pickDay(DateTime initial, String helpText) =>
      showDatePicker(
        context: context,
        initialDate: initial,
        firstDate: DateTime(initial.year - 1),
        lastDate: DateTime(initial.year + 2),
        helpText: helpText,
      );

  Future<void> _pickFirst() async {
    final day = await _pickDay(_first, 'First day of classes');
    if (day == null) return;
    setState(() {
      // The semester moves with it when it would be over before it begins.
      if (_last.isBefore(day)) {
        final days = DateTime.utc(
          _last.year,
          _last.month,
          _last.day,
        ).difference(DateTime.utc(_first.year, _first.month, _first.day));
        _last = DateTime(day.year, day.month, day.day + days.inDays.abs());
      }
      _first = day;
    });
  }

  Future<void> _pickLast() async {
    final day = await _pickDay(_last, 'Last day of classes');
    if (day != null) setState(() => _last = day);
  }

  void _done() {
    if (_last.isBefore(_first)) {
      unawaited(
        Scrollable.ensureVisible(_lastField.currentContext!, alignment: 0.5),
      );
      return;
    }
    Navigator.pop<_PlannerChoice>(context, (
      first: _first,
      last: _last,
      remindBefore: _remind,
      alarm: _alarm && _remind != null,
      makeSubjects: _makeSubjects,
    ));
  }

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + coveredBottom(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            _isIn ? 'Classes in your calendar' : 'Add classes to your calendar',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 16),
          PickField(
            label: 'First day of classes',
            icon: LucideIcons.calendarArrowUp,
            text: localizations.formatFullDate(_first),
            onTap: _pickFirst,
          ),
          const SizedBox(height: 16),
          PickField(
            key: _lastField,
            label: 'Last day of classes',
            icon: LucideIcons.calendarArrowDown,
            text: localizations.formatFullDate(_last),
            helper: _last.isBefore(DateUtils.dateOnly(DateTime.now()))
                ? 'Classes were over by today, so no reminder comes.'
                : null,
            problem: _last.isBefore(_first)
                ? "That's before the first day."
                : null,
            onTap: _pickLast,
          ),
          const SizedBox(height: 16),
          ReminderFields(
            label: 'Remind me',
            before: _remind,
            alarm: _alarm,
            onChanged: (before, alarm) => setState(() {
              _remind = before;
              _alarm = alarm;
            }),
          ),
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Add them to my subjects'),
            subtitle: const Text('For the study timer and Study time'),
            value: _makeSubjects,
            onChanged: (value) => setState(() => _makeSubjects = value),
          ),
          const SizedBox(height: 16),
          FormButtons(saveLabel: _isIn ? 'Save' : 'Add', onSave: _done),
        ],
      ),
    );
  }
}

/// Runs [work] and shows what it returns, or [failed] if it throws.
Future<void> _tryOrTell(
  BuildContext context,
  Future<String> Function() work,
  String failed,
) async {
  final messenger = ScaffoldMessenger.of(context);
  try {
    final done = await work();
    messenger.showSnackBar(SnackBar(content: Text(done)));
  } catch (error, stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stackTrace),
    );
    messenger.showSnackBar(SnackBar(content: Text(failed)));
  }
}
