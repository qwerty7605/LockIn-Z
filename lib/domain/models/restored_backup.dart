import 'notebook.dart';

/// What restoring a backup brought back.
class RestoredBackup {
  const RestoredBackup({
    required this.notebooks,
    this.settings,
    this.stickers = 0,
    this.missing = 0,
  });

  final List<Notebook> notebooks;

  /// The settings to restore; null if they weren't asked for.
  final Map<String, Object?>? settings;

  /// How many stickers were added: those that weren't here.
  final int stickers;

  /// How many PDFs, images and recordings the backup should have had, but
  /// didn't.
  final int missing;
}
