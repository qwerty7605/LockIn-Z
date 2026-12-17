import 'package:file_selector/file_selector.dart' show XTypeGroup;

/// The files file pickers offer when the user picks pictures.
const pictureFiles = XTypeGroup(
  label: 'Images',
  mimeTypes: ['image/*'],
  uniformTypeIdentifiers: ['public.image'],
);
