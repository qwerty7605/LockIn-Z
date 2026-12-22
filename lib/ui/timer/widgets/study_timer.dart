import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/study_timer.dart';
import '../../../routing/routes.dart';
import '../../core/floating_pill.dart';
import '../view_models/study_timer_view_model.dart';
import 'timer_choices.dart';
import '../../subjects/widgets/subjects_sheet.dart';

/// The study timer's button for a top bar: the time left while it runs or
/// is paused, otherwise a timer icon, or nothing if [onlyWhenActive]. Tells
/// the user when a part ends.
class StudyTimerButton extends StatelessWidget {
  const StudyTimerButton({
    super.key,
    this.onlyWhenActive = false,
    this.floating = false,
  });

  final bool onlyWhenActive;

  /// Whether it floats over a notebook's pages, small, instead of being in
  /// the top bar.
  final bool floating;

  @override
  Widget build(BuildContext context) => ChangeNotifierProvider(
    create: (context) => StudyTimerViewModel(
      settingsRepository: context.read(),
      reminderRepository: context.read(),
    ),
    child: _TimerButton(onlyWhenActive: onlyWhenActive, floating: floating),
  );
}

/// Opens the study timer's controls.
Future<void> showStudyTimer(BuildContext context) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (context) => ChangeNotifierProvider(
    create: (context) => StudyTimerViewModel(
      settingsRepository: context.read(),
      reminderRepository: context.read(),
      subjectRepository: context.read(),
      soundRepository: context.read(),
    ),
    child: const _TimerSheet(),
  ),
);

class _TimerButton extends StatefulWidget {
  const _TimerButton({required this.onlyWhenActive, required this.floating});

  final bool onlyWhenActive;
  final bool floating;

  @override
  State<_TimerButton> createState() => _TimerButtonState();
}

class _TimerButtonState extends State<_TimerButton> {
  StreamSubscription<TimerPhase>? _finished;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _finished ??= context.read<StudyTimerViewModel>().finished.listen(
      _tellFinished,
    );
  }

  void _tellFinished(TimerPhase phase) {
    if (!mounted) return;
    tellTimerFinished(context, context.read<StudyTimerViewModel>(), phase);
  }

  @override
  void dispose() {
    _finished?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<StudyTimerViewModel>();
    if (viewModel.isActive) {
      final timer = viewModel.timer;
      final icon = timer.isPaused
          ? LucideIcons.pause
          : timer.phase.isBreak
          ? LucideIcons.coffee
          : LucideIcons.timer;
      final left = formatTimeLeft(viewModel.left);
      if (widget.floating) {
        return MergeSemantics(
          child: Semantics(
            button: true,
            child: Tooltip(
              message: 'Study timer',
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => showStudyTimer(context),
                // Room for a finger around it.
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(8, 8, 0, 8),
                  child: FloatingPill(
                    icon: Icon(
                      icon,
                      size: 14,
                      color: Theme.of(context).colorScheme.onSurfaceVariant,
                    ),
                    text: left,
                    spoken: '$left left',
                  ),
                ),
              ),
            ),
          ),
        );
      }
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Tooltip(
          message: 'Study timer',
          child: ActionChip(
            avatar: Icon(icon, size: 18),
            label: Text(left),
            onPressed: () => showStudyTimer(context),
          ),
        ),
      );
    }
    if (widget.onlyWhenActive) return const SizedBox.shrink();
    return IconButton(
      tooltip: 'Study timer',
      icon: const Icon(LucideIcons.timer),
      onPressed: () => showStudyTimer(context),
    );
  }
}

/// [left] as minutes and seconds, with hours when there are any.
String formatTimeLeft(Duration left) {
  String two(int n) => n.toString().padLeft(2, '0');
  final seconds = (left.inMilliseconds / 1000).ceil();
  final hours = seconds ~/ 3600;
  final minutes = seconds ~/ 60 % 60;
  final rest = seconds % 60;
  return hours > 0
      ? '$hours:${two(minutes)}:${two(rest)}'
      : '${two(minutes)}:${two(rest)}';
}

