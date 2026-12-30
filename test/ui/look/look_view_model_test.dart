import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/start_screen.dart';
import 'package:lockin_z/domain/models/app_look.dart';
import 'package:lockin_z/ui/look/view_models/look_view_model.dart';

/// Keeps what the phone was told instead of telling it.
class _FakeStartScreen implements StartScreen {
  final told = <DarkLook>[];

  @override
  Future<void> setDark(DarkLook dark) async => told.add(dark);
}

void main() {
  late AppDatabase db;
  late SettingsRepository settings;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    settings = SettingsRepository(db);
  });

  tearDown(() => db.close());

  test('changes the look at once, and keeps it', () async {
    final viewModel = LookViewModel(settingsRepository: settings);
    addTearDown(viewModel.dispose);
    var told = 0;
    viewModel.addListener(() => told++);

    final saved = viewModel.setColor(0xFF0E8577);
    expect(viewModel.look.color, 0xFF0E8577);
    expect(told, 1);
    await saved;
    await viewModel.setDark(DarkLook.always);
    await viewModel.setWordSize(0.85);

    expect(
      await settings.appLook(),
      const AppLook(color: 0xFF0E8577, dark: DarkLook.always, wordSize: 0.85),
    );
    await pumpEventQueue();
    expect(told, 3);
  });

  test('has the phone start the app dark or light too', () async {
    final startScreen = _FakeStartScreen();
    final viewModel = LookViewModel(
      settingsRepository: settings,
      startScreen: startScreen,
    );
    addTearDown(viewModel.dispose);
    // When it opens too: the phone may not know yet.
    expect(startScreen.told, [DarkLook.never]);

    await viewModel.setDark(DarkLook.always);
    expect(startScreen.told.last, DarkLook.always);

    // Also when a backup brings another look.
    await settings.restoreUserSettings({
      'app_look': const AppLook(dark: DarkLook.withPhone).toJson(),
    });
    await pumpEventQueue();
    expect(startScreen.told.last, DarkLook.withPhone);
  });

  test('follows a look restored from a backup', () async {
    final viewModel = LookViewModel(
      settingsRepository: settings,
      look: const AppLook(dark: DarkLook.always),
    );
    addTearDown(viewModel.dispose);

    await settings.restoreUserSettings({
      'app_look': const AppLook(wordSize: 1.15).toJson(),
    });
    await pumpEventQueue();

    expect(viewModel.look, const AppLook(wordSize: 1.15));
  });
}
