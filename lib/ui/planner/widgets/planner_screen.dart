import 'dart:async';
import 'dart:math' as math;

import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/plan_item.dart';
import '../../../routing/routes.dart';
import '../../alarms/widgets/alarms_sheet.dart';
import '../../alarms/widgets/late_words.dart';
import '../../core/layout/window_size.dart';
import '../../core/screen_title.dart';
import '../../core/time_text.dart';
import '../view_models/planner_view_model.dart';
import 'holidays_sheet.dart';
import 'kinds_sheet.dart';
import 'month_calendar.dart';
import 'phone_calendar_sheet.dart';
import 'plan_item_sheet.dart';
import 'plan_rows.dart';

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
        hasPlans: viewModel.hasPlansOn,
        isDayOff: viewModel.isDayOff,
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
      final dayRows = _DayPlan.rowsOf(context, viewModel);
      final comingRows = _ComingUp.rowsOf(context, viewModel);
      final comingUp = _ComingUp(rows: comingRows, alongside: dayRows);
      final day = _DayPlan(
        viewModel: viewModel,
        rows: dayRows,
        alongside: comingRows,
      );
      final bar = MediaQuery.paddingOf(context).bottom;
      body = isPhone
          ? ListView(
              padding: EdgeInsets.fromLTRB(16, 0, 16, 96 + bar),
              children: [
                ...notices,
                calendar,
                const SizedBox(height: 16),
                day,
                const SizedBox(height: 24),
                comingUp,
              ],
            )
          : Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(
                  // Half of it on a tablet held upright.
                  width: math.min(400, MediaQuery.sizeOf(context).width / 2),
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
                    padding: EdgeInsets.fromLTRB(24, 8, 24, 96 + bar),
                    children: [
                      Center(
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 720),
                          child: day,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            );
    }
    final more = [
      (
        name: 'Class schedule',
        icon: LucideIcons.calendarRange,
        open: () => unawaited(context.push(Routes.schedulePath)),
      ),
      (
        name: 'Categories',
        icon: LucideIcons.palette,
        open: () => unawaited(showKindsSheet(context, viewModel)),
      ),
      if (viewModel.hasHolidays)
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
        // In line with what's at the left, which has this much.
        titleSpacing: NavigationToolbar.kMiddleSpacing,
        title: const ScreenTitle('Calendar'),
        actions: [
          TextButton(
            onPressed: viewModel.goToToday,
            child: const Text('Today'),
          ),
          if (viewModel.hasAlarms)
            IconButton(
              tooltip: 'Alarms',
              onPressed: () => _openAlarms(context, viewModel),
              icon: const Icon(LucideIcons.alarmClock),
            ),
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
          ),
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
    clock: viewModel.now,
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
        messenger
          // At once, so Undo is never for one deleted earlier.
          ..hideCurrentSnackBar()
          ..showSnackBar(
            SnackBar(
              content: Text('Deleted "${item.title}".'),
              // Goes away by itself, Undo button and all.
              persist: false,
              action: SnackBarAction(
                label: 'Undo',
                onPressed: () => unawaited(viewModel.putBack(item)),
              ),
            ),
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

/// The words over a list of plans.
class _Heading extends StatelessWidget {
  const _Heading(this.text, {this.action});

  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    // As high with a button beside the words as without.
    constraints: const BoxConstraints(minHeight: 48),
    child: Row(
      children: [
        Expanded(
          child: Text(text, style: Theme.of(context).textTheme.titleMedium),
        ),
        ?action,
      ],
    ),
  );
}

/// What there's to say when a list of plans is empty.
class _Nothing extends StatelessWidget {
  const _Nothing(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Text(
      text,
      style: theme.textTheme.bodyMedium?.copyWith(
        color: theme.colorScheme.onSurfaceVariant,
      ),
    );
  }
}

/// What's on the day picked.
class _DayPlan extends StatelessWidget {
  const _DayPlan({
    required this.viewModel,
    required this.rows,
    required this.alongside,
  });

  final PlannerViewModel viewModel;
  final List<PlanRow> rows;

  /// Of the list under this one.
  final List<PlanRow> alongside;

  /// The room beside the words of the button over the plans.
  static const _buttonSide = 12.0;

  @override
  Widget build(BuildContext context) {
    final day = viewModel.day;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _Heading(
          day == viewModel.today
              ? 'Today'
              : MaterialLocalizations.of(context).formatFullDate(day),
          action: viewModel.canAddDayOff(day)
              ? Transform.translate(
                  // Its words end where the plans do.
                  offset: const Offset(_buttonSide, 0),
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                        horizontal: _buttonSide,
                      ),
                    ),
                    onPressed: () => _addDayOff(context, viewModel, day),
                    icon: const Icon(LucideIcons.calendarOff, size: 18),
                    label: const Text('No class'),
                  ),
                )
              : null,
        ),
        if (rows.isEmpty)
          const _Nothing(
            'Nothing planned. Tap Add to plan a class, exam, due date or '
            'study session.',
          )
        else
          PlanRows(rows, alongside: alongside),
      ],
    );
  }

  static List<PlanRow> rowsOf(
    BuildContext context,
    PlannerViewModel viewModel,
  ) => [
    for (final item in viewModel.itemsOn(viewModel.day))
      _row(context, viewModel, item),
  ];

  static PlanRow _row(
    BuildContext context,
    PlannerViewModel viewModel,
    PlanItem item,
  ) {
    final day = viewModel.day;
    final localizations = MaterialLocalizations.of(context);
    final end = item.endOn(day);
    final notebook = viewModel.notebookTitle(item.notebookId);
    final isOff = viewModel.isOff(item, day);
    final holiday = viewModel.holidayOf(item);
    return PlanRow(
      when: item.allDay ? 'All day' : timeText(context, item.startOn(day)),
      then: item.allDay || end == null ? null : timeText(context, end),
      color: Color(item.kind.color),
      title: item.title,
      about: [
        if (holiday != null) ...[
          holiday.type.label,
          if (holiday.isExpected) 'Not declared yet',
        ] else ...[
          if (isOff) 'No class',
          // A day off named after its kind says it once, and so does a class
          // named after its subject.
          if (item.kind.label != item.title) item.kind.label,
          if (viewModel.subjectOf(item.subjectId) case final subject?
              when subject.name.trim().toLowerCase() !=
                  item.title.trim().toLowerCase())
            item.kind.isDayOff ? 'Only ${subject.name}' : subject.name,
          // How it repeats is in its form. A break's dates are what it is.
          if ((item.kind.isDayOff, item.lastDate) case (true, final last?))
            '${localizations.formatShortMonthDay(item.firstDate)} – '
                '${localizations.formatShortMonthDay(last)}',
        ],
      ].join(' · '),
      note: item.note,
      isCrossedOut: item.done || isOff,
      isOff: isOff,
      reminder: isOff
          ? null
          : switch (viewModel.reminderOn(item, day)) {
              final reminder? => _reminder(context, reminder, day),
              null => null,
            },
      link: notebook == null
          ? null
          : TextButton.icon(
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
                visualDensity: VisualDensity.compact,
              ),
              onPressed: () => context.go(Routes.notebook(item.notebookId!)),
              icon: const Icon(LucideIcons.notebook, size: 18),
              label: Text(notebook),
            ),
      end: item.kind.canBeDone && !item.repeats
          ? Checkbox(
              value: item.done,
              semanticLabel: 'Done: ${item.title}',
              onChanged: (done) => viewModel.setDone(item.id, done ?? false),
            )
          : item.isFromPhone
          ? Icon(
              deviceIcon(context),
              size: 18,
              semanticLabel: "From your ${deviceName(context)}'s calendar",
            )
          : null,
      onTap: () => _open(context, viewModel, item),
    );
  }

  /// An alarm clock or a bell over the time it comes at, with the date if
  /// that's on another day than [day].
  static PlanRowReminder _reminder(
    BuildContext context,
    PlanReminder reminder,
    DateTime day,
  ) {
    final localizations = MaterialLocalizations.of(context);
    final at = reminder.at.toLocal();
    return (
      icon: reminder.rings ? LucideIcons.alarmClock : LucideIcons.bell,
      label: reminder.rings
          ? 'Alarm'
          : reminder.inClass
          ? 'Reminder during a class'
          : 'Reminder',
      when: [
        if (!DateUtils.isSameDay(at, day))
          localizations.formatShortMonthDay(at),
        timeText(context, at),
      ],
    );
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

/// The next alarm and holiday, and exams and due dates in the next two weeks,
/// the soonest first.
class _ComingUp extends StatelessWidget {
  const _ComingUp({required this.rows, required this.alongside});

  final List<PlanRow> rows;

  /// Of the list over this one.
  final List<PlanRow> alongside;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const _Heading('Coming up'),
      if (rows.isEmpty)
        const _Nothing('No exams or due dates in the next two weeks.')
      else
        PlanRows(rows, alongside: alongside),
    ],
  );

  static List<PlanRow> rowsOf(
    BuildContext context,
    PlannerViewModel viewModel,
  ) {
    final localizations = MaterialLocalizations.of(context);
    String howSoon(DateTime time) => switch (viewModel.daysUntil(time)) {
      0 => 'Today',
      1 => 'Tomorrow',
      final days => 'In $days days',
    };
    PlanRow dayRow(DateTime at, String title, String about, int color) =>
        PlanRow(
          when: howSoon(at),
          then: localizations.formatShortMonthDay(at),
          color: Color(color),
          title: title,
          about: about,
          onTap: () => viewModel.selectDay(at),
        );
    // The soonest first, whatever it is.
    final rows = [
      if (viewModel.nextHoliday case final holiday?)
        (
          at: holiday.date,
          row: dayRow(
            holiday.date,
            holiday.name,
            holiday.isExpected
                ? 'Next holiday · Not declared yet'
                : 'Next holiday',
            viewModel.holidays.color,
          ),
        ),
      if (viewModel.nextAlarm case final alarm?)
        (
          at: alarm.at.toLocal(),
          row: PlanRow(
            when: howSoon(alarm.at),
            then: timeText(context, alarm.at),
            color: Theme.of(context).colorScheme.primary,
            title: alarm.title,
            about: 'Next alarm',
            onTap: () => _openAlarms(context, viewModel),
          ),
        ),
      for (final (:item, :start) in viewModel.comingUp)
        (
          at: start.toLocal(),
          row: dayRow(
            start.toLocal(),
            item.title,
            item.kind.label,
            item.kind.color,
          ),
        ),
    ]..sort((a, b) => a.at.compareTo(b.at));
    return [for (final (at: _, :row) in rows) row];
  }
}

/// Says that alarms don't ring, and opens what to do about it.
class _SilentAlarms extends StatelessWidget {
  const _SilentAlarms(this.viewModel);

  final PlannerViewModel viewModel;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.symmetric(vertical: 8),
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
    margin: const EdgeInsets.symmetric(vertical: 8),
    child: ListTile(
      contentPadding: rowWithButton,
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
    margin: const EdgeInsets.symmetric(vertical: 8),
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
          // Buttons have 4 of their own above and under them.
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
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
  );
}
