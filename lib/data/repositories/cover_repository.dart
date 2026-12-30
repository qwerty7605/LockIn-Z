import 'small_picture_repository.dart';

export 'small_picture_repository.dart' show NotAPictureException;

/// Keeps the pictures on notebooks' covers.
class CoverRepository extends SmallPictureRepository {
  CoverRepository(super._store, {super.picker, super.decoder, super.uuid})
    : super(maxSide: longestSide);

  /// Sharp on a tablet's notebook card, also when the photo is brought
  /// closer.
  static const longestSide = 1080;
}
