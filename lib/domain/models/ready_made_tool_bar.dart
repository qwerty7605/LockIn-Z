import 'tool_bar_preferences.dart';
import 'tool_preferences.dart';

/// What a tool bar can be filled with at once, for what people are about to
/// do. They can change it after that like any other.
enum ReadyMadeToolBar {
  /// What everyone starts with.
  standard(ToolBarPreferences.standardButtons),
  math([
    ToolBarButton.tool(EditorTool.pen),
    ToolBarButton.tool(EditorTool.highlighter),
    ToolBarButton.tool(EditorTool.eraser),
    ToolBarButton.tool(EditorTool.shapes),
    ToolBarButton.shortcut(ToolBarShortcut.ruler),
    ToolBarButton.shortcut(ToolBarShortcut.protractor),
    ToolBarButton.shortcut(ToolBarShortcut.compass),
    ToolBarButton.tool(EditorTool.lasso),
    ToolBarButton.shortcut(ToolBarShortcut.calculator),
  ]),
  reading([
    ToolBarButton.tool(EditorTool.highlighter),
    ToolBarButton.tool(EditorTool.pen),
    ToolBarButton.tool(EditorTool.eraser),
    ToolBarButton.tool(EditorTool.text),
    ToolBarButton.shortcut(ToolBarShortcut.note),
    ToolBarButton.shortcut(ToolBarShortcut.readAloud),
    ToolBarButton.shortcut(ToolBarShortcut.study),
    ToolBarButton.shortcut(ToolBarShortcut.find),
  ]),
  drawing([
    ToolBarButton.tool(EditorTool.pencil),
    ToolBarButton.tool(EditorTool.brush),
    ToolBarButton.tool(EditorTool.pen),
    ToolBarButton.tool(EditorTool.eraser),
    ToolBarButton.tool(EditorTool.shapes),
    ToolBarButton.tool(EditorTool.lasso),
    ToolBarButton.shortcut(ToolBarShortcut.ruler),
    ToolBarButton.shortcut(ToolBarShortcut.zoomBox),
  ], hasColors: true);

  const ReadyMadeToolBar(this.buttons, {this.hasColors = false});

  final List<ToolBarButton> buttons;

  /// Whether the picked tool's colors and sizes are on it too, also where
  /// they usually aren't for lack of room.
  final bool hasColors;
}
