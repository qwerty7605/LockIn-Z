import '../../../data/repositories/drive_backup_repository.dart';
import '../../../domain/models/drive_backup.dart';
import '../../../domain/models/notebook_file.dart';
import '../../../domain/models/restored_backup.dart';
import 'restore_view_model.dart';

/// The restore screen for the backup in Google Drive.
class DriveRestoreViewModel extends RestoreViewModel<DriveBackupProblem> {
  DriveRestoreViewModel({
    required this._driveBackupRepository,
    required super.settingsRepository,
    required super.plannerRepository,
    required super.reminderRepository,
    super.coverRepository,
    super.schedulePhotoRepository,
    required super.pdfRepository,
    required super.recordingRepository,
    required super.imageRepository,
  });

  final DriveBackupRepository _driveBackupRepository;

  @override
  Future<NotebookFileSummary> readContents() =>
      _driveBackupRepository.contents();

  @override
  Future<RestoredBackup> bringBack(
    Set<String> ids, {
    required ExistingNotebooks existing,
    required bool withSettings,
    required void Function(int done) onProgress,
  }) => _driveBackupRepository.restore(
    ids,
    existing: existing,
    withSettings: withSettings,
    onProgress: onProgress,
  );

  @override
  DriveBackupProblem? problemOf(Object error) => switch (error) {
    DriveBackupException(:final problem) => problem,
    _ => null,
  };

  @override
  DriveBackupProblem get unknownProblem => DriveBackupProblem.failed;
}
