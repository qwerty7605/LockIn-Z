import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/repositories/study_sound_repository.dart';
import 'package:lockin_z/domain/models/study_timer.dart';
import 'package:lockin_z/ui/timer/view_models/study_sounds_view_model.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/database.dart';
import '../../helpers/study_sounds.dart';

void main() {
  testWidgetsWithDatabase('plays the calm sound while focus runs and the app '
      'is open', (tester, db) async {
    final settings = SettingsRepository(db);
    final player = FakeStudySoundPlayer();
    final start = DateTime.now().toUtc();
    var now = start;
    final viewModel = StudySoundsViewModel(
      settingsRepository: settings,
      soundRepository: StudySoundRepository(player),
      clock: () => now,
    );
    // The database needs real time.
    Future<void> save(StudyTimer Function(StudyTimer) change) async {
      await tester.runAsync(() async {
        await settings.changeStudyTimer(change);
        await Future<void>.delayed(const Duration(milliseconds: 50));
      });
      await tester.pump();
    }

    await save((timer) => timer.withChoices(calm: CalmSound.waves));
    expect(player.events, isEmpty);

    await save((timer) => timer.started(start));
    expect(player.events, ['play waves 0.5']);
    expect(viewModel.playing, CalmSound.waves);

    // The notification shade pulled down leaves it playing.
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    expect(player.events, hasLength(1));
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    expect(player.events.last, 'stop');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(player.events.last, 'play waves 0.5');

    // Headphones come off. Coming back to the app mustn't have everyone
    // around hear it after all.
    player.headphones.add(null);
    expect(player.events.last, 'stop at once');
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.hidden);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    expect(player.events.last, 'stop at once');
    await save((timer) => timer.paused(now));
    await save((timer) => timer.started(now));
    expect(player.events.last, 'play waves 0.5');

    // Focus ends, with no screen there to move the timer on.
    now = start.add(StudyTimer.defaultFocus);
    await tester.pump(StudyTimer.defaultFocus);
    expect(player.events.last, 'stop');
    expect(viewModel.playing, CalmSound.none);

    viewModel.dispose();
    // Drift waits a moment after its stream closes, before the database
    // can close.
    await tester.pump(const Duration(seconds: 1));
  });
}
