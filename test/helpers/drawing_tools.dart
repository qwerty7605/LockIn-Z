import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/domain/models/notebook_page.dart';
import 'package:lockin_z/domain/models/stroke.dart';
import 'package:lockin_z/ui/editor/ink/guide.dart';
import 'package:lockin_z/ui/editor/view_models/drawing_tool_view_model.dart';
import 'package:lockin_z/ui/editor/view_models/editor_view_model.dart';
import 'package:lockin_z/ui/editor/widgets/drawing_tool_parts.dart';
import 'package:lockin_z/ui/editor/widgets/drawn_along_label.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

EditorViewModel editorOf(WidgetTester tester) =>
    tester.element(find.byType(PageCanvas).first).read<EditorViewModel>();

/// What's drawn on the only page of the notebook with [notebookId].
Future<List<Stroke>> strokesOf(AppDatabase db, String notebookId) async {
  final page = (await PageRepository(db).getPages(notebookId)).single;
  return PageRepository(db).getStrokes(page.id);
}

/// Goes through all [places] on the screen.
Future<void> drawThrough(
  WidgetTester tester,
  List<Offset> places, {
  PointerDeviceKind kind = PointerDeviceKind.stylus,
}) async {
  final pointer = await tester.startGesture(places.first, kind: kind);
  for (final place in places.skip(1)) {
    await pointer.moveTo(place);
  }
  await pointer.up();
  await tester.pump();
}

/// What's told while something is drawn along a tool; null when nothing is.
String? drawnAlongWords(WidgetTester tester) => tester
    .widgetList<Text>(
      find.descendant(
        of: find.byType(DrawnAlongLabel),
        matching: find.byType(Text),
      ),
    )
    .firstOrNull
    ?.data;

final _tool = find.byWidgetPredicate(
  (widget) => widget is DrawingToolOverPages,
);

/// The tool that's out over the pages.
T toolOut<T extends DrawingToolViewModel>(WidgetTester tester) =>
    tester.widget<DrawingToolOverPages>(_tool).tool as T;

/// The view of the pages, on the screen.
Rect viewOfTool(WidgetTester tester) => tester.getRect(_tool);

/// The middle of the tool that's out, on the screen.
Offset middleOfTool(WidgetTester tester) =>
    tester.getTopLeft(_tool) + toolOut(tester).centerIn(tester.getSize(_tool));

/// Where the tool that's out lies on the only page.
ToolOnPage toolOnPage(WidgetTester tester) => toolOut(tester).on(
  tester.getRect(find.byType(PageCanvas)).shift(-tester.getTopLeft(_tool)),
  NotebookPage.a4Width,
);

/// The size of a page point on the screen.
double pointOnScreen(WidgetTester tester) =>
    tester.getSize(find.byType(PageCanvas).first).width / NotebookPage.a4Width;
