import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import 'app.dart';
import 'config/dependencies.dart';
import 'data/database/app_database.dart';

void main() {
  runApp(
    MultiProvider(
      providers: appProviders(AppDatabase()),
      child: const LockInZApp(),
    ),
  );
}
