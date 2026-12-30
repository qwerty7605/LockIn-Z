import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/home_widget_repository.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/home_screen_widget.dart';
import 'package:lockin_z/ui/home_widgets/widgets/home_widgets_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/home_screen_widget.dart';

void main() {
  Future<void> open(WidgetTester tester, FakeHomeScreenWidget widget) async {
    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    await tester.pumpWidget(
      Provider(
        create: (_) => HomeWidgetRepository(
          PlannerRepository(db),
          SettingsRepository(db),
          widget,
        ),
        child: MaterialApp(
          home: Builder(
            builder: (context) => TextButton(
              onPressed: () => showHomeWidgetsSheet(context),
              child: const Text('Open'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
  }

  testWidgets('adds each widget to the home screen', (tester) async {
    final widget = FakeHomeScreenWidget();
    await open(tester, widget);
    expect(find.text('Study timer'), findsOneWidget);
    expect(find.text('Exam countdown'), findsOneWidget);
    expect(find.text('Add'), findsNWidgets(3));

    await tester.tap(find.text('Add').at(1));
    await tester.pump();
    expect(widget.added, [HomeScreenWidgetKind.timer]);
  });

  testWidgets("says how, when the home screen can't add them", (tester) async {
    await open(tester, FakeHomeScreenWidget(addable: false));
    expect(find.text('Add'), findsNothing);
    expect(find.textContaining('touch and hold'), findsOneWidget);
  });
}
