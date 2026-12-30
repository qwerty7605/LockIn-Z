import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// What the guide lights now; null while nothing is dark.
Rect? litByGuide(WidgetTester tester) {
  for (final paint in tester.widgetList<CustomPaint>(
    find.byType(CustomPaint),
  )) {
    final painter = paint.painter;
    if ('${painter.runtimeType}' != '_Dark') continue;
    // ignore: avoid_dynamic_calls
    return (painter! as dynamic).lit as Rect?;
  }
  return null;
}
