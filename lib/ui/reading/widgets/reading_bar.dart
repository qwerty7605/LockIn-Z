import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../domain/models/reading_preferences.dart';
import '../view_models/reading_view_model.dart';
import 'sleep_timer_sheet.dart';
import 'voice_sheet.dart';

/// Pause, back, on, the speed and the voice of what's being read, and the
/// sentence it's at.
class ReadingBar extends StatelessWidget {
  const ReadingBar({super.key, required this.reading, required this.onClose});

  final ReadingViewModel reading;
  final VoidCallback onClose;

  static String speedText(double speed) =>
      '${speed == speed.roundToDouble() ? speed.round() : speed}×';

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Material(
      elevation: 3,
      color: theme.colorScheme.surfaceContainer,
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: ListenableBuilder(
          listenable: reading,
          builder: (context, _) => Padding(
            padding: const EdgeInsets.fromLTRB(4, 8, 4, 4),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Text(
                      reading.isLoading
                          ? 'Reading the page…'
                          : reading.sentence,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
                ),
                if (reading.sleepsIn case final minutes?)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
                    child: Row(
                      children: [
                        const Icon(LucideIcons.moon, size: 16),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            'Pauses in $minutes min',
                            style: theme.textTheme.bodySmall,
                          ),
                        ),
                      ],
                    ),
                  ),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    MenuAnchor(
                      menuChildren: [
                        for (final speed in ReadingPreferences.speeds)
                          MenuItemButton(
                            leadingIcon: Icon(
                              speed == reading.speed ? LucideIcons.check : null,
                            ),
                            onPressed: () => reading.setSpeed(speed),
                            child: Text(speedText(speed)),
                          ),
                        MenuItemButton(
                          leadingIcon: const Icon(LucideIcons.languages),
                          onPressed: () => showVoiceSheet(context, reading),
                          child: const Text('Voice'),
                        ),
                        MenuItemButton(
                          leadingIcon: const Icon(LucideIcons.moon),
                          onPressed: () =>
                              showSleepTimerSheet(context, reading),
                          child: const Text('Sleep timer'),
                        ),
                      ],
                      builder: (context, menu, _) => Tooltip(
                        message: 'Speed, voice and sleep timer',
                        child: TextButton(
                          onPressed: () =>
                              menu.isOpen ? menu.close() : menu.open(),
                          child: Text(speedText(reading.speed)),
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Back a sentence',
                      onPressed: reading.isLoading ? null : reading.previous,
                      icon: const Icon(LucideIcons.skipBack),
                    ),
                    IconButton.filled(
                      tooltip: reading.isPlaying ? 'Pause' : 'Go on',
                      onPressed: reading.toggle,
                      icon: Icon(
                        reading.isPlaying
                            ? LucideIcons.pause
                            : LucideIcons.play,
                      ),
                    ),
                    IconButton(
                      tooltip: 'On a sentence',
                      onPressed: reading.isLoading ? null : reading.next,
                      icon: const Icon(LucideIcons.skipForward),
                    ),
                    IconButton(
                      tooltip: 'Stop reading',
                      onPressed: onClose,
                      icon: const Icon(LucideIcons.x),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// What to tell when reading ended by itself; null if there's nothing to.
String? readingEndText(ReadingEnd? why) => switch (why) {
  null || ReadingEnd.finished => null,
  ReadingEnd.nothingToRead => "There's nothing here to read aloud.",
  ReadingEnd.noVoice =>
    'This phone has no voice that works without internet. Get one in its '
        'settings, under "Text-to-speech".',
  ReadingEnd.failed => "Couldn't read this aloud.",
};
