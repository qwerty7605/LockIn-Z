import 'tool_preferences.dart';

/// Where the editor's tool bar is: fixed along a side of the screen, or
/// floating over the pages. Stored by name, so values can be added but never
/// renamed.
enum ToolBarPlace { top, bottom, left, right, floating }

/// Things that can have a button on the tool bar, besides the tools: most
/// are in the ⋮ menu. Stored by name, so values can be added but never
/// renamed.
enum ToolBarShortcut {
  undo,
  redo,
  insertImage,
  pasteImage,
  stickers,
  addPage,
  pages,
  paper,
  find,
  recordings,
  studyTimer,
  exportPdf,
  sharePage,
}

/// One of the tool bar's buttons: a tool, or a shortcut.
class ToolBarButton {
  const ToolBarButton.tool(EditorTool this.tool) : shortcut = null;
  const ToolBarButton.shortcut(ToolBarShortcut this.shortcut) : tool = null;

  final EditorTool? tool;
  final ToolBarShortcut? shortcut;

  /// How it's saved: a tool's name, or a shortcut's after "shortcut.".
  String get id => tool?.name ?? '$_shortcut${shortcut!.name}';

  static const _shortcut = 'shortcut.';

  /// The button saved as [id]; null if there's no such button.
  static ToolBarButton? fromId(Object? id) {
    if (id is! String) return null;
    if (id.startsWith(_shortcut)) {
      final shortcut = ToolBarShortcut.values
          .asNameMap()[id.substring(_shortcut.length)];
      return shortcut == null ? null : ToolBarButton.shortcut(shortcut);
    }
    final tool = EditorTool.values.asNameMap()[id];
    return tool == null ? null : ToolBarButton.tool(tool);
  }

  @override
  bool operator ==(Object other) =>
      other is ToolBarButton &&
      other.tool == tool &&
      other.shortcut == shortcut;

  @override
  int get hashCode => Object.hash(tool, shortcut);
}

/// Where the user wants the tool bar, remembered on this device.
class ToolBarPreferences {
  const ToolBarPreferences({
    this.place,
    this.x = 1,
    this.y = 0.5,
    this.vertical = true,
    this.buttons = standardButtons,
  });

  /// Every tool, in the usual order, and no shortcuts.
  static const standardButtons = [
    ToolBarButton.tool(EditorTool.pen),
    ToolBarButton.tool(EditorTool.pencil),
    ToolBarButton.tool(EditorTool.brush),
    ToolBarButton.tool(EditorTool.highlighter),
    ToolBarButton.tool(EditorTool.eraser),
    ToolBarButton.tool(EditorTool.tape),
    ToolBarButton.tool(EditorTool.shapes),
    ToolBarButton.tool(EditorTool.lasso),
    ToolBarButton.tool(EditorTool.text),
  ];

  /// Reads saved preferences. Anything missing or unknown falls back to the
  /// default.
  factory ToolBarPreferences.fromJson(Object? json) {
    const defaults = ToolBarPreferences();
    if (json is! Map<String, Object?>) return defaults;
    double fraction(Object? value, double fallback) =>
        value is num ? value.toDouble().clamp(0.0, 1.0) : fallback;
    return ToolBarPreferences(
      place: ToolBarPlace.values.asNameMap()[json['place']],
      x: fraction(json['x'], defaults.x),
      y: fraction(json['y'], defaults.y),
      vertical: switch (json['vertical']) {
        final bool vertical => vertical,
        _ => defaults.vertical,
      },
      buttons: _buttonsFrom(json['buttons'], json['hiddenTools']),
    );
  }

  /// The buttons saved, in their order. Tools that are neither on the bar
  /// nor hidden, such as ones new since, are added at the end; a bar
  /// without a tool gets the usual buttons.
  static List<ToolBarButton> _buttonsFrom(Object? saved, Object? hidden) {
    if (saved is! List<Object?>) return standardButtons;
    final buttons = <ToolBarButton>[];
    for (final id in saved) {
      final button = ToolBarButton.fromId(id);
      if (button != null && !buttons.contains(button)) buttons.add(button);
    }
    final hiddenTools = hidden is List<Object?>
        ? hidden.toSet()
        : const <Object?>{};
    for (final tool in EditorTool.values) {
      final button = ToolBarButton.tool(tool);
      if (!buttons.contains(button) && !hiddenTools.contains(tool.name)) {
        buttons.add(button);
      }
    }
    return buttons.any((button) => button.tool != null)
        ? buttons
        : standardButtons;
  }

  /// Null until the user picks one: phones then have it at the bottom,
  /// tablets at the top.
  final ToolBarPlace? place;

  /// Where the bar floats: how far it is from the left and the top, as a
  /// part of the room it has to move, from 0 to 1. So it stays on screen
  /// whatever the screen's size.
  final double x;
  final double y;

  /// Whether the floating bar stands up rather than lying down.
  final bool vertical;

  /// The buttons after the hand, in their order. At least one is a tool.
  final List<ToolBarButton> buttons;

  /// The tools taken off the bar.
  List<EditorTool> get hiddenTools => [
    for (final tool in EditorTool.values)
      if (!buttons.contains(ToolBarButton.tool(tool))) tool,
  ];

  ToolBarPreferences copyWith({
    ToolBarPlace? place,
    double? x,
    double? y,
    bool? vertical,
    List<ToolBarButton>? buttons,
  }) => ToolBarPreferences(
    place: place ?? this.place,
    x: (x ?? this.x).clamp(0.0, 1.0),
    y: (y ?? this.y).clamp(0.0, 1.0),
    vertical: vertical ?? this.vertical,
    buttons: buttons ?? this.buttons,
  );

  Map<String, Object?> toJson() => {
    'place': place?.name,
    'x': x,
    'y': y,
    'vertical': vertical,
    'buttons': [for (final button in buttons) button.id],
    'hiddenTools': [for (final tool in hiddenTools) tool.name],
  };
}
