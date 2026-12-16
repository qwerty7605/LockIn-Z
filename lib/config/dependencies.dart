import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../data/database/app_database.dart';
import '../data/repositories/notebook_repository.dart';
import '../data/repositories/page_repository.dart';
import '../data/repositories/pdf_repository.dart';
import '../data/repositories/recording_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/services/pdf_store.dart';
import '../data/services/recording_store.dart';

/// App-wide objects. The app passes its database file; tests pass an
/// in-memory database, and a [pdfStore] and [recordingStore] that keep no
/// files.
List<SingleChildWidget> appProviders(
  AppDatabase database, {
  PdfStore? pdfStore,
  RecordingStore? recordingStore,
}) => [
  Provider<NotebookRepository>(create: (_) => NotebookRepository(database)),
  Provider<PageRepository>(create: (_) => PageRepository(database)),
  Provider<SettingsRepository>(create: (_) => SettingsRepository(database)),
  Provider<PdfRepository>(
    create: (_) => PdfRepository(database, pdfStore ?? PdfStore()),
  ),
  Provider<RecordingRepository>(
    create: (_) =>
        RecordingRepository(database, recordingStore ?? RecordingStore()),
  ),
];
