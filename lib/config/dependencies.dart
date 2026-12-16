import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../data/database/app_database.dart';
import '../data/repositories/notebook_repository.dart';
import '../data/repositories/page_repository.dart';
import '../data/repositories/settings_repository.dart';

/// App-wide objects. The app passes its database file; tests pass an
/// in-memory database.
List<SingleChildWidget> appProviders(AppDatabase database) => [
  Provider<NotebookRepository>(create: (_) => NotebookRepository(database)),
  Provider<PageRepository>(create: (_) => PageRepository(database)),
  Provider<SettingsRepository>(create: (_) => SettingsRepository(database)),
];
