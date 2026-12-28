import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/services/alarms.dart';
import '../../../domain/models/plan_item.dart';
import '../../../routing/routes.dart';
import '../../alarms/widgets/alarms_sheet.dart';
import '../../alarms/widgets/late_words.dart';
import '../../core/layout/window_size.dart';
import '../../core/screen_title.dart';
import '../view_models/planner_view_model.dart';
import 'holidays_sheet.dart';
import 'kinds_sheet.dart';
import 'month_calendar.dart';
import 'phone_calendar_sheet.dart';
import 'plan_item_sheet.dart';

/// The calendar: classes, exams, due dates, study sessions and to-dos, with
/// what's coming up. Users know it as "Calendar" and as "planner" only the
/// notebooks to write in, but in the code it has the name it started with.
class PlannerScreen extends StatefulWidget {
  const PlannerScreen({super.key});

  @override
  State<PlannerScreen> createState() => _PlannerScreenState();
}

class _PlannerScreenState extends State<PlannerScreen> {
  /// Reads the phone's calendar and settings again when the app comes back,
  /// as they may have changed meanwhile.
  late final _lifecycle = AppLifecycleListener(
    onResume: () {
      final viewModel = context.read<PlannerViewModel>();
      unawaited(viewModel.refreshPhoneCalendar());
      unawaited(viewModel.checkPhone());
    },
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<PlannerViewModel>();
    final isPhone = WindowSize.of(context) == WindowSize.compact;
    final Widget body;
    if (viewModel.isLoading) {
      body = const Center(child: CircularProgressIndicator());
    } else if (viewModel.hasError) {
      body = const Center(child: Text("Couldn't load your calendar."));
    } else {
      final calendar = MonthCalendar(
        month: viewModel.month,
        selected: viewModel.day,
        today: viewModel.today,
        colorsOn: viewModel.colorsOn,
        dayOffColor: viewModel.dayOffColor,
        onSelected: viewModel.selectDay,
        onMoveMonth: viewModel.moveMonth,
      );
      final notices = [
        if (viewModel.alarmsBlocked ||
            viewModel.alarmSilenced ||
            viewModel.alarmsSoft)
          _SilentAlarms(viewModel),
        if (viewModel.remindersLate) _LateReminders(viewModel),
        if (viewModel.offersHolidays) _HolidaysOffer(viewModel),
      ];
      final comingUp = _ComingUp(viewModel: viewModel);
      final day = _DayPlan(viewModel: viewModel);
      final bar = MediaQuery.paddingOf(context).bottom;
      body = isPhone
          ? ListView(
              padding: EdgeInsets.fromLTRB(8, 0, 8, 96 + bar),
              children: [
                ...notices,
                calendar,
                const Divider(height: 24),
                day,
                comingUp,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  width: 400,
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(16, 0, 16, 24 + bar),
                    children: [
                      ...notices,
                      calendar,
                      const SizedBox(height: 16),
                      comingUp,
                    ],
                  ),
                ),
                const VerticalDivider(width: 1),
                Expanded(
                  child: ListView(
                    padding: EdgeInsets.fromLTRB(16, 8, 16, 96 + bar),
                    children: [day],
                  ),
                ),
              ],
            );
    }
    final more = [
      (
        name: 'Kinds and colors',
        icon: LucideIcons.palette,
        open: () => unawaited(showKindsSheet(context, viewModel)),
      ),
      (
        name: 'Philippine holidays',
        icon: LucideIcons.treePalm,
        open: () => unawaited(showHolidaysSheet(context, viewModel)),
      ),
      if (viewModel.canShowPhoneCalendar)
        (
          name: "Your ${deviceName(context)}'s calendar",
          icon: deviceIcon(context),
          open: () => unawaited(showPhoneCalendarSheet(context, viewModel)),
        ),
    ];
    return Scaffold(
      appBar: AppBar(
        title: const ScreenTitle('Calendar'),
        actions: [
          TextButton(
            onPressed: viewModel.goToToday,
            child: const Text('Today'),
          ),
          IconButton(
            tooltip: 'Class schedule',
            onPressed: () => context.push(Routes.schedulePath),
            icon: const Icon(LucideIcons.calendarRange),
          ),
          if (viewModel.hasAlarms)
            IconButton(
              tooltip: 'Alarms',
              onPressed: () => _openAlarms(context, viewModel),
              icon: const Icon(LucideIcons.alarmClock),
            ),
          // Phones have no room for all of them.
          if (isPhone)
            PopupMenuButton<VoidCallback>(
              tooltip: 'More',
              icon: const Icon(LucideIcons.ellipsisVertical),
              onSelected: (open) => open(),
              itemBuilder: (context) => [
                for (final (:name, :icon, :open) in more)
                  PopupMenuItem(
                    value: open,
                    child: ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(icon),
                      title: Text(name),
                    ),
                  ),
              ],
            )
          else
            for (final (:name, :icon, :open) in more)
              IconButton(tooltip: name, onPressed: open, icon: Icon(icon)),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(top: false, bottom: false, child: body),
      floatingActionButton: viewModel.isLoading
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _edit(context, null),
              icon: const Icon(LucideIcons.plus),
              label: const Text('Add'),
            ),
    );
  }
}

