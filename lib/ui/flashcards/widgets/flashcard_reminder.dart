import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/flashcard_reminder.dart';
import '../../../domain/models/repeat.dart';
import '../../core/layout/window_size.dart';
import '../view_models/flashcard_reminder_view_model.dart';

/// Gives [child] the reminder of due flashcards.
class FlashcardReminderProvider extends StatefulWidget {
  const FlashcardReminderProvider({super.key, required this.child});

  final Widget child;

  @override
  State<FlashcardReminderProvider> createState() =>
      _FlashcardReminderProviderState();
}

class _FlashcardReminderProviderState extends State<FlashcardReminderProvider> {
  late final _viewModel = FlashcardReminderViewModel(
    settingsRepository: context.read(),
    flashcardReminderRepository: context.read(),
    reminderRepository: context.read(),
  );
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    // The user may come back from the phone's settings, or another day.
    _lifecycle = AppLifecycleListener(onResume: _viewModel.refresh);
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    _viewModel.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ChangeNotifierProvider.value(value: _viewModel, child: widget.child);
}

/// Opens whether and when to be reminded of due flashcards.
Future<void> showFlashcardReminderSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => FlashcardReminderProvider(
        child: ListView(
          shrinkWrap: true,
          padding: EdgeInsets.fromLTRB(8, 0, 8, 24 + coveredBottom(context)),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Text(
                'Flashcard reminder',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            const FlashcardReminderFields(),
          ],
        ),
      ),
    );

/// Leads to the reminder of due flashcards, and says how it's set.
class FlashcardReminderTile extends StatelessWidget {
  const FlashcardReminderTile({super.key});

  @override
  Widget build(BuildContext context) => FlashcardReminderProvider(
    child: Consumer<FlashcardReminderViewModel>(
      // By itself for screen readers, without the words around it.
      builder: (context, viewModel, _) => Semantics(
        container: true,
        child: ListTile(
          contentPadding: EdgeInsets.zero,
          leading: viewModel.isBlocked
              ? Icon(
                  LucideIcons.bellOff,
                  color: Theme.of(context).colorScheme.error,
                )
              : Icon(viewModel.reminder.on ? LucideIcons.bellRing : _bell),
          title: const Text('Remind me when cards are due'),
          subtitle: Text(
            viewModel.isBlocked
                ? "On, but LockIn Z isn't allowed to show notifications."
                : viewModel.reminder.on
                ? _when(context, viewModel.reminder)
                : 'Off',
          ),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: () => showFlashcardReminderSheet(context),
        ),
      ),
    ),
  );
}

const _bell = LucideIcons.bell;

/// Turns the reminder of due flashcards on, and sets its time and days. Needs
/// a [FlashcardReminderProvider].
class FlashcardReminderFields extends StatelessWidget {
  const FlashcardReminderFields({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<FlashcardReminderViewModel>();
    final theme = Theme.of(context);
    final reminder = viewModel.reminder;
    final canRemind = viewModel.spacedReview;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SwitchListTile(
          secondary: const Icon(_bell),
          title: const Text('Remind me when cards are due'),
          subtitle: Text(
            canRemind
                ? 'One notification a day, and none on days without due cards.'
                : 'Smart review is off, so no card is ever due.',
          ),
          value: reminder.on && canRemind,
          onChanged: viewModel.isLoading || !canRemind
              ? null
              : (on) => unawaited(viewModel.setOn(on)),
        ),
        if (viewModel.isBlocked)
          ListTile(
            leading: Icon(LucideIcons.bellOff, color: theme.colorScheme.error),
            title: const Text("It can't come yet"),
            subtitle: const Text(
              "LockIn Z isn't allowed to show notifications.",
            ),
            trailing: TextButton(
              onPressed: viewModel.allowNotifications,
              child: const Text('Allow'),
            ),
          ),
        if (reminder.on && canRemind) ...[
          // By itself for screen readers, without the words below it.
          Semantics(
            container: true,
            child: ListTile(
              leading: const Icon(LucideIcons.clock),
              title: const Text('Time'),
              trailing: Text(
                _time(context, reminder.minute),
                style: theme.textTheme.titleMedium,
              ),
              onTap: () => _pickTime(context, viewModel),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (final day in _weekdays(context))
                  FilterChip(
                    label: Text(_dayNames[day - 1]),
                    tooltip: Repeat.weekdayNames[day - 1],
                    visualDensity: VisualDensity.compact,
                    selected: reminder.weekdays.contains(day),
                    onSelected: (on) =>
                        unawaited(viewModel.setWeekday(day, on)),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Text(
              switch (viewModel.next) {
                null => 'No cards are due yet.',
                final next => 'Next: ${_nextText(context, next)}.',
              },
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
          ),
          if (viewModel.mayBeLate && !viewModel.isBlocked)
            ListTile(
              leading: const Icon(LucideIcons.clockAlert),
              title: const Text('It may come up to an hour late'),
              subtitle: const Text(
                'Allow exact times so it comes on the minute.',
              ),
              trailing: TextButton(
                onPressed: viewModel.allowExactTimes,
                child: const Text('Allow'),
              ),
            ),
        ],
      ],
    );
  }

  Future<void> _pickTime(
    BuildContext context,
    FlashcardReminderViewModel viewModel,
  ) async {
    final minute = viewModel.reminder.minute;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
    );
    if (picked != null) {
      await viewModel.setMinute(picked.hour * 60 + picked.minute);
    }
  }

  /// The days of the week, starting where the phone's calendar does.
  static List<int> _weekdays(BuildContext context) {
    final first = MaterialLocalizations.of(context).firstDayOfWeekIndex;
    // It counts from Sunday, 0.
    return [for (var i = 0; i < 7; i++) (first + i + 6) % 7 + 1];
  }

  static String _nextText(BuildContext context, CardsDue next) {
    final at = next.at.toLocal();
    final now = DateTime.now();
    final days = DateTime.utc(
      at.year,
      at.month,
      at.day,
    ).difference(DateTime.utc(now.year, now.month, now.day)).inDays;
    final day = switch (days) {
      0 => 'today',
      1 => 'tomorrow',
      _ => MaterialLocalizations.of(context).formatMediumDate(at),
    };
    final cards = next.count == 1 ? '1 card' : '${next.count} cards';
    return '$day at ${_time(context, at.hour * 60 + at.minute)}, $cards';
  }
}

const _dayNames = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

/// When [reminder] comes, such as "Every day at 7:00 PM".
String _when(BuildContext context, FlashcardReminder reminder) {
  final days = reminder.weekdays.length == 7
      ? 'Every day'
      : [
          for (var day = 1; day <= 7; day++)
            if (reminder.weekdays.contains(day)) _dayNames[day - 1],
        ].join(', ');
  return '$days at ${_time(context, reminder.minute)}';
}

String _time(BuildContext context, int minute) =>
    MaterialLocalizations.of(context).formatTimeOfDay(
      TimeOfDay(hour: minute ~/ 60, minute: minute % 60),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
