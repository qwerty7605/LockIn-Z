import 'dart:async';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/outside_text.dart';
import '../../../domain/models/study_timer.dart';
import '../../core/ask.dart';
import '../../core/layout/window_size.dart';
import '../../core/problem_text.dart';
import '../view_models/study_timer_view_model.dart';

/// Tells the user a part of the study timer ended: what's next, and a way
/// to start it, or to pause it if it started by itself.
void tellTimerFinished(
  BuildContext context,
  StudyTimerViewModel viewModel,
  TimerPhase ended,
) {
  unawaited(HapticFeedback.vibrate());
  final timer = viewModel.timer;
  final next = timer.phase;
  final length = '${timer.lengthOf(next).inMinutes}-minute';
  final String message;
  final SnackBarAction action;
  if (timer.isRunning) {
    message = ended == TimerPhase.focus
        ? 'Focus done. Your $length ${next.label.toLowerCase()} has started.'
        : 'Break over. Focus has started.';
    action = SnackBarAction(label: 'Pause', onPressed: viewModel.pause);
  } else {
    message = ended == TimerPhase.focus
        ? 'Focus done. Time for a $length ${next.label.toLowerCase()}.'
        : 'Break over. Ready to focus?';
    action = SnackBarAction(
      label: 'Start ${next.label.toLowerCase()}',
      onPressed: viewModel.start,
    );
  }
  ScaffoldMessenger.of(context).showSnackBar(
    SnackBar(
      duration: const Duration(seconds: 10),
      persist: false,
      content: Text(message),
      action: action,
    ),
  );
}

/// Starts the timer, pauses it or goes on with it. Give it a place that sets
/// its width, so it's the same size whatever it says.
class TimerStartButton extends StatelessWidget {
  const TimerStartButton({
    super.key,
    required this.viewModel,
    this.start = 'Start',
  });

  final StudyTimerViewModel viewModel;

  /// What it says before the part shown has started.
  final String start;

  @override
  Widget build(BuildContext context) {
    final timer = viewModel.timer;
    return FilledButton.icon(
      onPressed: timer.isRunning ? viewModel.pause : viewModel.start,
      icon: Icon(timer.isRunning ? LucideIcons.pause : LucideIcons.play),
      label: Text(
        timer.isRunning
            ? 'Pause'
            : timer.isPaused
            ? 'Resume'
            : start,
      ),
    );
  }
}

/// Goes on to the next part.
class TimerSkipButton extends StatelessWidget {
  const TimerSkipButton({super.key, required this.viewModel});

  final StudyTimerViewModel viewModel;

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    onPressed: viewModel.skip,
    icon: const Icon(LucideIcons.skipForward),
    label: Text(viewModel.timer.phase.isBreak ? 'Skip break' : 'Skip to break'),
  );
}

/// What [alarm] is called on this device.
String alarmName(BuildContext context, TimerAlarm alarm) =>
    alarm == TimerAlarm.phone
    ? "The ${deviceName(context)}'s sound"
    : alarm.label;

/// The sound when a part ends; picking one plays it.
class AlarmChoice extends StatelessWidget {
  const AlarmChoice({super.key, required this.viewModel});

  final StudyTimerViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Sound when a session ends', style: theme.textTheme.titleSmall),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final alarm in TimerAlarm.values)
              ChoiceChip(
                avatar: Icon(switch (alarm) {
                  TimerAlarm.phone => deviceIcon(context),
                  TimerAlarm.silent => LucideIcons.bellOff,
                  _ => LucideIcons.bellRing,
                }, size: 18),
                label: Text(alarmName(context, alarm)),
                selected: viewModel.timer.alarm == alarm,
                onSelected: (_) => viewModel.setAlarm(alarm),
              ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          'Picking one plays it. While the ${deviceName(context)} is on '
          'silent, so is this.',
          style: theme.textTheme.bodySmall,
        ),
      ],
    );
  }
}

/// What [sound] is called in the middle of a sentence. The user's files keep
/// the names they gave them, but for the end of a long one.
String calmName(BackgroundSound sound) => switch (sound) {
  CalmSound() => sound.label.toLowerCase(),
  OwnSound() => '"${shortened(sound.label, 30).text}"',
};

const _soundFiles = XTypeGroup(
  label: 'Sounds',
  // Phones don't agree on what the last two are.
  mimeTypes: ['audio/*', 'application/ogg', 'application/x-flac'],
  uniformTypeIdentifiers: ['public.audio'],
);