/// Opens what [item] is: the form for the user's own, and for others what's
/// known of them.
void _open(BuildContext context, PlannerViewModel viewModel, PlanItem item) {
  if (item.isFromPhone) {
    unawaited(_openPhoneEvent(context, viewModel, item));
  } else if (!item.isHoliday) {
    unawaited(_edit(context, item));
  } else if (viewModel.holidayOf(item) case final holiday?) {
    unawaited(showHolidaySheet(context, viewModel, holiday, all: true));
  }
}

/// Opens the phone's calendar event [item] shows in the calendar app.
Future<void> _openPhoneEvent(
  BuildContext context,
  PlannerViewModel viewModel,
  PlanItem item,
) async {
  final messenger = ScaffoldMessenger.of(context);
  if (!await viewModel.openPhoneEvent(item)) {
    messenger.showSnackBar(
      const SnackBar(content: Text("Couldn't open it in your calendar app.")),
    );
  }
  // It may have been changed there.
  await viewModel.refreshPhoneCalendar();
}

/// Opens the form for [item], or for a new entry on the day shown, and
/// saves what the user did.
Future<void> _edit(BuildContext context, PlanItem? item) async {
  final viewModel = context.read<PlannerViewModel>();
  final messenger = ScaffoldMessenger.of(context);
  final edit = await showPlanItemSheet(
    context,
    item: item,
    day: viewModel.day,
    notebooks: viewModel.notebooks,
    kinds: viewModel.kindChoices,
    subjects: viewModel.subjects,
    ring: viewModel.newOnesRing,
    editKinds: () async {
      await showKindsSheet(context, viewModel);
      return viewModel.kinds;
    },
  );
  try {
    switch (edit) {
      case SavePlan(:final item) when item.id.isEmpty:
        final added = await viewModel.add(item);
        viewModel.selectDay(added.startsAt.toLocal());
      case SavePlan(:final item):
        await viewModel.update(item);
      case DeletePlan() when item != null:
        await viewModel.delete(item.id);
        messenger.showSnackBar(
          SnackBar(content: Text('Deleted "${item.title}".')),
        );
      case DeletePlan() || null:
        break;
    }
  } catch (error, stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'planner',
      ),
    );
    messenger.showSnackBar(
      const SnackBar(content: Text("Couldn't save the change.")),
    );
  }
}

/// Says there's no class on [day], with a message that can take it back.
Future<void> _addDayOff(
  BuildContext context,
  PlannerViewModel viewModel,
  DateTime day,
) async {
  final messenger = ScaffoldMessenger.of(context);
  final date = MaterialLocalizations.of(context).formatMediumDate(day);
  try {
    final added = await viewModel.addDayOff(day);
    if (added == null) return;
    messenger
      // At once, so Undo is never for a day marked earlier.
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text('No class on $date. Class reminders stay quiet.'),
          // Goes away by itself, Undo button and all.
          persist: false,
          action: SnackBarAction(
            label: 'Undo',
            onPressed: () => unawaited(viewModel.delete(added.id)),
          ),
        ),
      );
  } catch (error, stackTrace) {
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'planner',
      ),
    );
    messenger.showSnackBar(
      const SnackBar(content: Text("Couldn't save the change.")),
    );
  }
}

class _DayPlan extends StatelessWidget {
  const _DayPlan({required this.viewModel});

  final PlannerViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final day = viewModel.day;
    final items = viewModel.itemsOn(day);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  day == viewModel.today
                      ? 'Today'
                      : MaterialLocalizations.of(context).formatFullDate(day),
                  style: theme.textTheme.titleMedium,
                ),
              ),
              if (viewModel.canAddDayOff(day))
                TextButton.icon(
                  onPressed: () => _addDayOff(context, viewModel, day),
                  icon: const Icon(LucideIcons.calendarOff, size: 18),
                  label: const Text('No class'),
                ),
            ],
          ),
        ),
        if (items.isEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
            child: Text(
              'Nothing planned. Tap Add to plan a class, exam, due date or '
              'study session.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        for (final item in items)
          _PlanTile(viewModel: viewModel, item: item, day: day),
        const SizedBox(height: 8),
      ],
    );
  }
}

