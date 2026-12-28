import 'dart:async';

import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../data/services/alarms.dart';
import '../../core/layout/window_size.dart';
import '../view_models/alarms_view_model.dart';
import 'late_words.dart';

/// Opens the alarms' sound, when they ring, a test, and what to do when they
/// don't ring.
Future<void> showAlarmsSheet(BuildContext context) =>
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      useSafeArea: true,
      builder: (context) => ChangeNotifierProvider(
        create: (context) => AlarmsViewModel(
          reminderRepository: context.read(),
          plannerRepository: context.read(),
          scheduleRepository: context.read(),
        )..refresh(),
        child: const _Alarms(),
      ),
    );

class _Alarms extends StatefulWidget {
  const _Alarms();

  @override
  State<_Alarms> createState() => _AlarmsState();
}

class _AlarmsState extends State<_Alarms> {
  /// Looks again when the user comes back from the phone's settings.
  late final _lifecycle = AppLifecycleListener(
    onResume: () => unawaited(context.read<AlarmsViewModel>().refresh()),
  );

  @override
  void initState() {
    super.initState();
    _lifecycle;
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final viewModel = context.watch<AlarmsViewModel>();
    final theme = Theme.of(context);
    final device = deviceName(context);
    final state = viewModel.state;
    return ListView(
      shrinkWrap: true,
      padding: EdgeInsets.fromLTRB(8, 0, 8, 24 + coveredBottom(context)),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
          child: Text('Alarms', style: theme.textTheme.titleLarge),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
          child: Text(
            'They ring until you stop them, for up to 3 minutes, even with '
            'LockIn Z closed and your $device on silent.',
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        if (!state.canRing)
          _Problem(
            icon: LucideIcons.bellOff,
            title: "Alarms can't ring yet",
            text: "LockIn Z isn't allowed to show notifications.",
            onAllow: viewModel.allowNotifications,
          ),
        if (!state.onTime)
          _Problem(
            icon: LucideIcons.clockAlert,
            title: lateTitle(rings: true),
            text: lateText(context, rings: true),
            onAllow: viewModel.allowExactTimes,
          ),
        if (!state.fullScreen)
          _Problem(
            icon: LucideIcons.lock,
            title: 'Alarms are small on the locked screen',
            text:
                'Allow full screen notifications, so you see them when your '
                '$device is locked.',
            onAllow: viewModel.allowFullScreen,
          ),
        if (state.isSoft)
          _Problem(
            icon: LucideIcons.volumeX,
            title: 'Your alarm volume is low',
            text:
                "It's apart from the volume of music and calls on your "
                '$device.',
            button: 'Turn up',
            onAllow: viewModel.turnUp,
          ),
        if (viewModel.silenced case final silenced?)
          ListTile(
            leading: Icon(
              LucideIcons.alarmClockOff,
              color: theme.colorScheme.error,
            ),
            title: const Text("An alarm didn't ring"),
            subtitle: Text(
              '${silenced.title}, ${alarmTime(context, silenced.at)}. Your '
              '$device stopped it. See below what helps.',
            ),
          ),
        ListTile(
          leading: const Icon(LucideIcons.music),
          title: const Text('Sound'),
          subtitle: Text(
            viewModel.soundUnusable
                ? "LockIn Z can't open that sound. Pick another one, or make "
                      "it your $device's alarm sound."
                : state.sound.isEmpty
                ? "Your $device's alarm sound"
                : state.sound,
          ),
          trailing: const Icon(LucideIcons.chevronRight),
          onTap: viewModel.pickSound,
        ),
        ListTile(
          leading: const Icon(LucideIcons.alarmClock),
          title: const Text('Ring a test'),
          subtitle: Text(
            viewModel.isTesting
                ? 'It rings in a few seconds. Lock your $device or close the '
                      'app now.'
                : 'It rings in ${Alarms.testDelay.inSeconds} seconds, so you '
                      'can lock your $device or close the app first.',
          ),
          enabled: state.canRing,
          onTap: viewModel.isTesting ? null : viewModel.test,
        ),
        SwitchListTile(
          secondary: const Icon(LucideIcons.bellPlus),
          title: const Text('New reminders ring'),
          subtitle: const Text('Each one has its own switch too.'),
          value: viewModel.preferences.ring,
          onChanged: viewModel.setRing,
        ),
        SwitchListTile(
          secondary: const Icon(LucideIcons.presentation),
          title: const Text('Ring during classes too'),
          subtitle: const Text(
            "In the middle of a class or exam they're only notifications "
            'otherwise.',
          ),
          value: viewModel.preferences.ringInClass,
          onChanged: viewModel.setRingInClass,
        ),
        if (viewModel.quietCount case final count when count > 0)
          ListTile(
            leading: const Icon(LucideIcons.bell),
            title: Text(
              count == 1
                  ? "1 of your reminders doesn't ring"
                  : "$count of your reminders don't ring",
            ),
            subtitle: Text(
              count == 1
                  ? "It's only a notification."
                  : "They're only notifications.",
            ),
            trailing: TextButton(
              onPressed: viewModel.ringAll,
              child: Text(count == 1 ? 'Make it ring' : 'Make them ring'),
            ),
          ),
        // Google's own phones let alarms be, until the user tells them not to.
        if (state.maker != 'google' || viewModel.silenced != null)
          Card(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 0),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    "If they don't ring with the app closed",
                    style: theme.textTheme.titleSmall,
                  ),
                  const SizedBox(height: 4),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(_whatHelps(state, device)),
                  ),
                  Align(
                    alignment: AlignmentDirectional.centerEnd,
                    child: TextButton(
                      onPressed: viewModel.openSettings,
                      child: const Text('Open settings'),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  static String _whatHelps(AlarmState state, String device) => state.isXiaomi
      ? 'Xiaomi, Redmi and POCO phones stop apps you close. In the settings '
            'of LockIn Z, turn on "Background autostart" and set "Battery '
            'saver" to "No restrictions". To see alarms on the locked '
            'screen, also allow "Show on Lock screen" under "Other '
            'permissions".'
      : 'Some phones and tablets stop apps you close. In the settings of '
            "LockIn Z, let it run in the background, and don't let your "
            '$device limit its battery use.';
}

/// What keeps alarms from ringing well, with a button to allow it.
class _Problem extends StatelessWidget {
  const _Problem({
    required this.icon,
    required this.title,
    required this.text,
    this.button = 'Allow',
    required this.onAllow,
  });

  final IconData icon;
  final String title;
  final String text;
  final String button;
  final VoidCallback onAllow;

  @override
  Widget build(BuildContext context) => ListTile(
    leading: Icon(icon, color: Theme.of(context).colorScheme.error),
    title: Text(title),
    subtitle: Text(text),
    trailing: TextButton(onPressed: onAllow, child: Text(button)),
  );
}

/// The day and time of an alarm at [at], such as "Mon, Jan 5, 6:30 AM".
String alarmTime(BuildContext context, DateTime at) {
  final localizations = MaterialLocalizations.of(context);
  final local = at.toLocal();
  return '${localizations.formatMediumDate(local)}, '
      '${localizations.formatTimeOfDay(TimeOfDay.fromDateTime(local))}';
}
