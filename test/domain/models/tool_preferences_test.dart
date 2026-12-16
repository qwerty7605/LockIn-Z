import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';

void main() {
  test('starts with the pen and each tool’s defaults', () {
    const preferences = ToolPreferences();

    expect(preferences.tool, EditorTool.pen);
    expect(preferences.sizeOf(EditorTool.highlighter), 14);
    expect(preferences.eraseWholeStrokes, isFalse);
    expect(preferences.colorOf(EditorTool.pen), EditorTool.pen.defaultColor);
  });

  test('survives a round trip through JSON', () {
    final preferences = const ToolPreferences()
        .withTool(EditorTool.brush)
        .withSize(EditorTool.brush, 8)
        .withColor(EditorTool.pen, 0xFF0000FF)
        .withEraseWholeStrokes(true)
        .withShape(ShapeKind.arrow);

    final restored = ToolPreferences.fromJson(
      jsonDecode(jsonEncode(preferences.toJson())),
    );

    expect(restored.tool, EditorTool.brush);
    expect(restored.sizeOf(EditorTool.brush), 8);
    expect(restored.colorOf(EditorTool.pen), 0xFF0000FF);
    expect(restored.eraseWholeStrokes, isTrue);
    expect(restored.shape, ShapeKind.arrow);
    expect(restored.sizeOf(EditorTool.pen), EditorTool.pen.defaultSize);
  });

  test('ignores unknown tools and bad values', () {
    final preferences = ToolPreferences.fromJson({
      'tool': 'laser',
      'sizes': {'pen': 'big', 'laser': 3, 'brush': 6},
      'colors': {'pen': 1.5},
    });

    expect(preferences.tool, EditorTool.pen);
    expect(preferences.sizeOf(EditorTool.pen), EditorTool.pen.defaultSize);
    expect(preferences.sizeOf(EditorTool.brush), 6);
    expect(preferences.colorOf(EditorTool.pen), EditorTool.pen.defaultColor);
    expect(ToolPreferences.fromJson('junk').tool, EditorTool.pen);
  });

  test('keeps sizes within each tool’s range', () {
    final preferences = const ToolPreferences()
        .withSize(EditorTool.pen, 100)
        .withSize(EditorTool.highlighter, 0);

    expect(preferences.sizeOf(EditorTool.pen), EditorTool.pen.maxSize);
    expect(
      preferences.sizeOf(EditorTool.highlighter),
      EditorTool.highlighter.minSize,
    );
  });

  test('only tools that draw or erase have a size', () {
    expect(EditorTool.values.where((tool) => !tool.hasSize), [
      EditorTool.lasso,
    ]);
  });
}
