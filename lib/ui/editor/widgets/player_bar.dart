import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/clock_text.dart';
import '../view_models/editor_view_model.dart';

/// Plays the recording being listened to: where it is, play and pause,
/// skipping, speed and closing. Shows under the page, and writing goes on
/// while it plays.
class PlayerBar extends StatelessWidget {
  const PlayerBar({super.key, required this.viewModel});

  final EditorViewModel viewModel;

  static const speeds = [0.75, 1.0, 1.25, 1.5, 2.0];
  static const _skip = Duration(seconds: 10);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Theme.of(context).colorScheme.surfaceContainer,
      child: SafeArea(
        top: false,
        child: Padding(
          // The buttons at the ends have 12 of their own.
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12),
                child: _PlaybackSlider(viewModel: viewModel),
              ),
              Row(
                children: [
                  // As wide as the other end, so play stays in the middle.
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: _SpeedButton(viewModel: viewModel),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Back 10 seconds',
                    icon: const Icon(Icons.replay_10),
                    onPressed: () => viewModel.skipPlayback(-_skip),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filled(
                    tooltip: viewModel.isPlaying ? 'Pause' : 'Play',
                    iconSize: 32,
                    icon: Icon(
                      viewModel.isPlaying ? Icons.pause : Icons.play_arrow,
                    ),
                    onPressed: () =>
                        viewModel.recordsElsewhere && !viewModel.isPlaying
                        ? tellRecordsElsewhere(context)
                        : viewModel.togglePlaying(),
                  ),
                  const SizedBox(width: 8),
                  IconButton(
                    tooltip: 'Forward 10 seconds',
                    icon: const Icon(Icons.forward_10),
                    onPressed: () => viewModel.skipPlayback(_skip),
                  ),
                  Expanded(
                    child: Align(
                      alignment: AlignmentDirectional.centerEnd,
                      child: IconButton(
                        tooltip: 'Close player',
                        icon: const Icon(LucideIcons.x),
                        onPressed: viewModel.closePlayer,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Says why this notebook can't record or play a recording now: the one
/// beside it is recording.
void tellRecordsElsewhere(BuildContext context) => ScaffoldMessenger.of(context)
  ..hideCurrentSnackBar()
  ..showSnackBar(
    const SnackBar(
      content: Text("You're recording in the other notebook. Stop that first."),
    ),
  );

/// How far the recording has played, to drag to another moment, between
/// the time so far and its length.
class _PlaybackSlider extends StatefulWidget {
  const _PlaybackSlider({required this.viewModel});

  final EditorViewModel viewModel;

  @override
  State<_PlaybackSlider> createState() => _PlaybackSliderState();
}

class _PlaybackSliderState extends State<_PlaybackSlider> {
  /// Where the slider is being dragged to, while it is.
  Duration? _dragging;

  @override
  Widget build(BuildContext context) {
    final viewModel = widget.viewModel;
    final length = viewModel.playbackDuration.inMilliseconds;
    final style = Theme.of(context).textTheme.labelMedium
        ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]);
    return ValueListenableBuilder(
      valueListenable: viewModel.playbackPosition,
      builder: (context, position, _) {
        final shown = _dragging ?? position;
        return Row(
          children: [
            Text(clockText(shown), style: style),
            Expanded(
              child: Slider(
                value: shown.inMilliseconds.clamp(0, length).toDouble(),
                max: length > 0 ? length.toDouble() : 1,
                semanticFormatterCallback: (value) =>
                    clockText(Duration(milliseconds: value.round())),
                onChanged: length > 0
                    ? (value) => setState(
                        () => _dragging = Duration(milliseconds: value.round()),
                      )
                    : null,
                onChangeEnd: (value) {
                  viewModel.seekPlayback(Duration(milliseconds: value.round()));
                  setState(() => _dragging = null);
                },
              ),
            ),
            Text(clockText(viewModel.playbackDuration), style: style),
          ],
        );
      },
    );
  }
}

class _SpeedButton extends StatelessWidget {
  const _SpeedButton({required this.viewModel});

  final EditorViewModel viewModel;

  @override
  Widget build(BuildContext context) => PopupMenuButton<double>(
    tooltip: 'Playback speed',
    initialValue: viewModel.playbackSpeed,
    onSelected: viewModel.setPlaybackSpeed,
    itemBuilder: (context) => [
      for (final speed in PlayerBar.speeds)
        PopupMenuItem(value: speed, child: Text(speedLabel(speed))),
    ],
    child: Padding(
      padding: const EdgeInsets.all(12),
      child: Text(
        speedLabel(viewModel.playbackSpeed),
        style: Theme.of(context).textTheme.labelLarge,
      ),
    ),
  );
}

/// [speed] as the player shows it, such as "1×" or "1.25×".
String speedLabel(double speed) =>
    '${speed == speed.roundToDouble() ? speed.round() : speed}×';
