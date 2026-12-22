import 'package:flutter/foundation.dart';

import 'data/database/app_database.dart';
import 'data/repositories/home_widget_repository.dart';
import 'data/repositories/planner_repository.dart';
import 'data/repositories/reminder_repository.dart';
import 'data/repositories/settings_repository.dart';
import 'data/services/home_screen_widget.dart';
import 'data/services/reminders.dart';

/// Runs when a button on one of the app's home screen widgets is tapped,
/// away from the app, which may be closed. [uri] says which button:
/// `lockinz://timer/toggle` starts the study timer, or pauses it.
@pragma('vm:entry-point')
Future<void> homeWidgetButton(Uri? uri) async {
  if (uri?.host != 'timer') return;
  final database = AppDatabase();
  try {
    await HomeWidgetRepository(
      PlannerRepository(database),
      SettingsRepository(database),
      const HomeScreenWidget(),
    ).toggleTimer(ReminderRepository(Reminders()));
  } on Object catch (error, stackTrace) {
    // Nothing shows it otherwise: the phone's log is the only place.
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stackTrace,
        library: 'home screen widgets',
      ),
    );
  } finally {
    await database.close();
  }
}
