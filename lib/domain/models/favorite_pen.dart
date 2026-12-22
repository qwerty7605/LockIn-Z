import 'stroke.dart';
import 'tool_preferences.dart';

/// A writing tool saved just as the user likes it, to switch to in one tap,
/// as from a pencil case: which tool, its kind of ink, color, size and how
/// much it steadies lines.
class FavoritePen {
  const FavoritePen({
    required this.id,
    required this.tool,
    required this.color,
    required this.size,
    this.kind,
    this.steadiness = 0,
  });

  /// The most a user keeps.
  static const most = 12;

  final String id;

  /// One of [canBeFavorite]'s tools.
  final EditorTool tool;

  /// The kind of ink, for tools with a choice of them.
  final StrokeTool? kind;

  /// 32-bit ARGB.
  final int color;
  final double size;

  /// From 0, not at all, to 1.
  final double steadiness;

  /// Whether [tool] can be saved as a favorite: the tools that write.
  static bool canBeFavorite(EditorTool tool) => tool.canSteady;

  Map<String, Object> toJson() => {
    'id': id,
    'tool': tool.name,
    'kind': ?kind?.name,
    'color': color,
    'size': size,
    if (steadiness > 0) 'steadiness': steadiness,
  };

  /// Reads a saved favorite; null if it can't be read.
  static FavoritePen? fromJson(Object? json) {
    if (json is! Map<String, Object?>) return null;
    final tool = EditorTool.values.asNameMap()[json['tool']];
    final kind = StrokeTool.values.asNameMap()[json['kind']];
    final (id, color, size) = (json['id'], json['color'], json['size']);
    if (tool == null ||
        !canBeFavorite(tool) ||
        id is! String ||
        id.isEmpty ||
        color is! int ||
        size is! num) {
      return null;
    }
    return FavoritePen(
      id: id,
      tool: tool,
      kind: tool.kinds.contains(kind) ? kind : null,
      color: color,
      size: size.toDouble().clamp(tool.minSize, tool.maxSize),
      steadiness: switch (json['steadiness']) {
        final num amount => amount.toDouble().clamp(0, 1),
        _ => 0,
      },
    );
  }

  /// Whether it's the same pen as [other], whatever their IDs.
  bool sameAs(FavoritePen other) =>
      other.tool == tool &&
      other.kind == kind &&
      other.color == color &&
      other.size == size &&
      other.steadiness == steadiness;

  @override
  bool operator ==(Object other) =>
      other is FavoritePen && other.id == id && sameAs(other);

  @override
  int get hashCode => Object.hash(id, tool, kind, color, size, steadiness);
}