class _TimerSheet extends StatelessWidget {
  const _TimerSheet();

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<StudyTimerViewModel>();
    final timer = viewModel.timer;
    final theme = Theme.of(context);
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('Study timer', style: theme.textTheme.titleLarge),
            const SizedBox(height: 16),
            Text(timer.partLabel, style: theme.textTheme.titleMedium),
            Semantics(
              label: 'Time left',
              child: Text(
                formatTimeLeft(viewModel.left),
                style: theme.textTheme.displayLarge?.copyWith(
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 8),
            _SubjectChoice(viewModel: viewModel),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.center,
              children: [
                if (timer.isRunning)
                  FilledButton.icon(
                    onPressed: viewModel.pause,
                    icon: const Icon(LucideIcons.pause),
                    label: const Text('Pause'),
                  )
                else
                  FilledButton.icon(
                    onPressed: viewModel.start,
                    icon: const Icon(LucideIcons.play),
                    label: Text(
                      timer.isPaused
                          ? 'Resume'
                          : 'Start ${timer.phase.label.toLowerCase()}',
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: viewModel.skip,
                  icon: const Icon(LucideIcons.skipForward),
                  label: Text(
                    timer.phase.isBreak ? 'Skip break' : 'Skip to break',
                  ),
                ),
                if (viewModel.isActive ||
                    timer.round > 1 ||
                    timer.phase.isBreak)
                  OutlinedButton.icon(
                    onPressed: viewModel.stop,
                    icon: const Icon(LucideIcons.square),
                    label: const Text('Stop'),
                  ),
                OutlinedButton.icon(
                  onPressed: () {
                    final router = GoRouter.of(context);
                    Navigator.pop(context);
                    unawaited(router.push(Routes.focusPath));
                  },
                  icon: const Icon(LucideIcons.maximize),
                  label: const Text('Focus view'),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Focused today: ${_minutes(viewModel.focusMinutesToday)}',
                    style: theme.textTheme.bodyLarge,
                  ),
                ),
                TextButton.icon(
                  onPressed: () {
                    final router = GoRouter.of(context);
                    Navigator.pop(context);
                    unawaited(router.push(Routes.statsPath));
                  },
                  icon: const Icon(LucideIcons.chartColumn),
                  label: const Text('Study time'),
                ),
              ],
            ),
            const Divider(height: 32),
            _Stepper(
              label: 'Focus',
              value: timer.focus.inMinutes,
              step: 5,
              unit: 'min',
              max: StudyTimer.maxMinutes,
              onChanged: (value) =>
                  viewModel.setLengths(focus: Duration(minutes: value)),
            ),
            _Stepper(
              label: 'Break',
              value: timer.shortBreak.inMinutes,
              step: 1,
              unit: 'min',
              max: StudyTimer.maxMinutes,
              onChanged: (value) =>
                  viewModel.setLengths(shortBreak: Duration(minutes: value)),
            ),
            _Stepper(
              label: 'Long break',
              value: timer.longBreak.inMinutes,
              step: 5,
              unit: 'min',
              max: StudyTimer.maxMinutes,
              onChanged: (value) =>
                  viewModel.setLengths(longBreak: Duration(minutes: value)),
            ),
            _Stepper(
              label: 'Rounds before a long break',
              value: timer.rounds,
              step: 1,
              unit: '',
              max: StudyTimer.maxRounds,
              onChanged: (value) => viewModel.setLengths(rounds: value),
            ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Start the next part by itself'),
              subtitle: const Text(
                'Breaks and focus follow each other until the long break.',
              ),
              value: timer.autoStart,
              onChanged: viewModel.setAutoStart,
            ),
            const Divider(height: 32),
            AlarmChoice(viewModel: viewModel),
            const SizedBox(height: 24),
            CalmSoundChoice(viewModel: viewModel),
            const SizedBox(height: 16),
            Text(
              'The timer keeps going while you use other notebooks or close '
              'the app.',
              textAlign: TextAlign.center,
              style: theme.textTheme.bodySmall,
            ),
          ],
        ),
      ),
    );
  }

  static String _minutes(int minutes) =>
      minutes < 60 ? '$minutes min' : '${minutes ~/ 60} h ${minutes % 60} min';
}

/// What's being studied: no subject, or one of the user's, with a way to
/// add or change them.
class _SubjectChoice extends StatelessWidget {
  const _SubjectChoice({required this.viewModel});

  final StudyTimerViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final subjects = viewModel.subjects;
    final picked = viewModel.subject;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      alignment: WrapAlignment.center,
      children: [
        if (subjects.isNotEmpty)
          ChoiceChip(
            label: const Text('No subject'),
            selected: picked == null,
            onSelected: (_) => viewModel.setSubject(null),
          ),
        for (final subject in subjects)
          ChoiceChip(
            avatar: CircleAvatar(
              backgroundColor: Color(subject.color),
              radius: 6,
            ),
            label: Text(subject.name),
            selected: subject == picked,
            onSelected: (_) => viewModel.setSubject(subject),
          ),
        ActionChip(
          avatar: Icon(
            subjects.isEmpty ? LucideIcons.plus : LucideIcons.pencil,
            size: 16,
          ),
          label: Text(subjects.isEmpty ? 'Add subjects' : 'Edit subjects'),
          onPressed: () => showSubjectsSheet(context),
        ),
      ],
    );
  }
}

/// A number with buttons to make it smaller or bigger by [step], from 1 to
/// [max].
class _Stepper extends StatelessWidget {
  const _Stepper({
    required this.label,
    required this.value,
    required this.step,
    required this.unit,
    required this.max,
    required this.onChanged,
  });

  final String label;
  final int value;
  final int step;
  final String unit;
  final int max;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    // Steps land on multiples of [step], but never below 1.
    final smaller = value <= step ? 1 : ((value - 1) ~/ step) * step;
    final bigger = ((value ~/ step) + 1) * step;
    return Row(
      children: [
        Expanded(child: Text(label)),
        IconButton(
          tooltip: 'Less $label',
          onPressed: value > 1 ? () => onChanged(smaller) : null,
          icon: const Icon(LucideIcons.minus),
        ),
        SizedBox(
          width: 64,
          child: Text(
            unit.isEmpty ? '$value' : '$value $unit',
            textAlign: TextAlign.center,
          ),
        ),
        IconButton(
          tooltip: 'More $label',
          onPressed: value < max
              ? () => onChanged(bigger.clamp(1, max).toInt())
              : null,
          icon: const Icon(LucideIcons.plus),
        ),
      ],
    );
  }
}
