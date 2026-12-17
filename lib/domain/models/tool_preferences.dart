import 'shape_kind.dart';
import 'stroke.dart';

export 'shape_kind.dart';

/// The tools the user picks from in the editor. Sizes are in page points.
/// Stored by name, so values can be added but never renamed.
enum EditorTool {
  pen(
    StrokeTool.pen,
    defaultSize: 2,
    minSize: 0.5,
    maxSize: 10,
    defaultColor: 0xFF1B1B1F,
  ),
  pencil(
    StrokeTool.pencil,
    defaultSize: 1.5,
    minSize: 0.5,
    maxSize: 8,
    defaultColor: 0xFF4A4A4F,
  ),
  brush(
    StrokeTool.brush,
    defaultSize: 5,
    minSize: 1,
    maxSize: 24,
    defaultColor: 0xFF1B1B1F,
  ),
  highlighter(
    StrokeTool.highlighter,
    defaultSize: 14,
    minSize: 4,
    maxSize: 32,
    defaultColor: 0xFFFFE135,
  ),

  /// Its size is the diameter it erases.
  eraser(null, defaultSize: 16, minSize: 4, maxSize: 64),

  /// Covers things on the page, to show them again with a tap.
  tape(
    StrokeTool.tape,
    defaultSize: 24,
    minSize: 8,
    maxSize: 64,
    defaultColor: 0xFFFFCC80,
  ),

  /// Draws the picked [ShapeKind] with even lines.
  shapes(
    StrokeTool.line,
    defaultSize: 2,
    minSize: 0.5,
    maxSize: 10,
    defaultColor: 0xFF1B1B1F,
  ),

  /// Selects ink to move, resize, recolor or delete.
  lasso(null),

  /// Puts typed text where the page is tapped. Its size is the letters'.
  text(
    null,
    defaultSize: 16,
    minSize: 6,
    maxSize: 72,
    defaultColor: 0xFF1B1B1F,
  );

  const EditorTool(
    this.strokeTool, {
    this.defaultSize = 0,
    this.minSize = 0,
    this.maxSize = 0,
    this.defaultColor,
  });

  /// The kind of stroke the tool draws, or null if it doesn't draw.
  final StrokeTool? strokeTool;
  final double defaultSize;
  final double minSize;
  final double maxSize;

  /// 32-bit ARGB, or null if the tool has no color.
  final int? defaultColor;

  /// Whether the tool has a size to pick.
  bool get hasSize => maxSize > 0;

  /// Whether it draws freely, so it can be set to draw only straight lines.
  bool get drawsFreely => strokeTool != null && this != shapes;
}

/// The picked tool and each tool's size and color, remembered between
/// sessions. Only what the user changed is stored; the rest are defaults.
class ToolPreferences {
  const ToolPreferences({
    this.tool = EditorTool.pen,
    this.sizes = const {},
    this.colors = const {},
    this.eraseWholeStrokes = false,
    this.shape = ShapeKind.line,
    this.straight = defaultStraight,
    this.holdForShapes = true,
    this.holdTime = defaultHoldTime,
  });

  /// Tape goes on in straight strips, as it does in real life.
  static const defaultStraight = {EditorTool.tape};
  static const defaultHoldTime = Duration(milliseconds: 600);
  static const minHoldTime = Duration(milliseconds: 200);
  static const maxHoldTime = Duration(milliseconds: 2000);

