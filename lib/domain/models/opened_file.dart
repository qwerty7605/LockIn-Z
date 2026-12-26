import 'outside_text.dart';

/// What a file is, going by what's in it. What another app says it is may be
/// wrong, or a lie.
enum FileKind {
  pdf,
  picture,

  /// A ZIP archive, as notebook files and backups are.
  notebook,

  /// From Word, PowerPoint or Excel, which the app can't open.
  office,
  unknown,
}

/// A file another app opened or shared with this one, copied into the app.
class OpenedFile {
  OpenedFile({required this.path, required String name, required this.kind})
    : name = _tidied(name);

  final String path;

  /// The file's name in the other app, such as `Biology.lockinz`, tidied to
  /// be shown: the other app picks it, so it may be anything.
  final String name;
  final FileKind kind;

  static String _tidied(String name) {
    final shown = firstPart(
      wellFormed(name).replaceAll(hiddenCharacters, ''),
      200,
    ).trim();
    return shown.isEmpty ? 'Shared file' : shown;
  }
}

/// What another app opened or shared with this one in one go.
class SentFiles {
  const SentFiles(
    this.files, {
    this.failed = 0,
    this.noRoom = false,
    this.leftOut = 0,
  });

  final List<OpenedFile> files;

  /// How many couldn't be copied, and whether that was for lack of room.
  final int failed;
  final bool noRoom;

  /// How many were left out, as there were too many at once.
  final int leftOut;

  List<OpenedFile> of(FileKind kind) => [
    for (final file in files)
      if (file.kind == kind) file,
  ];
}
