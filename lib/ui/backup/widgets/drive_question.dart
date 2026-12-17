import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/layout/window_size.dart';

/// Asks whether to back up to Google Drive: why, and what happens if the
/// user agrees. Shown before they sign in, so they know what they agree to.
class DriveQuestion extends StatelessWidget {
  const DriveQuestion({super.key});

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final device = deviceName(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
          child: Text(
            'Keep a copy of your notes in your Google Drive?',
            style: textTheme.headlineSmall,
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Text(
            'Your notes are saved on this $device either way. But a $device '
            'can get lost or broken. With a copy in your own Google Drive, '
            'you can bring your notebooks back on this $device or a new one.',
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
          child: Text('If you agree', style: textTheme.titleSmall),
        ),
        const _Point(
          icon: LucideIcons.circleUserRound,
          title: 'You sign in with Google',
          text: 'Google asks you to let LockIn Z save files in your Drive.',
        ),
        const _Point(
          icon: LucideIcons.folder,
          title: 'Your notes are copied to your Drive',
          text:
              'PDFs, images and recordings go in a "LockIn Z" folder. Your ink '
              'and settings go in a hidden folder only LockIn Z can see. They '
              'count toward your Google storage.',
        ),
        const _Point(
          icon: LucideIcons.cloudUpload,
          title: 'It asks before backing up',
          text: 'You can make it automatic on Wi-Fi instead.',
        ),
        const _Point(
          icon: LucideIcons.lock,
          title: 'Everything else stays private',
          text:
              "LockIn Z can't see your other files in Drive, and its makers "
              "can't see your notes.",
        ),
        _Point(
          icon: LucideIcons.cloudOff,
          title: 'You can stop any time',
          text:
              "Your notes stay on this $device, and what's already in your "
              'Drive stays there until you delete it.',
        ),
      ],
    );
  }
}

class _Point extends StatelessWidget {
  const _Point({required this.icon, required this.title, required this.text});

  final IconData icon;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(text),
    );
  }
}
