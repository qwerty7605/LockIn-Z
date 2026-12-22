import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../../data/services/picture_gallery.dart';
import '../../../domain/models/class_schedule.dart';
import '../../core/color_choice.dart';
import '../../core/layout/window_size.dart';
import '../../core/screen_title.dart';
import '../view_models/schedule_view_model.dart';
import 'class_sheet.dart';
import 'schedule_picture.dart';

/// Makes a picture of the user's class schedule from a photo of their
/// study load, and can put the classes in the planner.
class ScheduleScreen extends StatelessWidget {
  const ScheduleScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<ScheduleViewModel>();
    final schedule = viewModel.schedule;
    final wide = WindowSize.of(context) != WindowSize.compact;
    final body = switch ((viewModel.isLoading, schedule)) {
      (true, _) => const Center(child: CircularProgressIndicator()),
      (false, null) => const _Start(),
      (false, final ClassSchedule schedule) when wide => Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(flex: 5, child: _Classes(schedule: schedule)),
          const VerticalDivider(width: 1),
          Expanded(flex: 4, child: _Picture(schedule: schedule)),
        ],
      ),
      (false, final ClassSchedule schedule) => TabBarView(
        children: [
          _Classes(schedule: schedule),
          _Picture(schedule: schedule),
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
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete this schedule?'),
        content: Text(
          inPlanner
              ? 'Its classes are taken out of the planner too.'
              : "Its classes and picture's look are deleted.",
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
    if (sure ?? false) await viewModel.deleteSchedule();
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
        padding: const EdgeInsets.all(24),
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
                'check the classes, pick a look, and save the picture.',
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
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        TextField(
          controller: _title,
          maxLength: ClassSchedule.maxTitleLength,
          decoration: const InputDecoration(
            labelText: 'Name',
            hintText: 'Such as First semester 2026–2027',
            counterText: '',
          ),
          onChanged: viewModel.setTitle,
        ),
        const SizedBox(height: 12),
        _PlannerCard(schedule: schedule),
        if (unfinished > 0) ...[
          const SizedBox(height: 12),
          Card(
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
        Row(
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
        for (final each in schedule.classes)
          _ClassTile(each: each, key: ValueKey(each.id)),
        if (schedule.classes.isEmpty)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 24),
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
        child: ListTile(
          leading: const Icon(LucideIcons.calendarPlus),
          title: const Text('Put the classes in your planner'),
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
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(LucideIcons.calendarCheck),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    first != null && last != null
                        ? 'In your planner, '
                              '${localizations.formatMediumDate(first)} to '
                              '${localizations.formatMediumDate(last)}'
                        : 'In your planner',
                  ),
                ),
              ],
            ),
            if (remindersLate)
              ListTile(
                contentPadding: const EdgeInsets.only(right: 8),
                leading: const Icon(LucideIcons.bellRing),
                title: const Text('Reminders may come a few minutes late'),
                subtitle: const Text(
                  'Allow exact times so they come on the minute.',
                ),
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
                  child: const Text('Take out'),
                ),
                TextButton(
                  onPressed: () => _addToPlanner(context, viewModel),
                  child: const Text('Change'),
                ),
                TextButton(
                  onPressed: () => _tryOrTell(context, () async {
                    final count = await viewModel.updatePlanner();
                    return 'Updated the planner: $count '
                        '${count == 1 ? 'class time' : 'class times'}.';
                  }, "Couldn't update the planner."),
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
      margin: const EdgeInsets.symmetric(vertical: 4),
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

/// The picture: its look, and buttons to save or share it.
class _Picture extends StatelessWidget {
  const _Picture({required this.schedule});

  final ClassSchedule schedule;

  @override
  Widget build(BuildContext context) {
    final viewModel = context.read<ScheduleViewModel>();
    final theme = Theme.of(context);
    final look = schedule.look;
    void setLook(ScheduleLook look) => viewModel.setLook(look);
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.6,
            ),
            child: SchedulePreview(schedule: schedule),
          ),
        ),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton.icon(
              icon: const Icon(LucideIcons.download),
              label: const Text('Save to gallery'),
              onPressed: () => _savePicture(context, viewModel, schedule),
            ),
            OutlinedButton.icon(
              icon: const Icon(LucideIcons.share2),
              label: const Text('Share'),
              onPressed: () => _sharePicture(context, schedule),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text('Look', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final style in ScheduleStyle.values)
              ChoiceChip(
                label: Text(style.label),
                selected: look.style == style,
                onSelected: (_) => setLook(look.copyWith(style: style)),
              ),
          ],
        ),
        const SizedBox(height: 16),
        Text('Layout', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        SegmentedButton<ScheduleLayout>(
          segments: [
            for (final layout in ScheduleLayout.values)
              ButtonSegment(value: layout, label: Text(layout.label)),
          ],
          selected: {look.layout},
          onSelectionChanged: (choice) =>
              setLook(look.copyWith(layout: choice.single)),
        ),
        const SizedBox(height: 16),
        Text('Size', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final size in ScheduleSize.values)
              ChoiceChip(
                label: Text(size.label),
                selected: look.size == size,
                onSelected: (_) => setLook(look.copyWith(size: size)),
              ),
          ],
        ),
        const SizedBox(height: 8),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Rooms'),
          value: look.showRoom,
          onChanged: (value) => setLook(look.copyWith(showRoom: value)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Codes'),
          value: look.showCode,
          onChanged: (value) => setLook(look.copyWith(showCode: value)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('Teachers'),
          value: look.showTeacher,
          onChanged: (value) => setLook(look.copyWith(showTeacher: value)),
        ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('24-hour clock'),
          value: look.twentyFourHour,
          onChanged: (value) => setLook(look.copyWith(twentyFourHour: value)),
        ),
        if (look.size == ScheduleSize.phone)
          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Room for the lock screen clock'),
            value: look.clockSpace,
            onChanged: (value) => setLook(look.copyWith(clockSpace: value)),
          ),
        SwitchListTile(
          contentPadding: EdgeInsets.zero,
          title: const Text('"LockIn Z" in the corner'),
          value: look.showCredit,
          onChanged: (value) => setLook(look.copyWith(showCredit: value)),
        ),
      ],
    );
  }
}