/// The sound that plays while focus runs, one of the app's or a file of the
/// user's, and how loud.
class CalmSoundChoice extends StatefulWidget {
  const CalmSoundChoice({super.key, required this.viewModel, this.titleStyle});

  final StudyTimerViewModel viewModel;

  /// How its title looks when it's not one among others.
  final TextStyle? titleStyle;

  @override
  State<CalmSoundChoice> createState() => _CalmSoundChoiceState();
}

class _CalmSoundChoiceState extends State<CalmSoundChoice> {
  /// The volume while the slider is dragged, before it's kept.
  double? _dragged;

  static IconData _icon(CalmSound sound) => switch (sound) {
    CalmSound.none => LucideIcons.volumeX,
    CalmSound.rain => LucideIcons.cloudRain,
    CalmSound.waves => LucideIcons.waves,
    CalmSound.fire => LucideIcons.flame,
    CalmSound.fan => LucideIcons.fan,
    CalmSound.hum => LucideIcons.audioWaveform,
  };

  Future<void> _add() => widget.viewModel.addSound(() async {
    final file = await openFile(acceptedTypeGroups: const [_soundFiles]);
    return file == null ? null : (path: file.path, name: file.name);
  });

  Future<void> _delete(OwnSound sound) async {
    final delete = await ask(
      context,
      title: 'Delete "${sound.label}"?',
      text: "Only the app's copy is deleted, not the file you picked.",
      yes: 'Delete',
    );
    if (delete) await widget.viewModel.deleteSound(sound);
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    final timer = viewModel.timer;
    final theme = Theme.of(context);
    final volume = _dragged ?? timer.calmVolume;
    final problem = viewModel.soundProblem;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          'Background sound',
          style: widget.titleStyle ?? theme.textTheme.titleSmall,
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          children: [
            for (final sound in CalmSound.values)
              ChoiceChip(
                avatar: Icon(_icon(sound), size: 18),
                label: Text(sound.label),
                selected: timer.calm == sound,
                onSelected: (_) => viewModel.setCalm(sound),
              ),
            for (final sound in viewModel.ownSounds)
              _OwnSoundChip(
                sound: sound,
                isPicked: timer.calm == sound,
                onPicked: () => viewModel.setCalm(sound),
                onDelete: () => _delete(sound),
              ),
            ActionChip(
              avatar: viewModel.isAddingSound
                  ? const SizedBox.square(
                      dimension: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(LucideIcons.plus, size: 18),
              label: const Text('Add your own'),
              onPressed: _add,
            ),
          ],
        ),
        if (timer.calm != CalmSound.none)
          Row(
            children: [
              const Icon(LucideIcons.volume1, size: 20),
              Expanded(
                child: Slider(
                  label: 'How loud',
                  value: volume,
                  min: 0.05,
                  semanticFormatterCallback: (value) =>
                      '${(value * 100).round()}%',
                  onChanged: (value) {
                    setState(() => _dragged = value);
                    viewModel.changeCalmVolume(value);
                  },
                  onChangeEnd: (value) async {
                    await viewModel.setCalmVolume(value);
                    if (mounted) setState(() => _dragged = null);
                  },
                ),
              ),
              const Icon(LucideIcons.volume2, size: 20),
            ],
          ),
        const SizedBox(height: 4),
        if (problem != null)
          ProblemText(problem)
        else
          Text(
            viewModel.isSoundPaused
                ? 'Paused because your headphones came off. Tap the sound to '
                      'play it again.'
                : 'It plays while focus runs and the app is open, and stops '
                      'for breaks. Picking one plays a little of it.',
            style: theme.textTheme.bodySmall,
          ),
      ],
    );
  }
}

/// A sound file the user added, to pick or delete.
class _OwnSoundChip extends StatelessWidget {
  const _OwnSoundChip({
    required this.sound,
    required this.isPicked,
    required this.onPicked,
    required this.onDelete,
  });

  final OwnSound sound;
  final bool isPicked;
  final VoidCallback onPicked;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) => InputChip(
    avatar: const Icon(LucideIcons.music, size: 18),
    label: ConstrainedBox(
      // Files can have long names.
      constraints: BoxConstraints(
        maxWidth: math.min(
          MediaQuery.textScalerOf(context).scale(180),
          MediaQuery.sizeOf(context).width * 0.5,
        ),
      ),
      child: Text(sound.label, overflow: TextOverflow.ellipsis),
    ),
    selected: isPicked,
    onSelected: (_) => onPicked(),
    deleteIcon: const Icon(LucideIcons.x, size: 18),
    deleteButtonTooltipMessage: 'Delete ${sound.label}',
    onDeleted: onDelete,
  );
}