class _PlanTile extends StatelessWidget {
  const _PlanTile({
    required this.viewModel,
    required this.item,
    required this.day,
  });

  final PlannerViewModel viewModel;
  final PlanItem item;
  final DateTime day;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final theme = Theme.of(context);
    String time(DateTime at) =>
        localizations.formatTimeOfDay(TimeOfDay.fromDateTime(at.toLocal()));
    final end = item.endOn(day);
    final when = item.allDay
        ? 'All day'
        : end == null
        ? time(item.startOn(day))
        : '${time(item.startOn(day))} – ${time(end)}';
    final notebook = viewModel.notebookTitle(item.notebookId);
    final canTick = item.kind.canBeDone && !item.repeats;
    final isOff = viewModel.isOff(item, day);
    final holiday = viewModel.holidayOf(item);
    final details = [
      if (holiday != null) ...[
        holiday.type.label,
        if (holiday.isExpected) 'Not declared yet',
      ] else ...[
        if (isOff) 'No class',
        when,
        // A day off named after its kind says it once, and so does a class
        // named after its subject.
        if (item.kind.label != item.title) item.kind.label,
        if (viewModel.subjectOf(item.subjectId) case final subject?
            when subject.name.trim().toLowerCase() !=
                item.title.trim().toLowerCase())
          item.kind.isDayOff ? 'Only ${subject.name}' : subject.name,
        if ((item.kind.isDayOff, item.lastDate) case (true, final last?))
          '${localizations.formatShortMonthDay(item.firstDate)} – '
              '${localizations.formatShortMonthDay(last)}'
        else if (item.repeat case final repeat?)
          repeat.describe(item.firstDate),
        if (!isOff)
          if (viewModel.reminderOn(item, day) case final reminder?)
            _reminderWords(context, reminder),
      ],
    ].join(' · ');
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(context, viewModel, item),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Container(
                width: 6,
                color: Color(item.kind.color)
                    .withValues(alpha: isOff ? 0.3 : 1),
              ),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 10, 4, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: isOff
                              ? theme.colorScheme.onSurfaceVariant
                              : null,
                          decoration: item.done || isOff
                              ? TextDecoration.lineThrough
                              : null,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(details, style: theme.textTheme.bodySmall),
                      if (item.note.isNotEmpty)
                        Text(
                          item.note,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.bodySmall,
                        ),
                      if (notebook != null)
                        TextButton.icon(
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.zero,
                            visualDensity: VisualDensity.compact,
                          ),
                          onPressed: () =>
                              context.go(Routes.notebook(item.notebookId!)),
                          icon: const Icon(LucideIcons.notebook, size: 18),
                          label: Text(notebook),
                        ),
                    ],
                  ),
                ),
              ),
              if (canTick)
                Checkbox(
                  value: item.done,
                  semanticLabel: 'Done: ${item.title}',
                  onChanged: (done) =>
                      viewModel.setDone(item.id, done ?? false),
                )
              else if (item.isFromPhone)
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Icon(
                    deviceIcon(context),
                    size: 18,
                    semanticLabel:
                        "From your ${deviceName(context)}'s calendar",
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  /// Such as "Alarm 7:30 AM", with the date if that's on another day.
  String _reminderWords(BuildContext context, PlanReminder reminder) {
    final localizations = MaterialLocalizations.of(context);
    final at = reminder.at.toLocal();
    final time = localizations.formatTimeOfDay(TimeOfDay.fromDateTime(at));
    return [
      reminder.rings ? 'Alarm ' : 'Reminder ',
      if (!DateUtils.isSameDay(at, day))
        '${localizations.formatShortMonthDay(at)}, ',
      time,
      if (reminder.inClass) ' (during a class)',
    ].join();
  }
}

/// Opens the alarms' sheet, and looks at the phone again when it closes.
Future<void> _openAlarms(
  BuildContext context,
  PlannerViewModel viewModel,
) async {
  await showAlarmsSheet(context);
  await viewModel.checkPhone();
}

/// The next alarm, and exams and due dates in the next two weeks.
class _ComingUp extends StatelessWidget {
  const _ComingUp({required this.viewModel});

