import 'package:provider/provider.dart';
import 'package:provider/single_child_widget.dart';

import '../data/database/app_database.dart';
import '../data/repositories/drive_backup_repository.dart';
import '../data/repositories/notebook_file_repository.dart';
import '../data/repositories/notebook_repository.dart';
import '../data/repositories/page_repository.dart';
import '../data/repositories/pdf_repository.dart';
import '../data/repositories/recording_repository.dart';
import '../data/repositories/settings_repository.dart';
import '../data/services/google_account.dart';
import '../data/services/notebook_archive.dart';
import '../data/services/pdf_store.dart';
import '../data/services/recording_store.dart';

/// App-wide objects. The app passes its database file; tests pass an
/// in-memory database, a [pdfStore], [recordingStore] and
/// [notebookArchive] that keep no files, and a [googleAccount] that signs
/// in to no one.
List<SingleChildWidget> appProviders(
  AppDatabase database, {
  PdfStore? pdfStore,
  RecordingStore? recordingStore,
  NotebookArchive? notebookArchive,
  GoogleAccount? googleAccount,
}) {
  final pdfs = pdfStore ?? PdfStore();
  final recordings = recordingStore ?? RecordingStore();
  return [
    Provider<NotebookRepository>(create: (_) => NotebookRepository(database)),
    Provider<PageRepository>(create: (_) => PageRepository(database)),
    Provider<SettingsRepository>(create: (_) => SettingsRepository(database)),
    Provider<PdfRepository>(create: (_) => PdfRepository(database, pdfs)),
    Provider<RecordingRepository>(
      create: (_) => RecordingRepository(database, recordings),
    ),
    Provider<NotebookFileRepository>(
      create: (_) => NotebookFileRepository(
        database,
        pdfs,
        recordings,
        archive: notebookArchive,
      ),
    ),
    Provider<DriveBackupRepository>(
      create: (_) => DriveBackupRepository(
        database,
        pdfs,
        recordings,
        account: googleAccount ?? GoogleAccount(),
      ),
    ),
  ];
}