/// "Mon, Thu · 7:30–9:00 AM · CON101A", or what's still missing.
String describeMeeting(BuildContext context, ClassMeeting meeting) {
  final localizations = MaterialLocalizations.of(context);
  String time(int minutes) => localizations.formatTimeOfDay(
    TimeOfDay(hour: minutes ~/ 60 % 24, minute: minutes % 60),
    alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
  );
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
          border: OutlineInputBorder(),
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
  final choice = await showDialog<_PlannerChoice>(
    context: context,
    builder: (context) => _PlannerDialog(viewModel: viewModel),
  );
  if (choice == null || !context.mounted) return;
  await _tryOrTell(context, () async {
    final count = await viewModel.addToPlanner(
      firstDay: choice.first,
      lastDay: choice.last,
      remindBefore: choice.remindBefore,
      makeSubjects: choice.makeSubjects,
    );
    return 'Put $count ${count == 1 ? 'class time' : 'class times'} in '
        'your planner, every week.';
  }, "Couldn't put the classes in the planner.");
}

Future<void> _removeFromPlanner(
  BuildContext context,
  ScheduleViewModel viewModel,
) async {
  final sure = await showDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: const Text('Take the classes out of the planner?'),
      content: const Text(
        'The entries this schedule put in your planner are deleted, with '
        'their reminders, even if you changed them. The schedule stays.',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Take out'),
        ),
      ],
    ),
  );
  if (!(sure ?? false) || !context.mounted) return;
  await _tryOrTell(context, () async {
    await viewModel.removeFromPlanner();
    return 'Took the classes out of the planner.';
  }, "Couldn't take the classes out.");
}

typedef _PlannerChoice = ({
  DateTime first,
  DateTime last,
  Duration? remindBefore,
  bool makeSubjects,
});

/// The days of classes, a reminder, and whether to make subjects.
class _PlannerDialog extends StatefulWidget {
  const _PlannerDialog({required this.viewModel});

  final ScheduleViewModel viewModel;

  @override
  State<_PlannerDialog> createState() => _PlannerDialogState();
}

