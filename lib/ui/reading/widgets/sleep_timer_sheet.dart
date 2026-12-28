import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/layout/window_size.dart';
import '../view_models/reading_view_model.dart';

/// Picks after how long reading pauses by itself, or turns that off.
Future<void> showSleepTimerSheet(
  BuildContext context,
  ReadingViewModel reading,
) => showModalBottomSheet<void>(
  context: context,
  showDragHandle: true,
  isScrollControlled: true,
  useSafeArea: true,
  builder: (context) => ListView(
    shrinkWrap: true,
    padding: EdgeInsets.only(bottom: 16 + coveredBottom(context)),
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 4),
        child: Text(
          'Sleep timer',
          style: Theme.of(context).textTheme.titleLarge,
        ),
      ),
      const Padding(
        padding: EdgeInsets.fromLTRB(24, 0, 24, 8),
        child: Text(
          'Reading pauses after this long, at the end of the sentence. It '
          'stays off until you pick a time.',
        ),
      ),
      for (final after in [null, ...ReadingViewModel.sleepTimes])
        ListTile(
          contentPadding: const EdgeInsets.symmetric(horizontal: 24),
          title: Text(after == null ? 'Off' : '${after.inMinutes} minutes'),
          selected: after == reading.sleepsAfter,
          trailing: after == reading.sleepsAfter
              ? const Icon(LucideIcons.check)
              : null,
          onTap: () {
            Navigator.pop(context);
            reading.setSleep(after);
          },
        ),
    ],
  ),
);
