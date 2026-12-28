import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/layout/window_size.dart';
import '../../core/screen_title.dart';
import '../view_models/permissions_view_model.dart';

/// Says what the app uses on the device and why, then has the device ask for
/// it. Opens by itself the first time the app does.
class PermissionsScreen extends StatelessWidget {
  const PermissionsScreen({super.key});

  Future<void> _continue(BuildContext context) async {
    await context.read<PermissionsViewModel>().ask();
    if (context.mounted) context.pop();
  }

  @override
  Widget build(BuildContext context) {
    final isAsking = context.watch<PermissionsViewModel>().isAsking;
    final device = deviceName(context);
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const ScreenTitle('Welcome to LockIn Z'),
      ),
      body: SafeArea(
        top: false,
        bottom: false,
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 8),
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                  child: Text(
                    'What it uses on your $device',
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                ),
                const ListTile(
                  leading: Icon(LucideIcons.mic),
                  title: Text('Microphone'),
                  subtitle: Text(
                    'To record a class or your own voice while you take notes. '
                    "It's only on while you're recording.",
                  ),
                ),
                const ListTile(
                  leading: Icon(LucideIcons.bell),
                  title: Text('Notifications'),
                  subtitle: Text(
                    'For calendar reminders, alarms and the study timer, and to '
                    "show that it's still recording while you use another app.",
                  ),
                ),
                ListTile(
                  leading: const Icon(LucideIcons.folder),
                  title: const Text('Storage'),
                  subtitle: Text(
                    'Your notes are saved on your $device and work without '
                    'internet. Backups of them, and your PDFs, pictures and '
                    'recordings, are also in the LockIn Z folder in '
                    'Documents. They stay there if the app is deleted, and '
                    'other apps can open the files.',
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Text(
                    'When you tap Continue, your $device asks about the ones '
                    'that need your OK. You can say no, and change your mind '
                    "later in your $device's settings.",
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
          child: Center(
            heightFactor: 1,
            child: FilledButton(
              onPressed: isAsking ? null : () => _continue(context),
              child: const Text('Continue'),
            ),
          ),
        ),
      ),
    );
  }
}
