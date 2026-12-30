import 'tool_preferences.dart';

/// Where the editor's tool bar is: fixed along a side of the screen, or
/// floating over the pages. Stored by name, so values can be added but never
/// renamed.
enum ToolBarPlace { top, bottom, left, right, floating }

/// Things that can have a button on the tool bar, besides the tools: most
/// are in one of the notebook's menus too. Stored by name, so values can be
/// added but never renamed.
enum ToolBarShortcut {
  undo,
  redo,
  takePhoto,
  insertImage,

  /// Pastes whatever was copied last, not only images as at first.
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
  scanPages,
  zoomBox,

  /// Opens a second notebook on the same screen.
  openAnother,

  /// Lays the ruler on the pages, or puts it away.
  ruler,

  /// Reads the pages aloud.
  readAloud,

  /// Opens the calculator.
  calculator,

  /// Opens the study guide.
  study,

  /// These put something on the page.
  note,
  table,
  link,

  /// Opens the pages saved as designs.
  pageDesigns,

  /// Like the ruler, for angles and circles. Only one of them is out at a
  /// time.
  protractor,
  compass,
}

/// One of the tool bar's buttons: a tool, a shortcut, or a favorite pen.
class ToolBarButton {
  const ToolBarButton.tool(EditorTool this.tool)
    : shortcut = null,
      favorite = null;
  const ToolBarButton.shortcut(ToolBarShortcut this.shortcut)
    : tool = null,
      favorite = null;
  const ToolBarButton.favorite(String this.favorite)
    : tool = null,
      shortcut = null;

  final EditorTool? tool;
  final ToolBarShortcut? shortcut;

  /// The ID of a favorite pen.
  final String? favorite;

  /// How it's saved: a tool's name, a shortcut's after "shortcut.", or a
  /// favorite pen's ID after "favorite.".
  String get id =>
      tool?.name ??
      (shortcut == null
          ? '$_favorite$favorite'
          : '$_shortcut${shortcut!.name}');

  static const _shortcut = 'shortcut.';
  static const _favorite = 'favorite.';

  /// The button saved as [id]; null if there's no such button.
  static ToolBarButton? fromId(Object? id) {
    if (id is! String) return null;
    if (id.startsWith(_favorite)) {
      final favorite = id.substring(_favorite.length);
      return favorite.isEmpty ? null : ToolBarButton.favorite(favorite);
    }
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
      other.shortcut == shortcut &&
      other.favorite == favorite;

  @override
  int get hashCode => Object.hash(tool, shortcut, favorite);
}

/// Where the user wants a tool bar, and what's on it.
class ToolBarPreferences {
  const ToolBarPreferences({
    this.place,
    this.x = 1,
    this.y = 0.5,
    this.vertical = true,
    this.buttons = standardButtons,
    this.quickPicks,
  });

  /// Every tool that starts on the bar, in the usual order, and no shortcuts.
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
  factory ToolBarPreferences.fromJson(Object? json) =>
      json is Map<String, Object?>
      ? ToolBarPreferences._read(
          json,
          _withNewTools(_savedButtons(json['buttons']), json['hiddenTools']),
        )
      : const ToolBarPreferences();

  /// Reads the second tool bar, which has just the buttons saved, or none.
  factory ToolBarPreferences.secondFromJson(Map<String, Object?> json) =>
      ToolBarPreferences._read(
        json,
        _savedButtons(json['buttons']) ?? const [],
      );

  factory ToolBarPreferences._read(
    Map<String, Object?> json,
    List<ToolBarButton> buttons,
  ) {
    const defaults = ToolBarPreferences();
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
      buttons: buttons,
      quickPicks: switch (json['quickPicks']) {
        final bool on => on,
        _ => null,
      },
    );
  }

  /// The buttons saved, in their order; null if none ever were.
  static List<ToolBarButton>? _savedButtons(Object? saved) =>
      saved is List<Object?>
      ? [...saved.map(ToolBarButton.fromId).nonNulls.toSet()]
      : null;

  /// [saved] with the tools that are neither on the bar nor [hidden], such
  /// as ones new since, at the end. A bar without a tool gets the usual
  /// buttons.
  static List<ToolBarButton> _withNewTools(
    List<ToolBarButton>? saved,
    Object? hidden,
  ) {
    if (saved == null) return standardButtons;
    final buttons = [...saved];
    final hiddenTools = hidden is List<Object?>
        ? hidden.toSet()
        : const <Object?>{};
    for (final tool in EditorTool.values) {
      final button = ToolBarButton.tool(tool);
      if (tool.startsOnBar &&
          !buttons.contains(button) &&
          !hiddenTools.contains(tool.name)) {
        buttons.add(button);
      }
    }
    return buttons.any((button) => button.tool != null)
        ? buttons
        : standardButtons;
  }

  /// Null until the user picks one: phones then have it at the bottom,
  /// tablets at the top, and a second bar is across from the first.
  final ToolBarPlace? place;

  /// Where the bar floats: how far it is from the left and the top, as a
  /// part of the room it has to move, from 0 to 1. So it stays on screen
  /// whatever the screen's size.
  final double x;
  final double y;

  /// Whether the floating bar stands up rather than lying down.
  final bool vertical;

  /// The buttons, in their order: after the hand on the first bar, where at
  /// least one is a tool.
  final List<ToolBarButton> buttons;

  /// Whether the picked tool's quick colors and saved sizes are on the bar,
  /// after its buttons. Null until the user picks: then they are where
  /// there's room, along the top or bottom of a tablet.
  final bool? quickPicks;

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
    bool? quickPicks,
  }) => ToolBarPreferences(
    place: place ?? this.place,
    x: (x ?? this.x).clamp(0.0, 1.0),
    y: (y ?? this.y).clamp(0.0, 1.0),
    vertical: vertical ?? this.vertical,
    buttons: buttons ?? this.buttons,
    quickPicks: quickPicks ?? this.quickPicks,
  );

  /// This bar with [quickPicks] as given: null for as it is until the user
  /// picks.
  ToolBarPreferences withQuickPicks(bool? quickPicks) => ToolBarPreferences(
    place: place,
    x: x,
    y: y,
    vertical: vertical,
    buttons: buttons,
    quickPicks: quickPicks,
  );

  Map<String, Object?> toJson() => {
    'place': place?.name,
    'x': x,
    'y': y,
    'vertical': vertical,
    'buttons': [for (final button in buttons) button.id],
    'hiddenTools': [for (final tool in hiddenTools) tool.name],
    'quickPicks': ?quickPicks,
  };
}
