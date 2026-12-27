import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/plan_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/plan_server.dart';
import 'package:lockin_z/data/services/shop.dart';
import 'package:lockin_z/domain/models/study_plan.dart';
import 'package:lockin_z/ui/plans/view_models/plans_view_model.dart';
import 'package:lockin_z/ui/plans/widgets/plans_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/database.dart';
import '../../helpers/plans.dart';

void main() {
  late TryPlans tryout;
  late TroubledPlanServer server;
  late PlanRepository plans;

  void testPlans(
    String description,
    Future<void> Function(WidgetTester tester) body, {
    Shop? shop,
  }) => testWidgetsWithDatabase(description, (tester, AppDatabase db) async {
    tryout = TryPlans(SettingsRepository(db));
    server = TroubledPlanServer(tryout.server);
    plans = tryout.open(server: server, shop: shop);
    await body(tester);
    await tester.pumpWidget(const SizedBox());
    plans.dispose();
  });

  Future<void> open(WidgetTester tester, {Size size = const Size(412, 2000)}) {
    tester.view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    return tester
        .pumpWidget(
          MaterialApp(
            key: UniqueKey(),
            home: ChangeNotifierProvider(
              create: (_) => PlansViewModel(planRepository: plans),
              child: const PlansScreen(),
            ),
          ),
        )
        .then((_) => tester.pumpAndSettle());
  }

  /// Pays for what the shop asks for now, or answers it with [state].
  Future<void> pay(
    WidgetTester tester, [
    PurchaseState state = PurchaseState.paid,
  ]) async {
    expect(tryout.shop.asks, isNotNull);
    tryout.shop.answer(state);
    await tester.pumpAndSettle();
  }

  Future<void> has(PaidPlan plan) async {
    await plans.refresh();
    await tryout.buy(plans, plan);
  }

  bool isOn(WidgetTester tester, String button) => tester
      .widget<FilledButton>(
        find.ancestor(
          of: find.text(button),
          matching: find.bySubtype<FilledButton>(),
        ),
      )
      .enabled;

  testPlans('says that nobody needs a plan while there are none', (
    tester,
  ) async {
    plans.dispose();
    plans = tryout.open(server: _NoPlans());
    await open(tester);
    expect(find.textContaining('free for everyone now'), findsOneWidget);
    expect(find.textContaining('₱'), findsNothing);
    expect(find.text('Bring back my plan'), findsNothing);
  });

  testPlans('shows both plans, with what they cost and how often', (
    tester,
  ) async {
    await open(tester);
    expect(find.text('Try it for free: 5 PDFs'), findsOneWidget);
    expect(find.text('15 PDFs a month'), findsOneWidget);
    expect(find.text('50 PDFs a month'), findsOneWidget);
    expect(find.text('₱50.00 a month'), findsOneWidget);
    expect(find.text('₱99.00 a month'), findsOneWidget);
    expect(find.text('By the year, 2 months are free.'), findsOneWidget);

    await tester.tap(find.text('Yearly'));
    await tester.pumpAndSettle();
    expect(find.text('₱500.00 a year'), findsOneWidget);
    expect(find.text('₱990.00 a year'), findsOneWidget);
    expect(find.text('15 PDFs a month'), findsOneWidget);
  });

  testPlans('a plan is there once it is paid', (tester) async {
    await open(tester);
    await tester.tap(find.text('Get Basic'));
    await tester.pumpAndSettle();
    expect(tryout.shop.asks!.offer!.plan, basicMonthly);
    expect(find.textContaining('Your plan:'), findsNothing);
    await pay(tester);
    expect(find.text("Thank you! It's all set up."), findsOneWidget);
    expect(find.text('Your plan: Basic, monthly'), findsOneWidget);
    expect(find.text('All 15 PDFs left this month'), findsOneWidget);
    expect(
      find.text('15 PDFs again on Jan 27, when you pay again.'),
      findsOneWidget,
    );
    expect(find.text('Your plan'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Your plan'), findsNothing);
    expect(find.text('Change to Plus'), findsOneWidget);
    // Seen once, it's gone the next time.
    await open(tester);
    expect(find.textContaining('Thank you!'), findsNothing);
  });

  testPlans('nothing happens to who changes their mind', (tester) async {
    await open(tester);
    await tester.tap(find.text('Get Plus'));
    await tester.pumpAndSettle();
    await pay(tester, PurchaseState.cancelled);
    expect(find.text('Get Plus'), findsOneWidget);
    expect(isOn(tester, 'Get Plus'), isTrue);
    expect(find.byType(BuyingCard), findsNothing);
  });

  testPlans("a payment that fails or isn't there yet is told", (tester) async {
    await open(tester);
    await tester.tap(find.text('Get Plus'));
    await tester.pumpAndSettle();
    await pay(tester, PurchaseState.failed);
    expect(find.textContaining("couldn't take the payment"), findsOneWidget);
    await tester.tap(find.text('Get Plus'));
    await tester.pumpAndSettle();
    await pay(tester, PurchaseState.waiting);
    expect(find.textContaining('waits for your payment'), findsOneWidget);
    expect(find.textContaining('Your plan:'), findsNothing);
  });

  testPlans('who paid while the server was away is told not to pay again', (
    tester,
  ) async {
    await open(tester);
    server.problem = PlanProblem.offline;
    await tester.tap(find.text('Get Basic'));
    await tester.pumpAndSettle();
    await pay(tester);
    expect(find.textContaining("don't have to pay again"), findsOneWidget);
    // Nothing here offers to pay a second time.
    expect(find.byType(FilledButton), findsNothing);
    expect(find.textContaining('₱'), findsNothing);
    expect(find.textContaining('Try it for free'), findsNothing);
    server.problem = null;
    await tester.tap(find.text('Try now'));
    await tester.pumpAndSettle();
    expect(find.text('Your plan: Basic, monthly'), findsOneWidget);
    expect(find.textContaining("don't have to pay again"), findsNothing);
  });

  group('a plan that is used up', () {
    testPlans("has no second refill before the first one's there", (
      tester,
    ) async {
      await has(basicMonthly);
      tryout.server.use(15);
      await open(tester);
      server.problem = PlanProblem.offline;
      await tester.tap(find.text('Get 35 more for ₱49.00'));
      await tester.pumpAndSettle();
      await pay(tester);
      expect(find.textContaining("don't have to pay again"), findsOneWidget);
      expect(isOn(tester, 'Get 35 more for ₱49.00'), isFalse);
      expect(find.text('See the plans'), findsNothing);
      server.problem = null;
      await tester.tap(find.text('Try now'));
      await tester.pumpAndSettle();
      expect(find.text('About 35 PDFs left'), findsOneWidget);
    });

    testPlans('offers the refill, and nothing else', (tester) async {
      await has(basicMonthly);
      tryout.server.use(15);
      await open(tester);
      expect(
        find.text(
          "You've used this month's 15 PDFs. You get 15 new ones on Jan 27.",
        ),
        findsOneWidget,
      );
      expect(find.byType(FilledButton), findsOneWidget);
      expect(find.text('Get 35 more for ₱49.00'), findsOneWidget);
      expect(
        find.text('To use by Jan 27. You pay for it once.'),
        findsOneWidget,
      );
      expect(find.text('Change to Plus'), findsNothing);

      await tester.tap(find.text('Get 35 more for ₱49.00'));
      await tester.pumpAndSettle();
      await pay(tester);
      expect(find.text('About 35 PDFs left'), findsOneWidget);
      expect(
        find.text('Your refill is used first. Use it by Jan 27.'),
        findsOneWidget,
      );
      expect(find.textContaining('Get 35 more'), findsNothing);
    });

    testPlans('shows the plans to who asks for them', (tester) async {
      await has(basicMonthly);
      tryout.server.use(15);
      await open(tester);
      await tester.tap(find.text('See the plans'));
      await tester.pumpAndSettle();
      expect(find.text('Change to Plus'), findsOneWidget);
    });

    testPlans('of the year has a refill for a month', (tester) async {
      await has(basicYearly);
      tryout.now = DateTime.utc(2027, 3, 10, 9);
      tryout.server.use(15);
      await open(tester);
      expect(
        find.textContaining('You get 15 new ones on Mar 27.'),
        findsOneWidget,
      );
      expect(find.textContaining('To use by Apr 10.'), findsOneWidget);
    });

    testPlans('the free try shows the plans at once', (tester) async {
      await plans.getStarted();
      tryout.server.use(5);
      await open(tester);
      expect(find.text("You've used your 5 free PDFs."), findsOneWidget);
      expect(find.text('Get Basic'), findsOneWidget);
      expect(find.textContaining('Get 35 more'), findsNothing);
    });
  });

  group('changing a plan', () {
    testPlans('to more starts right away', (tester) async {
      await has(basicMonthly);
      tryout.server.use(10);
      await open(tester);
      expect(find.textContaining('Starts right away.'), findsOneWidget);
      await tester.tap(find.text('Change to Plus'));
      await tester.pumpAndSettle();
      await pay(tester);
      expect(find.text('Your plan: Plus, monthly'), findsOneWidget);
      // What was used in this month still counts.
      expect(find.text('About 40 of 50 PDFs left this month'), findsOneWidget);
    });

    testPlans('to less waits until what was paid for is over', (tester) async {
      await has(plusMonthly);
      await open(tester);
      expect(
        find.text('Starts on Jan 27, when what you paid for is over.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Change to Basic'));
      await tester.pumpAndSettle();
      await pay(tester);
      expect(find.text('Your plan: Plus, monthly'), findsOneWidget);
      expect(
        find.text('On Jan 27 it changes to Basic, monthly.'),
        findsOneWidget,
      );
      expect(find.text('Starts on Jan 27'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);

      tryout.now = DateTime.utc(2027, 1, 28);
      await open(tester);
      expect(find.text('Your plan: Basic, monthly'), findsOneWidget);
      expect(find.text('All 15 PDFs left this month'), findsOneWidget);
    });

    testPlans('to a year tells when it is paid again', (tester) async {
      await has(basicMonthly);
      await open(tester);
      await tester.tap(find.text('Yearly'));
      await tester.pumpAndSettle();
      expect(find.text('Change to Basic'), findsNothing);
      await tester.tap(find.text('Change to yearly'));
      await tester.pumpAndSettle();
      await pay(tester);
      expect(find.text('Your plan: Basic, yearly'), findsOneWidget);
      expect(find.text('15 PDFs again on Jan 27.'), findsOneWidget);
      expect(find.text('You pay again on Dec 27, 2027.'), findsOneWidget);
    });
  });

  testPlans('a plan the user ended says until when it is theirs', (
    tester,
  ) async {
    await has(basicMonthly);
    await open(tester);
    await tester.tap(find.text('Manage in Google Play'));
    await tester.pumpAndSettle();
    tryout.shop.setGoesOn(false);
    await tester.pumpAndSettle();
    expect(
      find.text("It ends on Jan 27. You don't pay again."),
      findsOneWidget,
    );

    tryout.now = DateTime.utc(2027, 2, 2);
    await open(tester);
    expect(find.text('Your last plan: Basic, monthly'), findsOneWidget);
    expect(find.text('Your Basic plan ended on Jan 27.'), findsOneWidget);
    expect(find.text('Get Basic'), findsOneWidget);
    expect(find.textContaining('Manage in'), findsNothing);
  });

  testPlans('says so when the shop is away, and tries again', (tester) async {
    tryout.shop.isSilent = true;
    await open(tester);
    expect(find.textContaining("can't be reached"), findsOneWidget);
    expect(find.text('Get Basic'), findsNothing);
    tryout.shop.isSilent = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Get Basic'), findsOneWidget);
  });

  testPlans('says so when this app has no shop', (tester) async {
    await open(tester);
    expect(find.textContaining("can't be bought in this copy"), findsOneWidget);
    expect(find.text('Try it for free: 5 PDFs'), findsOneWidget);
  }, shop: const NoShop());

  testPlans('brings back a plan from another phone', (tester) async {
    await open(tester);
    await tester.tap(find.text('Bring back my plan'));
    await tester.pumpAndSettle();
    expect(find.textContaining('No plan found.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();

    // Bought there meanwhile.
    final other = TryPlans(tryout.settings)..now = tryout.now;
    await other.shop.buy(await other.offer(plusYearly));
    other.shop.answer(PurchaseState.paid);
    tryout.shop.restore(other.shop.toJson());
    await tester.tap(find.text('Bring back my plan'));
    await tester.pumpAndSettle();
    expect(find.text('Your plan is back.'), findsOneWidget);
    expect(find.text('Your plan: Plus, yearly'), findsOneWidget);
  });

  testPlans('has both plans beside each other where there is room', (
    tester,
  ) async {
    await open(tester, size: const Size(900, 1400));
    final basic = tester.getRect(find.text('Get Basic'));
    final plus = tester.getRect(find.text('Get Plus'));
    expect(basic.top, plus.top);
    expect(plus.left, greaterThan(basic.right));
  });
}

/// A server from before there were plans.
class _NoPlans implements PlanServer {
  @override
  bool get isSetUp => true;

  @override
  Future<PlansOverview> overview({String? pass}) async => const PlansOverview();

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
