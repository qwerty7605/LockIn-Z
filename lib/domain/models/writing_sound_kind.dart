import 'stroke.dart';

/// The recordings of something that writes on paper, or rubs it. Where they
/// come from is in `docs/DECISIONS.md`. Stored by name, so values can be
/// added but never renamed.
enum WritingSoundKind {
  ballpoint('ballpoint', 'Ballpoint'),
  fineliner('fineliner', 'Fineliner'),
  fountainPen('fountain_pen', 'Fountain pen'),
  quill('quill', 'Quill'),
  pencil('pencil', 'Pencil'),
  softPencil('soft_pencil', 'Soft pencil'),
  crayon('crayon', 'Crayon'),
  charcoal('charcoal', 'Charcoal'),
  chalk('chalk', 'Chalk'),
  brush('brush', 'Brush'),
  marker('marker', 'Marker'),
  highlighter('highlighter', 'Highlighter'),
  eraser('eraser', 'Eraser');

  const WritingSoundKind(this._file, this.label);

  final String _file;

  /// What the user calls it.
  final String label;

  /// Where its recording is in the app.
  String get asset => 'assets/writing_sounds/$_file.mp3';
}

/// What makes a sound on the page: every kind of ink that writes, and the
/// eraser. Stored by name, so values can be added but never renamed.
enum SoundingTool {
  ballpoint(StrokeTool.pen, WritingSoundKind.ballpoint),
  fineliner(StrokeTool.fineliner, WritingSoundKind.fineliner),
  fountainPen(StrokeTool.fountain, WritingSoundKind.fountainPen),
  calligraphy(StrokeTool.calligraphy, WritingSoundKind.quill),
  pencil(StrokeTool.pencil, WritingSoundKind.pencil),
  brush(StrokeTool.brush, WritingSoundKind.brush),
  marker(StrokeTool.marker, WritingSoundKind.marker),
  highlighter(StrokeTool.highlighter, WritingSoundKind.highlighter),
  eraser(null, WritingSoundKind.eraser);

  const SoundingTool(this._ink, this.ownSound);

  final StrokeTool? _ink;

  /// The sound it makes until the user picks another.
  final WritingSoundKind ownSound;

  /// What the user calls it.
  String get label => _ink?.label ?? 'Eraser';

  /// What makes the sound of [ink], or null for ink that isn't written, such
  /// as tape and shapes.
  static SoundingTool? of(StrokeTool? ink) {
    if (ink == null) return null;
    for (final tool in values) {
      if (tool._ink == ink) return tool;
    }
    return null;
  }
}
