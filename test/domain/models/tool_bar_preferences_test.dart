import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/tool_bar_preferences.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';

void main() {
  const pen = ToolBarButton.tool(EditorTool.pen);
  const eraser = ToolBarButton.tool(EditorTool.eraser);
  const undo = ToolBarButton.shortcut(ToolBarShortcut.undo);
  const stickers = ToolBarButton.shortcut(ToolBarShortcut.stickers);

  test('the usual bar has every tool in order and no shortcuts', () {
    expect(const ToolBarPreferences().buttons, [
      for (final tool in EditorTool.values)
        if (tool != EditorTool.laser) ToolBarButton.tool(tool),
    ]);
    // It can be put there.
    expect(const ToolBarPreferences().hiddenTools, [EditorTool.laser]);
    expect(
      ToolBarPreferences.fromJson(const {'place': 'top'}).buttons,
      ToolBarPreferences.standardButtons,
    );
  });

  test('buttons are kept in their order, and taken-off tools stay off', () {
    const bar = ToolBarPreferences(buttons: [undo, eraser, pen, stickers]);
    final read = ToolBarPreferences.fromJson(bar.toJson());

    expect(read.buttons, [undo, eraser, pen, stickers]);
    expect(read.hiddenTools, [
      for (final tool in EditorTool.values)
        if (tool != EditorTool.pen && tool != EditorTool.eraser) tool,
    ]);
    expect(undo.id, 'shortcut.undo');
    expect(ToolBarButton.fromId('shortcut.undo'), undo);
    expect(ToolBarButton.fromId('pen'), pen);
  });

  test('tools new since the bar was saved are added at its end', () {
    final read = ToolBarPreferences.fromJson(const {
      'buttons': ['eraser', 'pen'],
      'hiddenTools': ['pencil', 'brush', 'highlighter', 'tape', 'shapes'],
    });

    expect(read.buttons, [
      eraser,
      pen,
      const ToolBarButton.tool(EditorTool.lasso),
      const ToolBarButton.tool(EditorTool.text),
    ]);
  });

  test("buttons that can't be read are left out, and a bar keeps a tool", () {
    final read = ToolBarPreferences.fromJson(const {
      'buttons': ['pen', 'pen', 'shortcut.teleport', 'crayon', 7],
      'hiddenTools': [
        'pencil',
        'brush',
        'highlighter',
        'eraser',
        'tape',
        'shapes',
        'lasso',
        'text',
      ],
    });
    expect(read.buttons, [pen]);

    final noTools = ToolBarPreferences.fromJson({
      'buttons': ['shortcut.undo'],
      'hiddenTools': [for (final tool in EditorTool.values) tool.name],
    });
    expect(noTools.buttons, ToolBarPreferences.standardButtons);
  });

  test('favorite pens and the colors and sizes on the bar are kept', () {
    const favorite = ToolBarButton.favorite('a1');
    const bar = ToolBarPreferences(buttons: [pen, favorite], quickPicks: false);
    final read = ToolBarPreferences.fromJson(bar.toJson());

    expect(read.buttons.take(2), [pen, favorite]);
    expect(favorite.id, 'favorite.a1');
    expect(read.quickPicks, isFalse);
    expect(const ToolBarPreferences().quickPicks, isNull);
    expect(ToolBarButton.fromId('favorite.'), isNull);
  });
}
