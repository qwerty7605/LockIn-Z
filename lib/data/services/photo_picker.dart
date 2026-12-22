import 'package:image_picker/image_picker.dart';

/// Takes a photo with the camera, or picks one from the phone's pictures.
class PhotoPicker {
  PhotoPicker([ImagePicker? picker]) : _picker = picker ?? ImagePicker();

  final ImagePicker _picker;

  /// The path of a photo taken now, or null if the user didn't take one.
  Future<String?> takePhoto() async => (await _picker.pickImage(
    source: ImageSource.camera,
    maxWidth: _largest,
    maxHeight: _largest,
  ))?.path;

  /// The path of a picture the user picked, or null.
  Future<String?> choosePhoto() async => (await _picker.pickImage(
    source: ImageSource.gallery,
    maxWidth: _largest,
    maxHeight: _largest,
  ))?.path;

  /// Big enough for small print to read, small enough to read quickly.
  static const _largest = 3000.0;
}
