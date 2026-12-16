import 'dart:io';

/// Moves the file at [source] to [target], unless [target] is there
/// already: files kept by ID never change, so it's the same file. Renames
/// it if both are on the same disk, and copies it otherwise.
Future<void> moveFileIn(String source, String target) async {
  final file = File(source);
  if (await File(target).exists()) {
    await file.delete();
    return;
  }
  await File(target).parent.create(recursive: true);
  try {
    await file.rename(target);
  } on FileSystemException {
    await file.copy(target);
    await file.delete();
  }
}
