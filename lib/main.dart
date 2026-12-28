import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'config/dependencies.dart';
import 'data/database/app_database.dart';
import 'data/repositories/plans_preview.dart';
import 'data/repositories/problem_repository.dart';
import 'data/repositories/settings_repository.dart';
import 'domain/models/app_lock.dart';
import 'domain/models/app_look.dart';
import 'data/services/android_file_picker.dart';
import 'data/services/google_play.dart';
import 'data/services/home_screen_widget.dart';
import 'data/services/pretend_plans.dart';
import 'data/services/shop.dart';
import 'home_widget_button.dart';
import 'ui/notes_not_opened/widgets/notes_not_opened.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await _start();
}

/// Opens the notes and shows the app, or says that they can't be opened, and
/// never an app that looks as if they were gone.
Future<void> _start() async {
  final database = AppDatabase();
  try {
    await database.customSelect('SELECT 1').get();
  } catch (error, stack) {
    runApp(
      NotesNotOpened(
        error: error,
        stack: stack,
        problems: ProblemRepository(database),
        onRetry: () async {
          await database.close().catchError((Object _) {});
          await _start();
        },
      ),
    );
    return;
  }
  final problems = ProblemRepository(database)..noteAll();
  // Big files would close the app otherwise.
  AndroidFilePicker.use();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Noto Sans',
      'Abril Fatface',
      'Carrois Gothic SC',
      'Cutive Mono',
      'Dancing Script',
      'Montserrat',
      'Noto Serif Display',
      'Oswald',
      'Raleway',
      'Rubik',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
    yield LicenseEntryWithLineBreaks(const [
      'Coming Soon',
      'Homemade Apple',
      'Roboto Mono',
      'Roboto Slab',
    ], await rootBundle.loadString('assets/fonts/Apache-2.0.txt'));
  });
  // The timer widget's button works with the app closed.
  unawaited(
    const HomeScreenWidget()
        .onButton(homeWidgetButton)
        .catchError(
          (Object error, StackTrace stackTrace) => FlutterError.reportError(
            FlutterErrorDetails(
              exception: error,
              stack: stackTrace,
              library: 'home screen widgets',
            ),
          ),
        ),
  );
  final settings = SettingsRepository(database);
  // Before the first frame, so a dark look doesn't start light, and a locked
  // app shows nothing of what's in it.
  final (look, lock) = await (
    settings.appLook().catchError((Object _) => const AppLook()),
    settings.appLock().catchError((Object _) => const AppLock()),
  ).wait;
  final preview = isPlansPreview ? PlansPreview(settings) : null;
  await preview?.load();
  runApp(
    MultiProvider(
      providers: appProviders(
        database,
        problems: problems,
        shop: defaultTargetPlatform == TargetPlatform.android
            ? GooglePlay()
            : const NoShop(),
        plansPreview: preview,
      ),
      child: LockInZApp(look: look, lock: lock),
    ),
  );
}
