import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../routing/routes.dart';
import '../../core/choice_bar.dart';
import '../../core/layout/beside_menu.dart';
import '../../core/layout/window_size.dart';
import '../../core/screen_title.dart';
import '../../timer/widgets/study_timer.dart';
import '../view_models/study_stats_view_model.dart';

/// How much the user focused with the study timer, by week, month and
/// year, with totals.
class StudyStatsScreen extends StatelessWidget {
  const StudyStatsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<StudyStatsViewModel>();
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        title: const ScreenTitle('Statistics'),
        actions: [
          // The menu beside it has them too.
          if (!BesideMenu.isShownTo(context))
            TextButton.icon(
              onPressed: () => context.push(Routes.friendsPath),
              icon: const Icon(LucideIcons.users),
              label: const Text('Friends'),
            ),
        ],
      ),
      body: viewModel.isLoading
          ? const Center(child: CircularProgressIndicator())
          : viewModel.hasNoTime
          ? const _NoTime()
          : ListView(
              padding:
                  const EdgeInsets.symmetric(vertical: 16) +
                  columnMargins(context),
              children: [
                _Totals({
                  'Today': formatStudyTime(viewModel.todaySeconds),
                  'This week': formatStudyTime(viewModel.thisWeekSeconds),
                  'This month': formatStudyTime(viewModel.thisMonthSeconds),
                  'Streak': viewModel.streak == 1
                      ? '1 day'
                      : '${viewModel.streak} days',
                }),
                const SizedBox(height: 24),
                ChoiceBar(
                  choices: {
                    for (final period in StatsPeriod.values)
                      period: period.label,
                  },
                  picked: viewModel.period,
                  onPicked: viewModel.setPeriod,
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    IconButton(
                      tooltip: 'Before',
                      icon: const Icon(LucideIcons.chevronLeft),
                      onPressed: () => viewModel.move(-1),
                    ),
                    Expanded(
                      child: Text(
                        viewModel.title,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleMedium,
                      ),
                    ),
                    IconButton(
                      tooltip: 'After',
                      icon: const Icon(LucideIcons.chevronRight),
                      onPressed: viewModel.isCurrent
                          ? null
                          : () => viewModel.move(1),
                    ),
                  ],
                ),
                Text(
                  'Total ${formatStudyTime(viewModel.periodSeconds)} · '
                  '${formatStudyTime(viewModel.dailyAverageSeconds)} a day '
                  'on average',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(height: 220, child: StudyBars(bars: viewModel.bars)),
                if (viewModel.bySubject case final times
                    when times.isNotEmpty) ...[
                  const SizedBox(height: 24),
                  Text('By subject', style: theme.textTheme.titleMedium),
                  const SizedBox(height: 8),
                  for (final time in times)
                    _SubjectRow(time: time, of: times.first.seconds),
                ],
              ],
            ),
    );
  }
}

/// Says where the times come from, as there are none yet.
class _NoTime extends StatelessWidget {
  const _NoTime();

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.symmetric(vertical: 32) + columnMargins(context),
    children: [
      Icon(
        LucideIcons.chartColumn,
        size: 48,
        color: Theme.of(context).colorScheme.primary,
      ),
      const SizedBox(height: 16),
      Text(
        'No time studied yet',
        textAlign: TextAlign.center,
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 8),
      const Text(
        'Focus with the study timer. Your time is added up here by day, week, '
        'month and subject.',
        textAlign: TextAlign.center,
      ),
      const SizedBox(height: 16),
      Center(
        child: FilledButton(
          onPressed: () => showStudyTimer(context),
          child: const Text('Study timer'),
        ),
      ),
    ],
  );
}

/// A subject and its time, over a bar as long as its share of [of], the most.
class _SubjectRow extends StatelessWidget {
  const _SubjectRow({required this.time, required this.of});

  final SubjectTime time;
  final int of;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(time.name, style: theme.textTheme.bodyLarge),
              ),
              const SizedBox(width: 12),
              Text(
                formatStudyTime(time.seconds),
                style: theme.textTheme.bodyMedium,
              ),
            ],
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: of == 0 ? 0 : time.seconds / of,
              minHeight: 8,
              color: Color(time.color),
              backgroundColor: theme.colorScheme.surfaceContainerHighest,
            ),
          ),
        ],
      ),
    );
  }
}

/// Totals in boxes of one size from margin to margin: two in a row on a
/// phone, and all four where there's room.
class _Totals extends StatelessWidget {
  const _Totals(this.totals);

  /// Each with its name.
  final Map<String, String> totals;

  static const _apart = 12.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final across = constraints.maxWidth < 560 ? 2 : totals.length;
      final boxes = [
        for (final MapEntry(key: name, value: total) in totals.entries)
          Expanded(child: _Total(name, total)),
      ];
      return Column(
        spacing: _apart,
        children: [
          for (var i = 0; i < boxes.length; i += across)
            Row(spacing: _apart, children: boxes.sublist(i, i + across)),
        ],
      );
    },
  );
}

class _Total extends StatelessWidget {
  const _Total(this.name, this.total);

  final String name;
  final String total;

  @override
  Widget build(BuildContext context) {
    final texts = Theme.of(context).textTheme;
    // Each on one line, however big the words are.
    Widget line(String words, TextStyle? style) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(words, maxLines: 1, style: style),
    );
    return MergeSemantics(
      child: Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
          child: SizedBox(
            width: double.infinity,
            child: Column(
              spacing: 4,
              children: [
                line(name, texts.labelLarge),
                line(total, texts.titleLarge),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A bar for each day or month, as tall as its focus time, the longest
/// filling the height. Tap a bar to see its time.
class StudyBars extends StatelessWidget {
  const StudyBars({super.key, required this.bars});

  final List<StatsBar> bars;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final textTheme = Theme.of(context).textTheme;
    final most = bars.fold(0, (a, bar) => bar.seconds > a ? bar.seconds : a);
    return Column(
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final bar in bars)
                Expanded(
                  child: Tooltip(
                    message: '${bar.name}: ${formatStudyTime(bar.seconds)}',
                    triggerMode: TooltipTriggerMode.tap,
                    child: Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: bars.length > 12 ? 1 : 6,
                      ),
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        child: FractionallySizedBox(
                          // As wide as its day: a box with nothing in it
                          // would have no width.
                          widthFactor: 1,
                          heightFactor: most == 0
                              ? 0.01
                              : (bar.seconds / most).clamp(0.01, 1.0),
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              color: bar.isNow
                                  ? colors.primary
                                  : colors.primary.withValues(
                                      alpha:
                                          colors.brightness == Brightness.dark
                                          ? 0.6
                                          : 0.45,
                                    ),
                              borderRadius: const BorderRadius.vertical(
                                top: Radius.circular(4),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 6),
        Row(
          children: [
            for (final bar in bars)
              Expanded(
                child: Text(
                  bar.label,
                  textAlign: TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.visible,
                  softWrap: false,
                  style: textTheme.labelSmall,
                ),
              ),
          ],
        ),
      ],
    );
  }
}
