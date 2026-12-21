import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/recording.dart';
import '../../core/clock_text.dart';
import '../view_models/editor_view_model.dart';

/// The notebook's recordings, newest first, to play or delete.
class RecordingsSheet extends StatelessWidget {
  const RecordingsSheet({
    super.key,
    required this.viewModel,
    required this.onPlay,
    required this.onDelete,
  });

  final EditorViewModel viewModel;
  final ValueChanged<Recording> onPlay;
  final ValueChanged<Recording> onDelete;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: viewModel,
    builder: (context, _) {
      final recordings = viewModel.recordings.reversed.toList();
      return SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
              child: Text(
                'Recordings',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            if (recordings.isEmpty)
              const Padding(
                padding: EdgeInsets.fromLTRB(24, 8, 24, 24),
                child: Text('No recordings left.'),
              ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  for (final recording in recordings)
                    _RecordingTile(
                      recording: recording,
                      onPlay: () => onPlay(recording),
                      onDelete: () => onDelete(recording),
                    ),
                ],
              ),
            ),
          ],
        ),
      );
    },
  );
}

class _RecordingTile extends StatelessWidget {
  const _RecordingTile({
    required this.recording,
    required this.onPlay,
    required this.onDelete,
  });

  final Recording recording;
  final VoidCallback onPlay;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final localizations = MaterialLocalizations.of(context);
    final startedAt = recording.startedAt.toLocal();
    final day = localizations.formatMediumDate(startedAt);
    final time = localizations.formatTimeOfDay(
      TimeOfDay.fromDateTime(startedAt),
      alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context),
    );
    // Unfinished: still recording, or being finished after being cut off.
    final duration = recording.duration;
    return ListTile(
      leading: Icon(
        duration == null ? LucideIcons.mic : LucideIcons.circlePlay,
      ),
      title: Text('$day, $time'),
      subtitle: Text(
        duration == null ? 'Not finished yet' : clockText(duration),
      ),
      enabled: duration != null,
      onTap: onPlay,
      trailing: IconButton(
        tooltip: 'Delete recording',
        icon: const Icon(LucideIcons.trash2),
        onPressed: duration == null ? null : onDelete,
      ),
    );
  }
}
