import 'small_picture_repository.dart';

export 'small_picture_repository.dart' show NotAPictureException;

/// Keeps the photos behind the pictures of class schedules.
class SchedulePhotoRepository extends SmallPictureRepository {
  SchedulePhotoRepository(super._store, {super.uuid})
    : super(maxSide: longestSide);

  /// Sharp enough behind a phone's wallpaper, and small enough for backups.
  static const longestSide = 2048;
}
