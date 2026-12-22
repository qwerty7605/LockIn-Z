import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/page_paper.dart';
import 'package:lockin_z/ui/notebooks/widgets/planner_setup.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('a new planner gets the day pages picked', (tester) async {
    PlannerSetup? setup;
    await tester.pumpWidget(
      MaterialApp(
        home: Builder(
          builder: (context) => TextButton(
            onPressed: () async =>
                setup = await showPlannerSetup(context, today: DateTime(2027)),
            child: const Text('New'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('New'));
    await tester.pumpAndSettle();
    expect(
      find.text('6 AM to 10 PM · Schedule, To-do list, Notes'),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('Day pages'));
    await tester.tap(find.text('Day pages'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilterChip, 'Water'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save'));
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(
      find.text('6 AM to 10 PM · Schedule, To-do list, Notes, Water'),
      findsOneWidget,
    );
    await tester.ensureVisible(find.textContaining('Create, '));
    await tester.tap(find.textContaining('Create, '));
    await tester.pumpAndSettle();
    expect(setup!.pages, isNotEmpty);
    for (final page in setup!.pages) {
      expect(page.day.has(DayPart.water), isTrue);
    }
  });
}
