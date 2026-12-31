import 'dart:async';

import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../domain/models/study_timer.dart';
import '../../../routing/routes.dart';
import '../../core/even.dart';
import '../../core/floating_pill.dart';
import '../../core/sheet.dart';
import '../../subjects/widgets/subject_field.dart';
import '../../subjects/widgets/subjects_sheet.dart';
import '../view_models/study_timer_view_model.dart';
import 'timer_choices.dart';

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
Future<void> showStudyTimer(BuildContext context) => showSheet<void>(
  context,
  builder: (context) => ChangeNotifierProvider(
    create: (context) => StudyTimerViewModel(
      settingsRepository: context.read(),
      reminderRepository: context.read(),
      subjectRepository: context.read(),
      soundRepository: context.read(),
      ownSoundRepository: context.read(),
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
                child: Padding(
                  padding: FloatingPill.touchArea,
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

/// The sides of what isn't a row, which has them of its own.
const _sides = EdgeInsets.symmetric(horizontal: sheetMargin);

class _TimerSheet extends StatelessWidget {
  const _TimerSheet();

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<StudyTimerViewModel>();
    final timer = viewModel.timer;
    final texts = Theme.of(context).textTheme;
    void open(String path) {
      final router = GoRouter.of(context);
      Navigator.pop(context);
      unawaited(router.push(path));
    }

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.only(bottom: 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: sheetRowWithButton,
              child: Row(
                children: [
                  Expanded(child: Text('Study timer', style: texts.titleLarge)),
                  TextButton.icon(
                    onPressed: () => open(Routes.focusPath),
                    icon: const Icon(LucideIcons.maximize),
                    label: const Text('Full screen'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Padding(
              padding: _sides,
              child: Text(
                timer.partLabel,
                textAlign: TextAlign.center,
                style: texts.titleMedium,
              ),
            ),
            Padding(
              padding: _sides,
              child: Semantics(
                label: 'Time left',
                child: Text(
                  formatTimeLeft(viewModel.left),
                  textAlign: TextAlign.center,
                  style: texts.displayLarge?.copyWith(
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            _SubjectChoice(viewModel: viewModel),
            const SizedBox(height: 16),
            Padding(
              padding: _sides,
              child: TimerStartButton(
                viewModel: viewModel,
                start: 'Start ${timer.phase.label.toLowerCase()}',
              ),
            ),
            const SizedBox(height: 4),
            // Both are always there, so nothing moves under a finger.
            Padding(
              padding: _sides,
              child: EvenRow(
                children: [
                  TimerSkipButton(viewModel: viewModel),
                  OutlinedButton.icon(
                    onPressed: viewModel.canStop ? viewModel.stop : null,
                    icon: const Icon(LucideIcons.square),
                    label: const Text('Stop'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            ListTile(
              title: const Text('Focused today'),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  Text(
                    _minutes(viewModel.focusMinutesToday),
                    style: texts.bodyLarge,
                  ),
                  const Icon(LucideIcons.chevronRight),
                ],
              ),
              onTap: () => open(Routes.statsPath),
            ),
            const _Line(),
            _Fold(
              title: 'Timer settings',
              summary:
                  '${timer.focus.inMinutes} min focus, '
                  '${timer.shortBreak.inMinutes} min break',
              children: [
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
                  onChanged: (value) => viewModel.setLengths(
                    shortBreak: Duration(minutes: value),
                  ),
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
                  title: const Text('Auto-start next session'),
                  subtitle: const Text(
                    'Breaks and focus follow each other until the long break.',
                  ),
                  value: timer.autoStart,
                  onChanged: viewModel.setAutoStart,
                ),
              ],
            ),
            const _Line(),
            _Fold(
              title: 'Sounds',
              summary: [
                alarmName(context, timer.alarm),
                if (timer.calm != CalmSound.none)
                  '${calmName(timer.calm)} '
                      '${viewModel.isSoundPaused ? 'paused' : 'while you focus'}',
              ].join(', '),
              children: [
                Padding(
                  padding: _sides,
                  child: AlarmChoice(viewModel: viewModel),
                ),
                const SizedBox(height: 24),
                Padding(
                  padding: _sides,
                  child: CalmSoundChoice(viewModel: viewModel),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _minutes(int minutes) =>
      minutes < 60 ? '$minutes min' : '${minutes ~/ 60} h ${minutes % 60} min';
}

/// What's being studied, picked from one list, with a way to add or change
/// what's in it.
class _SubjectChoice extends StatelessWidget {
  const _SubjectChoice({required this.viewModel});

  final StudyTimerViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final subjects = viewModel.subjects;
    if (subjects.isEmpty) {
      return Padding(
        padding: _sides,
        child: OutlinedButton.icon(
          onPressed: () => showSubjectsSheet(context),
          icon: const Icon(LucideIcons.plus),
          label: const Text('Add subjects'),
        ),
      );
    }
    return Padding(
      padding: sheetRowWithButton,
      child: Row(
        children: [
          Expanded(
            child: SubjectField(
              subjects: subjects,
              picked: viewModel.subject?.id,
              none: 'No subject',
              onPicked: viewModel.setSubject,
            ),
          ),
          IconButton(
            tooltip: 'Edit subjects',
            icon: const Icon(LucideIcons.pencil),
            onPressed: () => showSubjectsSheet(context),
          ),
        ],
      ),
    );
  }
}

/// Between two parts of the sheet.
class _Line extends StatelessWidget {
  const _Line();

  @override
  Widget build(BuildContext context) =>
      const Divider(height: 1, indent: sheetMargin, endIndent: sheetMargin);
}

/// Settings under one line that says how they are now. A tap shows them.
class _Fold extends StatelessWidget {
  const _Fold({
    required this.title,
    required this.summary,
    required this.children,
  });

  final String title;
  final String summary;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return ExpansionTile(
      // Without the lines it has over and under it when it's open.
      shape: const Border(),
      collapsedShape: const Border(),
      textColor: colors.onSurface,
      iconColor: colors.onSurfaceVariant,
      childrenPadding: const EdgeInsets.only(bottom: 16),
      expandedCrossAxisAlignment: CrossAxisAlignment.stretch,
      title: Text(title),
      subtitle: Text(summary),
      children: children,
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
    return Padding(
      padding: sheetRowWithButton,
      child: Row(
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
      ),
    );
  }
}