  /// Reads saved preferences. Anything missing or unknown, such as a tool
  /// from a newer version of the app, falls back to the default.
  factory ToolPreferences.fromJson(Object? json) {
    if (json is! Map<String, Object?>) return const ToolPreferences();
    final tools = EditorTool.values.asNameMap();
    return ToolPreferences(
      tool: tools[json['tool']] ?? EditorTool.pen,
      sizes: {
        if (json['sizes'] case final Map<String, Object?> sizes)
          for (final MapEntry(:key, :value) in sizes.entries)
            if ((tools[key], value) case (
              final EditorTool tool,
              final num size,
            ))
              tool: size.toDouble(),
      },
      colors: {
        if (json['colors'] case final Map<String, Object?> colors)
          for (final MapEntry(:key, :value) in colors.entries)
            if ((tools[key], value) case (
              final EditorTool tool,
              final int color,
            ))
              tool: color,
      },
      eraseWholeStrokes: json['eraseWholeStrokes'] == true,
      shape: ShapeKind.values.asNameMap()[json['shape']] ?? ShapeKind.line,
      straight: switch (json['straight']) {
        final List<Object?> names => {
          for (final name in names)
            if (tools[name] case final tool? when tool.drawsFreely) tool,
        },
        _ => defaultStraight,
      },
      holdForShapes: json['holdForShapes'] != false,
      holdTime: switch (json['holdTime']) {
        final int ms => _clampHold(Duration(milliseconds: ms)),
        _ => defaultHoldTime,
      },
    );
  }

  final EditorTool tool;
  final Map<EditorTool, double> sizes;
  final Map<EditorTool, int> colors;

  /// Whether the eraser removes every stroke it touches, rather than only
  /// the parts it passes over.
  final bool eraseWholeStrokes;

  /// The shape the shapes tool draws.
  final ShapeKind shape;

  /// The tools that draw only straight lines.
  final Set<EditorTool> straight;

  /// Whether holding still at the end of a stroke turns it into the line,
  /// circle or other shape it looks like, and for how long to hold.
  final bool holdForShapes;
  final Duration holdTime;

  static Duration _clampHold(Duration time) => time < minHoldTime
      ? minHoldTime
      : time > maxHoldTime
      ? maxHoldTime
      : time;

  double sizeOf(EditorTool tool) =>
      (sizes[tool] ?? tool.defaultSize).clamp(tool.minSize, tool.maxSize);

  /// 32-bit ARGB, or null if the tool has no color.
  int? colorOf(EditorTool tool) => colors[tool] ?? tool.defaultColor;

  ToolPreferences withTool(EditorTool tool) => _copy(tool: tool);

  ToolPreferences withSize(EditorTool tool, double size) =>
      _copy(sizes: {...sizes, tool: size.clamp(tool.minSize, tool.maxSize)});

  ToolPreferences withColor(EditorTool tool, int color) =>
      _copy(colors: {...colors, tool: color});

  ToolPreferences withEraseWholeStrokes(bool value) =>
      _copy(eraseWholeStrokes: value);

  ToolPreferences withShape(ShapeKind shape) => _copy(shape: shape);

  ToolPreferences withStraight(EditorTool tool, bool value) => _copy(
    straight: value
        ? {...straight, tool}
        : {
            for (final other in straight)
              if (other != tool) other,
          },
  );

  ToolPreferences withHoldForShapes(bool value) => _copy(holdForShapes: value);

  ToolPreferences withHoldTime(Duration time) =>
      _copy(holdTime: _clampHold(time));

  ToolPreferences _copy({
    EditorTool? tool,
    Map<EditorTool, double>? sizes,
    Map<EditorTool, int>? colors,
    bool? eraseWholeStrokes,
    ShapeKind? shape,
    Set<EditorTool>? straight,
    bool? holdForShapes,
    Duration? holdTime,
  }) => ToolPreferences(
    tool: tool ?? this.tool,
    sizes: sizes ?? this.sizes,
    colors: colors ?? this.colors,
    eraseWholeStrokes: eraseWholeStrokes ?? this.eraseWholeStrokes,
    shape: shape ?? this.shape,
    straight: straight ?? this.straight,
    holdForShapes: holdForShapes ?? this.holdForShapes,
    holdTime: holdTime ?? this.holdTime,
  );

  Map<String, Object> toJson() => {
    'tool': tool.name,
    'sizes': {
      for (final MapEntry(:key, :value) in sizes.entries) key.name: value,
    },
    'colors': {
      for (final MapEntry(:key, :value) in colors.entries) key.name: value,
    },
    'eraseWholeStrokes': eraseWholeStrokes,
    'shape': shape.name,
    'straight': [for (final tool in straight) tool.name],
    'holdForShapes': holdForShapes,
    'holdTime': holdTime.inMilliseconds,
  };
}
