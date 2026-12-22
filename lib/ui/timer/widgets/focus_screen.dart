import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/services/screen_awake.dart';
import '../../../domain/models/study_timer.dart';
import '../view_models/study_timer_view_model.dart';
import 'study_timer.dart';
import 'timer_choices.dart';

/// The study timer over the whole screen, big enough to see from across a
/// desk. The screen stays on, and the phone's bars hide, while it shows.
class FocusScreen extends StatefulWidget {
  const FocusScreen({super.key, this.screenAwake = const ScreenAwake()});

  final ScreenAwake screenAwake;

  @override
  State<FocusScreen> createState() => _FocusScreenState();
}

class _FocusScreenState extends State<FocusScreen> {
  StreamSubscription<TimerPhase>? _finished;

  @override
  void initState() {
    super.initState();
    unawaited(_keepOn(true));
    unawaited(
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _finished ??= context.read<StudyTimerViewModel>().finished.listen((phase) {
      if (mounted) {
        tellTimerFinished(context, context.read<StudyTimerViewModel>(), phase);
      }
    });
  }

  Future<void> _keepOn(bool on) async {
    try {
      await widget.screenAwake.keepOn(on);
    } catch (error, stackTrace) {
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'focus view',
        ),
      );
    }
  }

  @override
  void dispose() {
    unawaited(_finished?.cancel());
    unawaited(_keepOn(false));
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<StudyTimerViewModel>();
    final timer = viewModel.timer;
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final left = viewModel.left;
    final length = timer.lengthOf(timer.phase);
    final done = length == Duration.zero
        ? 0.0
        : 1 - left.inMilliseconds / length.inMilliseconds;
    // Moves a few pixels each minute, so nothing stays on the same spot of
    // the screen for long.
    final minute = DateTime.now().minute;
    final drift = Offset(
      6 * math.sin(minute * 0.9),
      6 * math.cos(minute * 1.3),
    );
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            children: [
              Row(
                children: [
                  IconButton(
                    tooltip: 'Leave focus view',
                    icon: const Icon(LucideIcons.x),
                    onPressed: () => Navigator.maybePop(context),
                  ),
                  const Spacer(),
                  TextButton.icon(
                    onPressed: () => _chooseSound(context),
                    icon: Icon(
                      timer.calm == CalmSound.none
                          ? LucideIcons.volumeX
                          : LucideIcons.volume2,
                    ),
                    label: Text(
                      timer.calm == CalmSound.none
                          ? 'Calm sound'
                          : timer.calm.label,
                    ),
                  ),
                ],
              ),
              Expanded(
                child: Transform.translate(
                  offset: drift,
                  child: LayoutBuilder(
                    builder: (context, space) {
                      final size = math.min(
                        math.min(space.maxWidth, space.maxHeight) - 16,
                        520.0,
                      );
                      return Center(
                        child: SizedBox.square(
                          dimension: size,
                          child: CustomPaint(
                            painter: _Ring(
                              done: done.clamp(0.0, 1.0),
                              track: colors.surfaceContainerHighest,
                              fill: timer.phase.isBreak
                                  ? colors.tertiary
                                  : colors.primary,
                            ),
                            child: Padding(
                              padding: EdgeInsets.all(size * 0.12),
                              child: _Middle(viewModel: viewModel),
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
              Wrap(
                spacing: 12,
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
                ],
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
      ),
    );
  }

  void _chooseSound(BuildContext context) {
    final viewModel = context.read<StudyTimerViewModel>();
    unawaited(
      showModalBottomSheet<void>(
        context: context,
        showDragHandle: true,
        isScrollControlled: true,
        builder: (context) => ChangeNotifierProvider.value(
          value: viewModel,
          child: Consumer<StudyTimerViewModel>(
            builder: (context, viewModel, _) => SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
                child: CalmSoundChoice(viewModel: viewModel),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// What's inside the ring: the part, the time left, and the subject.
class _Middle extends StatelessWidget {
  const _Middle({required this.viewModel});

  final StudyTimerViewModel viewModel;

  @override
  Widget build(BuildContext context) {
    final timer = viewModel.timer;
    final theme = Theme.of(context);
    final subject = viewModel.subject;
    return FittedBox(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            timer.phase == TimerPhase.focus
                ? 'Focus · round ${timer.round} of ${timer.rounds}'
                : timer.phase.label,
            style: theme.textTheme.titleLarge,
          ),
          Semantics(
            label: 'Time left',
            child: Text(
              formatTimeLeft(viewModel.left),
              style: theme.textTheme.displayLarge?.copyWith(
                fontSize: 88,
                fontWeight: FontWeight.w500,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
          if (subject != null)
            Text(subject.name, style: theme.textTheme.titleMedium)
          else if (timer.isPaused)
            Text('Paused', style: theme.textTheme.titleMedium),
        ],
      ),
    );
  }
}

/// A ring that fills as the part goes on.
class _Ring extends CustomPainter {
  _Ring({required this.done, required this.track, required this.fill});

  final double done;
  final Color track;
  final Color fill;

  @override
  void paint(Canvas canvas, Size size) {
    final width = size.shortestSide * 0.035;
    final rect = (Offset.zero & size).deflate(width / 2);
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, 2 * math.pi, false, paint..color = track);
    if (done > 0) {
      canvas.drawArc(
        rect,
        -math.pi / 2,
        2 * math.pi * done,
        false,
        paint..color = fill,
      );
    }
  }

  @override
  bool shouldRepaint(_Ring old) =>
      old.done != done || old.track != track || old.fill != fill;
}
