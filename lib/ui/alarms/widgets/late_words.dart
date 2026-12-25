import 'package:material_ui/material_ui.dart';

import '../../core/layout/window_size.dart';

/// What to call it that the phone doesn't let the app set alarms, for one
/// that [rings] or a notification.
String lateTitle({required bool rings}) =>
    rings ? 'Let your alarms ring' : 'Reminders may come a few minutes late';

/// What that does, and what helps.
String lateText(BuildContext context, {required bool rings}) => rings
    ? 'Allow LockIn Z to set alarms. Until then they come late, and may stay '
          'silent when your ${deviceName(context)} is.'
    : 'Allow exact times so they come on the minute.';
