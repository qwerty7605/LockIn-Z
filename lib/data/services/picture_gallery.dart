import 'dart:typed_data';

import 'package:gal/gal.dart';

import 'pretend_plans.dart';

/// Saves pictures to the phone's gallery, in a "LockIn Z" album.
class PictureGallery {
  const PictureGallery();

  static const album = isPlansPreview ? 'LockIn Z Preview' : 'LockIn Z';

  /// Saves the PNG [bytes] as [name]. Asks for permission if the phone
  /// needs it; throws [GalleryException] if it can't save.
  Future<void> savePng(Uint8List bytes, {required String name}) async {
    try {
      if (!await Gal.hasPermission(toAlbum: true) &&
          !await Gal.requestPermission(toAlbum: true)) {
        throw const GalleryException(GalleryProblem.notAllowed);
      }
      await Gal.putImageBytes(bytes, album: album, name: name);
    } on GalException catch (error) {
      throw GalleryException(switch (error.type) {
        GalExceptionType.permissionDenied => GalleryProblem.notAllowed,
        GalExceptionType.notEnoughSpace => GalleryProblem.full,
        _ => GalleryProblem.other,
      });
    }
  }
}

enum GalleryProblem { notAllowed, full, other }

class GalleryException implements Exception {
  const GalleryException(this.problem);

  final GalleryProblem problem;

  @override
  String toString() => 'GalleryException(${problem.name})';
}
