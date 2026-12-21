import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'config/dependencies.dart';
import 'data/database/app_database.dart';
import 'data/services/android_file_picker.dart';

void main() {
  // Big files would close the app otherwise.
  AndroidFilePicker.use();
  LicenseRegistry.addLicense(() async* {
    yield LicenseEntryWithLineBreaks(const [
      'Noto Sans',
    ], await rootBundle.loadString('assets/fonts/OFL.txt'));
  });
  runApp(
    MultiProvider(
      providers: appProviders(AppDatabase()),
      child: const LockInZApp(),
    ),
  );
}