  final PlannerViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final soon = viewModel.comingUp;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 8, 8, 4),
          child: Text('Coming up', style: theme.textTheme.titleMedium),
        ),
        if (viewModel.nextAlarm case final alarm?)
          Semantics(
            // Or a screen reader takes it for one with the words around it.
            container: true,
            child: ListTile(
              dense: true,
              leading: const Icon(LucideIcons.alarmClock, size: 20),
              title: Text('Next alarm: ${_when(context, alarm)}'),
              subtitle: Text(alarm.title),
              trailing: const Icon(LucideIcons.chevronRight, size: 20),
              onTap: () => _openAlarms(context, viewModel),
            ),
          ),
        if (viewModel.nextHoliday case final holiday?)
          ListTile(
            dense: true,
            leading: CircleAvatar(
              radius: 6,
              backgroundColor: Color(viewModel.holidays.color),
            ),
            title: Text(holiday.name),
            subtitle: Text(
              holiday.isExpected
                  ? 'Next holiday · Not declared yet'
                  : 'Next holiday',
            ),
            trailing: Text(_howSoon(holiday.date)),
            onTap: () => viewModel.selectDay(holiday.date),
          ),
        if (soon.isEmpty)
          Padding(
            padding: const EdgeInsets.all(8),
            child: Text(
              'No exams or due dates in the next two weeks.',
              style: theme.textTheme.bodyMedium?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        for (final (:item, :start) in soon)
          ListTile(
            dense: true,
            leading: CircleAvatar(
              radius: 6,
              backgroundColor: Color(item.kind.color),
            ),
            title: Text(item.title),
            subtitle: Text(item.kind.label),
            trailing: Text(_howSoon(start)),
            onTap: () => viewModel.selectDay(start.toLocal()),
          ),
      ],
    );
  }

  String _howSoon(DateTime time) => switch (viewModel.daysUntil(time)) {
    0 => 'Today',
    1 => 'Tomorrow',
    final days => 'In $days days',
  };

  String _when(BuildContext context, Alarm alarm) {
    final localizations = MaterialLocalizations.of(context);
    final at = alarm.at.toLocal();
    final time = localizations.formatTimeOfDay(TimeOfDay.fromDateTime(at));
    return switch (viewModel.daysUntil(at)) {
      0 => 'today, $time',
      1 => 'tomorrow, $time',
      _ => '${localizations.formatMediumDate(at)}, $time',
    };
  }
}

/// Says that alarms don't ring, and opens what to do about it.
class _SilentAlarms extends StatelessWidget {
  const _SilentAlarms(this.viewModel);

  final PlannerViewModel viewModel;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.fromLTRB(4, 8, 4, 8),
    clipBehavior: Clip.antiAlias,
    child: ListTile(
      leading: Icon(
        LucideIcons.alarmClockOff,
        color: Theme.of(context).colorScheme.error,
      ),
      title: Text(
        viewModel.alarmsBlocked
            ? "Alarms can't ring yet"
            : viewModel.alarmSilenced
            ? "An alarm didn't ring"
            : 'Your alarm volume is low',
      ),
      subtitle: const Text('See what to do about it.'),
      trailing: const Icon(LucideIcons.chevronRight),
      onTap: () => _openAlarms(context, viewModel),
    ),
  );
}

class _LateReminders extends StatelessWidget {
  const _LateReminders(this.viewModel);

  final PlannerViewModel viewModel;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.fromLTRB(4, 8, 4, 8),
    child: ListTile(
      leading: const Icon(LucideIcons.bellRing),
      title: Text(lateTitle(rings: viewModel.nextAlarm != null)),
      subtitle: Text(lateText(context, rings: viewModel.nextAlarm != null)),
      trailing: TextButton(
        onPressed: viewModel.allowExactReminders,
        child: const Text('Allow'),
      ),
    ),
  );
}

/// Asks, once, whether the user wants the Philippines' holidays.
class _HolidaysOffer extends StatelessWidget {
  const _HolidaysOffer(this.viewModel);

  final PlannerViewModel viewModel;

  void _answer(BuildContext context, {required bool on}) {
    unawaited(
      viewModel.setHolidays(viewModel.holidays.copyWith(on: on, asked: true)),
    );
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          on
              ? 'Holidays are in your calendar. Change them under Philippine '
                    'holidays.'
              : 'You can still turn them on under Philippine holidays.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.fromLTRB(4, 8, 4, 8),
    child: Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ListTile(
            leading: Icon(LucideIcons.treePalm),
            title: Text('Show Philippine holidays?'),
            subtitle: Text(
              "There's no class on them, so your classes' reminders and "
              'alarms stay quiet.',
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              children: [
                TextButton(
                  onPressed: () => _answer(context, on: false),
                  child: const Text('Not now'),
                ),
                FilledButton(
                  onPressed: () => _answer(context, on: true),
                  child: const Text('Show them'),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
