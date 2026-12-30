import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/subject.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/repositories/study_sound_repository.dart';
import 'package:lockin_z/data/repositories/subject_repository.dart';
import 'package:lockin_z/domain/models/study_timer.dart';
import 'package:lockin_z/ui/stats/view_models/study_stats_view_model.dart';
import 'package:lockin_z/ui/stats/widgets/study_stats_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/database.dart';
import '../../helpers/reminders.dart';
import '../../helpers/study_sounds.dart';

void main() {
  testWidgetsWithDatabase('shows study time by week, month and year', (
    tester,
    db,
  ) async {
    final settings = SettingsRepository(db);
    await settings.changeStudyTimer(
      (_) => const StudyTimer(
        focusLog: {'2026-12-14': 1200, '2026-12-20': 5400, '2026-11-02': 600},
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider(
          create: (_) => StudyStatsViewModel(
            settingsRepository: settings,
            clock: () => DateTime(2026, 12, 20, 18),
          ),
          child: const StudyStatsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('1 h 30 min'), findsOneWidget); // Today
    expect(find.text('1 h 50 min'), findsNWidgets(2)); // This week and month
    expect(find.text('Dec 14 – 20, 2026'), findsOneWidget);
    expect(
      find.text('Total 1 h 50 min · 15 min a day on average'),
      findsOneWidget,
    );

    // A bar for each day, as wide as each other and as tall as their time.
    final bars = [
      for (final bar
          in find
              .descendant(
                of: find.byType(StudyBars),
                matching: find.byType(DecoratedBox),
              )
              .evaluate())
        bar.size!,
    ];
    expect(bars, hasLength(7));
    expect(bars.map((bar) => bar.width).toSet().single, greaterThan(40));
    expect(bars.last.height, greaterThan(100));
    expect(bars.first.height, moreOrLessEquals(bars.last.height * 1200 / 5400));
    expect(bars[1].height, lessThan(5));

    await tester.tap(find.text('Month'));
    await tester.pumpAndSettle();
    expect(find.text('December 2026'), findsOneWidget);
    await tester.tap(find.byTooltip('Before'));
    await tester.pumpAndSettle();
    expect(find.text('November 2026'), findsOneWidget);
    expect(find.textContaining('Total 10 min'), findsOneWidget);

    await tester.tap(find.text('Year'));
    await tester.pumpAndSettle();
    expect(find.text('2026'), findsOneWidget);
    expect(find.textContaining('Total 2 h'), findsOneWidget);
  });

  testWidgetsWithDatabase('says where the times come from while there are '
      'none', (tester, db) async {
    final settings = SettingsRepository(db);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider.value(value: settings),
          Provider(create: (_) => SubjectRepository(db)),
          Provider(create: (_) => ReminderRepository(FakeReminders())),
          Provider(create: (_) => StudySoundRepository(FakeStudySoundPlayer())),
          Provider(create: (_) => ownSounds(db)),
          ChangeNotifierProvider(
            create: (_) => StudyStatsViewModel(settingsRepository: settings),
          ),
        ],
        child: const MaterialApp(home: StudyStatsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('No time studied yet'), findsOneWidget);
    expect(find.byType(StudyBars), findsNothing);

    await tester.tap(find.widgetWithText(FilledButton, 'Study timer'));
    await tester.pumpAndSettle();
    expect(find.byType(BottomSheet), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    // The times take its place by themselves.
    await settings.changeStudyTimer(
      (_) => const StudyTimer(focusLog: {'2026-12-14': 60}),
    );
    await tester.pumpAndSettle();
    expect(find.text('No time studied yet'), findsNothing);
    expect(find.byType(StudyBars), findsOneWidget);
  });

  testWidgetsWithDatabase('shows the time studied on each subject', (
    tester,
    db,
  ) async {
    final settings = SettingsRepository(db);
    final subjects = SubjectRepository(db);
    final math = await subjects.save(
      const Subject(id: '', name: 'Math', color: 0xFF1E5BD8),
    );
    await settings.changeStudyTimer(
      (_) => StudyTimer(
        focusLog: const {'2026-12-14': 1200, '2026-12-20': 5400},
        subjectLog: {
          '2026-12-14': {math.id: 1200},
          '2026-12-20': {math.id: 1800, 'gone': 600},
        },
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider(
          create: (_) => StudyStatsViewModel(
            settingsRepository: settings,
            subjectRepository: subjects,
            clock: () => DateTime(2026, 12, 20, 18),
          ),
          child: const StudyStatsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('No subject'), 100);

    expect(find.text('By subject'), findsOneWidget);
    expect(find.text('Math'), findsOneWidget);
    // Math and no subject, 50 minutes each; 10 for the deleted one.
    expect(find.text('50 min'), findsNWidgets(2));
    expect(find.text('Deleted subjects'), findsOneWidget);
    expect(find.text('10 min'), findsOneWidget);
    expect(find.text('No subject'), findsOneWidget);
  });
}
