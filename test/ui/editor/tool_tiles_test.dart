import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/domain/models/tool_bar_preferences.dart';
import 'package:lockin_z/domain/models/tool_preferences.dart';
import 'package:lockin_z/ui/editor/widgets/tool_bar.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/database.dart';
import '../../helpers/editor.dart';
import '../../helpers/fonts.dart';

void main() {
  setUpAll(loadRealFonts);

  for (final (size, scale, across) in const [
    (Size(360, 780), 1.0, 4),
    (Size(412, 915), 1.0, 4),
    (Size(360, 780), 1.3, 3),
    (Size(360, 780), 2.0, 2),
    (Size(320, 640), 2.0, 1),
    (Size(800, 1280), 1.0, 8),
  ]) {
    testWidgetsWithDatabase('no word of a tool breaks in two: $across side by '
        'side at $size with words $scale times as big', (tester, db) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      tester.platformDispatcher.textScaleFactorTestValue = scale;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await pumpEditor(tester, db, notebook.id, size: size);
      await openToolBarSheet(tester);
      final sheet = find.byType(BottomSheet);
      Finder inSheet(String label) =>
          find.descendant(of: sheet, matching: find.text(label));

      for (final label in [
        for (final tool in EditorTool.values) tool.label,
        for (final shortcut in ToolBarShortcut.values)
          // There's no other notebook beside it here, and no voice.
          if (shortcut != ToolBarShortcut.openAnother &&
              shortcut != ToolBarShortcut.readAloud)
            shortcut.label,
      ]) {
        await showInToolBarSheet(tester, inSheet(label));
        final words = tester.renderObject<RenderParagraph>(
          find.descendant(of: inSheet(label), matching: find.byType(RichText)),
        );
        expect(
          words.getMinIntrinsicWidth(double.infinity),
          lessThanOrEqualTo(words.size.width),
          reason: label,
        );
      }

      final lasso = inSheet(EditorTool.lasso.label);
      await showInToolBarSheet(tester, lasso);
      final tile = tester.getSize(
        find.ancestor(of: lasso, matching: find.byType(InkWell)).first,
      );
      final list = tester.getSize(
        find.descendant(of: sheet, matching: find.byType(ListView)),
      );
      expect((list.width - 2 * 24 + 8) ~/ (tile.width + 8), across);
    });
  }
}