class _PlannerDialogState extends State<_PlannerDialog> {
  late DateTime _first = widget.viewModel.suggestedDays.$1;
  late DateTime _last = widget.viewModel.suggestedDays.$2;
  late Duration? _remind =
      widget.viewModel.schedule?.remindBefore ?? const Duration(hours: 1);
  bool _makeSubjects = true;

  static const _reminders = <Duration?>[
    null,
    Duration(minutes: 10),
    Duration(minutes: 30),
    Duration(hours: 1),
    Duration(hours: 2),
  ];

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    Future<DateTime?> pick(DateTime initial) => showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(initial.year - 1),
      lastDate: DateTime(initial.year + 2),
    );
    return AlertDialog(
      title: const Text('Put the classes in your planner'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(LucideIcons.calendarArrowUp),
              title: const Text('First day of classes'),
              subtitle: Text(localizations.formatMediumDate(_first)),
              onTap: () async {
                final day = await pick(_first);
                if (day == null) return;
                setState(() {
                  _first = day;
                  if (_last.isBefore(day)) {
                    _last = DateTime(day.year, day.month, day.day + 17 * 7);
                  }
                });
              },
            ),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(LucideIcons.calendarArrowDown),
              title: const Text('Last day of classes'),
              subtitle: Text(localizations.formatMediumDate(_last)),
              onTap: () async {
                final day = await pick(_last);
                if (day == null || day.isBefore(_first)) return;
                setState(() => _last = day);
              },
            ),
            DropdownButtonFormField<Duration?>(
              initialValue: _remind,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Remind me',
                prefixIcon: Icon(LucideIcons.bellRing),
              ),
              items: [
                for (final before in _reminders)
                  DropdownMenuItem(
                    value: before,
                    child: Text(switch (before) {
                      null => 'No reminder',
                      Duration(inMinutes: final m) when m < 60 =>
                        '$m minutes before',
                      Duration(inHours: 1) => '1 hour before',
                      Duration(:final inHours) => '$inHours hours before',
                    }, overflow: TextOverflow.ellipsis),
                  ),
              ],
              onChanged: (value) => setState(() => _remind = value),
            ),
            const SizedBox(height: 8),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Add them to my subjects'),
              subtitle: const Text('For the study timer and Study time'),
              value: _makeSubjects,
              onChanged: (value) => setState(() => _makeSubjects = value),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, (
            first: _first,
            last: _last,
            remindBefore: _remind,
            makeSubjects: _makeSubjects,
          )),
          child: const Text('Put in'),
        ),
      ],
    );
  }
}

Future<void> _savePicture(
  BuildContext context,
  ScheduleViewModel viewModel,
  ClassSchedule schedule,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final device = deviceName(context);
  try {
    await viewModel.savePicture(await schedulePng(schedule));
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Saved to your gallery, in the LockIn Z album.'),
      ),
    );
  } on GalleryException catch (error) {
    messenger.showSnackBar(
      SnackBar(
        content: Text(switch (error.problem) {
          GalleryProblem.notAllowed =>
            "LockIn Z isn't allowed to save pictures. Allow it in your "
                "$device's settings, then try again.",
          GalleryProblem.full => 'Your $device is full. Free some space first.',
          GalleryProblem.other => "Couldn't save the picture.",
        }),
      ),
    );
  }
}

Future<void> _sharePicture(BuildContext context, ClassSchedule schedule) async {
  final box = context.findRenderObject() as RenderBox?;
  final origin = box == null ? null : box.localToGlobal(Offset.zero) & box.size;
  final messenger = ScaffoldMessenger.of(context);
  try {
    final bytes = await schedulePng(schedule);
    await SharePlus.instance.share(
      ShareParams(
        files: [
          XFile.fromData(
            bytes,
            mimeType: 'image/png',
            name: 'Class schedule.png',
          ),
        ],
        fileNameOverrides: const ['Class schedule.png'],
        sharePositionOrigin: origin,
      ),
    );
  } catch (error, stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(exception: error, stack: stackTrace),
    );
    messenger.showSnackBar(
      const SnackBar(content: Text("Couldn't share the picture.")),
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
