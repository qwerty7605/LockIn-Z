import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'config/dependencies.dart';
import 'data/database/app_database.dart';
import 'data/repositories/settings_repository.dart';
import 'domain/models/app_look.dart';
import 'data/services/android_file_picker.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  // Big files would close the app otherwise.
  AndroidFilePicker.use();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Noto Sans',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  final database = AppDatabase();
  // Before the first frame, so a dark look doesn't start light.
  final look = await SettingsRepository(database)
      .appLook()
      .catchError((Object _) => const AppLook());
  runApp(
    MultiProvider(
      providers: appProviders(database),
      child: LockInZApp(look: look),
    ),
  );
}
