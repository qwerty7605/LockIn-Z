import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/study_timer.dart';
import 'package:lockin_z/ui/timer/widgets/study_timer.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/database.dart';
import '../../helpers/reminders.dart';

void main() {
  testWidgetsWithDatabase(
    'counts down, says when focus is done, and remembers the lengths',
    (tester, db) async {
      final settings = SettingsRepository(db);
      final reminders = FakeReminders();
      await tester.pumpWidget(
        MultiProvider(
          providers: [
            Provider.value(value: settings),
            Provider(create: (_) => ReminderRepository(reminders)),
          ],
          child: MaterialApp(
            home: Scaffold(appBar: AppBar(actions: const [StudyTimerButton()])),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byTooltip('Study timer'));
      await tester.pumpAndSettle();
      expect(find.text('25:00'), findsOneWidget);
      await tester.tap(find.byTooltip('Less Focus'));
      await tester.pumpAndSettle();
      expect(find.text('20 min'), findsOneWidget);
      expect(find.text('20:00'), findsOneWidget);

      // Starting really waits; the database needs real time.
      await tester.tap(find.text('Start focus'));
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 50)),
      );
      await tester.pump();
      expect(find.text('Pause'), findsOneWidget);
      expect(reminders.scheduled.values.single.title, 'Focus done');
      // Closes the sheet; the top bar shows the time left.
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();
      expect(find.byType(ActionChip), findsOneWidget);

      // Moves the end into the past, as if 20 minutes went by.
      await tester.runAsync(
        () => settings.changeStudyTimer(
          (timer) => StudyTimer.fromJson({
            ...timer.toJson(),
            'endsAt': DateTime.now()
                .toUtc()
                .subtract(const Duration(seconds: 1))
                .toIso8601String(),
          }),
        ),
      );
      for (var i = 0; i < 20 && find.byType(SnackBar).evaluate().isEmpty; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 50)),
        );
        await tester.pump(const Duration(seconds: 1));
      }
      expect(
        find.text('Focus done. Time for a 5-minute break.'),
        findsOneWidget,
      );
      final saved = (await tester.runAsync(
        () => settings.changeStudyTimer((timer) => timer),
      ))!.after;
      expect(saved.phase, TimerPhase.shortBreak);
      expect(saved.focus, const Duration(minutes: 20));
      expect(saved.focusMinutesOn(DateTime.now()), 20);
    },
  );
}
