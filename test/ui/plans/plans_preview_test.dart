import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/plan_repository.dart';
import 'package:lockin_z/data/repositories/plans_preview.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/study_plan.dart';
import 'package:lockin_z/ui/plans/view_models/plans_view_model.dart';
import 'package:lockin_z/ui/plans/widgets/plans_preview.dart';
import 'package:lockin_z/ui/plans/widgets/plans_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/database.dart';
import '../../helpers/plans.dart';

void main() {
  late PlansPreview preview;
  late PlanRepository plans;

  void testPreview(
    String description,
    Future<void> Function(WidgetTester tester) body,
  ) => testWidgetsWithDatabase(description, (tester, AppDatabase db) async {
    final settings = SettingsRepository(db);
    preview = PlansPreview(settings);
    await preview.load();
    plans = PlanRepository(
      settings,
      server: preview.server,
      shop: preview.shop,
      device: FakeFreeTryDevice(),
      clock: preview.now,
    );
    await plans.refresh();
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: preview),
          ChangeNotifierProvider.value(value: plans),
        ],
        child: MaterialApp(
          home: ChangeNotifierProvider(
            create: (_) => PlansViewModel(planRepository: plans),
            child: const PlansScreen(isPreview: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await body(tester);
    await tester.pumpWidget(const SizedBox());
    plans.dispose();
    preview.dispose();
  });

  Future<void> tap(WidgetTester tester, String text) async {
    await tester.tap(find.text(text));
    await tester.pumpAndSettle();
  }

  Future<void> buy(WidgetTester tester, PaidPlan? plan) async {
    final offers = await plans.offers();
    await plans.buy(offers.singleWhere((offer) => offer.plan == plan));
    await tester.pumpAndSettle();
  }

  testPreview('says what each page of the shop is for', (tester) async {
    expect(find.textContaining('nothing is paid'), findsOneWidget);
    await buy(tester, basicMonthly);
    expect(find.text("Here is Google Play's own page later"), findsOneWidget);
    expect(find.text('Basic, monthly, for ₱50.00 a month'), findsOneWidget);
    await tap(tester, 'Close');
    expect(plans.plans.yours, isNull);

    await buy(tester, basicMonthly);
    await tap(tester, 'Pay');
    expect(plans.plans.yours!.paid, basicMonthly);

    await buy(tester, null);
    expect(find.text('More PDFs, for ₱49.00 once'), findsOneWidget);
    await tap(tester, 'Pay');
    expect(plans.plans.yours!.refillLeft, 35);

    await plans.manage();
    await tester.pumpAndSettle();
    await tap(tester, 'End my plan');
    expect(plans.plans.yours!.renews, isFalse);
    await plans.manage();
    await tester.pumpAndSettle();
    await tap(tester, 'Keep my plan');
    expect(plans.plans.yours!.renews, isTrue);
  });

  testPreview('they open from the end of the screen too', (tester) async {
    await tester.scrollUntilVisible(find.text('Bring back my plan'), 200);
    await tester.pumpAndSettle();
    expect(find.byType(PlansPreviewCard), findsNothing);
    await tap(tester, 'Get Plus');
    await tap(tester, "The payment doesn't go through");
    // What became of it is at the top.
    expect(
      find.textContaining("couldn't take the payment").hitTestable(),
      findsOneWidget,
    );

    await tester.scrollUntilVisible(find.text('Bring back my plan'), 200);
    await tester.pumpAndSettle();
    await tap(tester, 'Get Plus');
    await tap(tester, 'Pay');
    expect(plans.plans.yours!.paid, plusMonthly);
    expect(
      find.text("Thank you! It's all set up.").hitTestable(),
      findsOneWidget,
    );
  });

  testPreview('a payment can fail, or come later', (tester) async {
    await buy(tester, plusMonthly);
    await tap(tester, "The payment doesn't go through");
    expect(plans.buying, Buying.failed);
    await buy(tester, plusMonthly);
    await tap(tester, 'Pay later, in a store');
    expect(plans.buying, Buying.waiting);
    expect(plans.plans.yours, isNull);
  });

  testPreview('its buttons show what comes later', (tester) async {
    await buy(tester, basicMonthly);
    await tap(tester, 'Pay');
    await tap(tester, 'Use 5 PDFs');
    expect(plans.plans.yours!.left, 10);

    final today = tester.widget<Text>(find.textContaining('nothing is paid'));
    await tap(tester, 'Skip a month');
    expect(plans.plans.yours!.left, 15);
    expect(
      tester.widget<Text>(find.textContaining('nothing is paid')).data,
      isNot(today.data),
    );
    await tap(tester, 'Start over');
    expect(plans.plans.yours, isNull);
    expect(
      tester.widget<Text>(find.textContaining('nothing is paid')).data,
      today.data,
    );
  });
}
