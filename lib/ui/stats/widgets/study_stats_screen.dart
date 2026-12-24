import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../routing/routes.dart';
import '../../core/screen_title.dart';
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
        title: const ScreenTitle('Study time'),
        actions: [
          TextButton.icon(
            onPressed: () => context.push(Routes.friendsPath),
            icon: const Icon(LucideIcons.users),
            label: const Text('Friends'),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: viewModel.isLoading
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              // Clear of the phone's own bars, whichever side they're on.
              padding:
                  const EdgeInsets.all(16) +
                  MediaQuery.paddingOf(context).copyWith(top: 0),
              children: [
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    _Total('Today', formatStudyTime(viewModel.todaySeconds)),
                    _Total(
                      'This week',
                      formatStudyTime(viewModel.thisWeekSeconds),
                    ),
                    _Total(
                      'This month',
                      formatStudyTime(viewModel.thisMonthSeconds),
                    ),
                    _Total(
                      'Streak',
                      viewModel.streak == 1
                          ? '1 day'
                          : '${viewModel.streak} days',
                    ),
                  ],
                ),
                const SizedBox(height: 24),
                Center(
                  child: SegmentedButton<StatsPeriod>(
                    segments: [
                      for (final period in StatsPeriod.values)
                        ButtonSegment(value: period, label: Text(period.label)),
                    ],
                    selected: {viewModel.period},
                    onSelectionChanged: (picked) =>
                        viewModel.setPeriod(picked.single),
                  ),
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

/// A subject's time, with a bar as long as its share of [of], the most.
class _SubjectRow extends StatelessWidget {
  const _SubjectRow({required this.time, required this.of});

  final SubjectTime time;
  final int of;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Container(
            width: 12,
            height: 12,
            decoration: BoxDecoration(
              color: Color(time.color),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            flex: 2,
            child: Text(
              time.name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodyLarge,
            ),
          ),
          Expanded(
            flex: 3,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: of == 0 ? 0 : time.seconds / of,
                minHeight: 8,
                color: Color(time.color),
                backgroundColor: theme.colorScheme.surfaceContainerHighest,
              ),
            ),
          ),
          SizedBox(
            width: 84,
            child: Text(
              formatStudyTime(time.seconds),
              textAlign: TextAlign.end,
              style: theme.textTheme.bodyMedium,
            ),
          ),
        ],
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: 150,
      child: Card(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: theme.textTheme.labelMedium),
              const SizedBox(height: 4),
              // On one line, however big the words are.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(value, style: theme.textTheme.titleLarge),
              ),
            ],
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
