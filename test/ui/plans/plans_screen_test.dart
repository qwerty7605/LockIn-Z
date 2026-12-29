import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/plan_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/plan_server.dart';
import 'package:lockin_z/data/services/pretend_plans.dart';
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
    expect(find.text('Try it for free: up to 250 pages'), findsOneWidget);
    expect(find.textContaining('Such as 9 handouts of 20 '), findsOneWidget);
    expect(find.text('Up to 1,000 pages a month'), findsOneWidget);
    expect(find.textContaining('Such as 35 handouts of 20 '), findsOneWidget);
    expect(find.text('Up to 2,250 pages a month'), findsOneWidget);
    expect(find.textContaining('Such as 80 handouts of 20 '), findsOneWidget);
    expect(find.text('₱60.00 a month'), findsOneWidget);
    expect(find.text('₱99.00 a month'), findsOneWidget);
    expect(find.text('By the year, 5 months are free.'), findsOneWidget);

    await tester.tap(find.text('Yearly'));
    await tester.pumpAndSettle();
    expect(find.text('₱390.00 a year'), findsOneWidget);
    expect(find.text('₱690.00 a year'), findsOneWidget);
    // By the year too, there's as much in each month.
    expect(find.text('Up to 1,000 pages a month'), findsOneWidget);
  });

  testPlans('says what a plan does before what it costs', (tester) async {
    await open(tester);
    double top(Finder finder) => tester.getTopLeft(finder).dy;
    final price = top(find.text('₱60.00 a month'));
    for (final what in [
      'Summaries',
      'Flashcards, up to 50 at a time',
      'Quizzes, up to 50 questions at a time',
    ]) {
      expect(top(find.text(what)), lessThan(price), reason: what);
    }
    // Nobody can tell how much a PDF is.
    expect(find.textContaining(RegExp(r'\d+ PDFs?\b')), findsNothing);
  });

  testPlans('says how much of each plan some things use', (tester) async {
    await open(tester);
    final semantics = tester.ensureSemantics();
    for (final (what, pro, max) in [
      ('20-page handout', '3%', '1%'),
      ('50-page PDF', '5%', '2%'),
      ('100-page PDF', '8%', '3%'),
    ]) {
      final row = find.ancestor(
        of: find.text(what),
        matching: find.byType(Row),
      );
      expect(
        [
          for (final text in tester.widgetList<Text>(
            find.descendant(of: row.first, matching: find.byType(Text)),
          ))
            text.data,
        ],
        [what, pro, max],
      );
      expect(
        find.semantics.byLabel('$what: $pro of Pro, $max of Max'),
        findsOne,
      );
    }
    semantics.dispose();
  });

  testPlans('a long price goes under the name', (tester) async {
    await open(tester, size: const Size(360, 2400));
    final name = tester.getRect(find.text('Pro').first);
    final price = tester.getRect(
      find.text('IDR 1.250.000.000,00 a month').first,
    );
    expect(price.top, greaterThanOrEqualTo(name.bottom));
    expect(price.right, lessThanOrEqualTo(360 - 32));
  }, shop: _DearShop());

  testPlans('a plan is there once it is paid', (tester) async {
    await open(tester);
    await tester.tap(find.text('Get Pro'));
    await tester.pumpAndSettle();
    expect(tryout.shop.asks!.offer!.plan, proMonthly);
    expect(find.textContaining('Your plan:'), findsNothing);
    await pay(tester);
    expect(find.text("Thank you! It's all set up."), findsOneWidget);
    expect(find.text('Your plan: Pro, monthly'), findsOneWidget);
    expect(find.text('This month'), findsOneWidget);
    expect(find.text('0% used'), findsOneWidget);
    expect(find.text('Resets on Jan 27, when you pay again.'), findsOneWidget);
    expect(find.text('Your plan'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Your plan'), findsNothing);
    expect(find.text('Change to Max'), findsOneWidget);
    // Seen once, it's gone the next time.
    await open(tester);
    expect(find.textContaining('Thank you!'), findsNothing);
  });

  testPlans('nothing happens to who changes their mind', (tester) async {
    await open(tester);
    await tester.tap(find.text('Get Max'));
    await tester.pumpAndSettle();
    await pay(tester, PurchaseState.cancelled);
    expect(find.text('Get Max'), findsOneWidget);
    expect(isOn(tester, 'Get Max'), isTrue);
    expect(find.byType(BuyingCard), findsNothing);
  });

  testPlans("a payment that fails or isn't there yet is told", (tester) async {
    await open(tester);
    await tester.tap(find.text('Get Max'));
    await tester.pumpAndSettle();
    await pay(tester, PurchaseState.failed);
    expect(find.textContaining("couldn't take the payment"), findsOneWidget);
    await tester.tap(find.text('Get Max'));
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
    await tester.tap(find.text('Get Pro'));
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
    expect(find.text('Your plan: Pro, monthly'), findsOneWidget);
    expect(find.textContaining("don't have to pay again"), findsNothing);
  });

  group('a plan that is used up', () {
    testPlans("has no second refill before the first one's there", (
      tester,
    ) async {
      await has(proMonthly);
      tryout.server.use(20);
      await open(tester);
      server.problem = PlanProblem.offline;
      await tester.tap(find.text('Get more for ₱35.00'));
      await tester.pumpAndSettle();
      await pay(tester);
      expect(find.textContaining("don't have to pay again"), findsOneWidget);
      expect(isOn(tester, 'Get more for ₱35.00'), isFalse);
      expect(find.text('See the plans'), findsNothing);
      server.problem = null;
      await tester.tap(find.text('Try now'));
      await tester.pumpAndSettle();
      expect(find.text('Refill'), findsOneWidget);
    });

    testPlans('offers the refill, and nothing else', (tester) async {
      await has(proMonthly);
      tryout.server.use(20);
      await open(tester);
      expect(find.text('100% used'), findsOneWidget);
      expect(
        find.text('Resets on Jan 27, when you pay again.'),
        findsOneWidget,
      );
      expect(find.text('Everything you made with it stays.'), findsOneWidget);
      expect(find.byType(FilledButton), findsOneWidget);
      expect(find.text('Get more for ₱35.00'), findsOneWidget);
      expect(
        find.text(
          'Up to 750 more pages, to use by Jan 27. You pay for it once.',
        ),
        findsOneWidget,
      );
      expect(find.text('Change to Max'), findsNothing);

      await tester.tap(find.text('Get more for ₱35.00'));
      await tester.pumpAndSettle();
      await pay(tester);
      // The refill, and the month it's for.
      expect(find.text('Refill'), findsOneWidget);
      expect(find.text('0% used'), findsOneWidget);
      expect(find.text('Used first. It ends on Jan 27.'), findsOneWidget);
      expect(find.text('This month'), findsOneWidget);
      expect(find.text('100% used'), findsOneWidget);
      expect(find.textContaining('Get more'), findsNothing);
    });

    testPlans('has a bar that fills up as it is used', (tester) async {
      await has(proMonthly);
      double bar() => tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value!;
      await open(tester);
      expect(bar(), 0);
      tryout.server.use(6);
      await open(tester);
      expect(bar(), closeTo(0.3, 0.001));
      expect(find.text('30% used'), findsOneWidget);
      final semantics = tester.ensureSemantics();
      expect(
        find.semantics.byLabel(
          'This month\n30% used\nResets on Jan 27, when you pay again.',
        ),
        findsOne,
      );
      semantics.dispose();
      tryout.server.use(14);
      await open(tester);
      expect(bar(), 1);
    });

    testPlans('shows the plans to who asks for them', (tester) async {
      await has(proMonthly);
      tryout.server.use(20);
      await open(tester);
      await tester.tap(find.text('See the plans'));
      await tester.pumpAndSettle();
      expect(find.text('Change to Max'), findsOneWidget);
    });

    testPlans('of the year has a refill for a month', (tester) async {
      await has(proYearly);
      tryout.now = DateTime.utc(2027, 3, 10, 9);
      tryout.server.use(20);
      await open(tester);
      expect(find.text('Resets on Mar 27.'), findsOneWidget);
      expect(find.text('You pay again on Dec 27.'), findsOneWidget);
      expect(find.textContaining('to use by Apr 10.'), findsOneWidget);
    });

    testPlans('the free try shows the plans at once', (tester) async {
      await plans.getStarted();
      tryout.server.use(5);
      await open(tester);
      expect(find.text('100% used'), findsOneWidget);
      expect(find.text('Get Pro'), findsOneWidget);
      expect(find.textContaining('Get more'), findsNothing);
    });
  });

  group('changing a plan', () {
    testPlans('to more starts right away', (tester) async {
      await has(proMonthly);
      tryout.server.use(10);
      await open(tester);
      expect(find.textContaining('Starts right away.'), findsOneWidget);
      await tester.tap(find.text('Change to Max'));
      await tester.pumpAndSettle();
      await pay(tester);
      expect(find.text('Your plan: Max, monthly'), findsOneWidget);
      // What was used in this month still counts, now of a bigger plan.
      expect(find.text('22% used'), findsOneWidget);
    });

    testPlans('to less waits until what was paid for is over', (tester) async {
      await has(maxMonthly);
      await open(tester);
      expect(
        find.text('Starts on Jan 27, when what you paid for is over.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Change to Pro'));
      await tester.pumpAndSettle();
      await pay(tester);
      expect(find.text('Your plan: Max, monthly'), findsOneWidget);
      expect(
        find.text('On Jan 27 it changes to Pro, monthly.'),
        findsOneWidget,
      );
      expect(find.text('Starts on Jan 27'), findsOneWidget);
      expect(find.byType(FilledButton), findsNothing);

      tryout.now = DateTime.utc(2027, 1, 28);
      await open(tester);
      expect(find.text('Your plan: Pro, monthly'), findsOneWidget);
      expect(find.text('0% used'), findsOneWidget);
    });

    testPlans('to a year tells when it is paid again', (tester) async {
      await has(proMonthly);
      await open(tester);
      await tester.tap(find.text('Yearly'));
      await tester.pumpAndSettle();
      expect(find.text('Change to Pro'), findsNothing);
      await tester.tap(find.text('Change to yearly'));
      await tester.pumpAndSettle();
      await pay(tester);
      expect(find.text('Your plan: Pro, yearly'), findsOneWidget);
      expect(find.text('Resets on Jan 27.'), findsOneWidget);
      expect(find.text('You pay again on Dec 27, 2027.'), findsOneWidget);
    });
  });

  testPlans('a plan the user ended says until when it is theirs', (
    tester,
  ) async {
    await has(proMonthly);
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
    expect(find.text('Your last plan: Pro, monthly'), findsOneWidget);
    expect(find.text('Your Pro plan ended on Jan 27.'), findsOneWidget);
    expect(find.text('Everything you made with it stays.'), findsOneWidget);
    expect(find.text('Get Pro'), findsOneWidget);
    expect(find.textContaining('Manage in'), findsNothing);
  });

  testPlans('says so when the shop is away, and tries again', (tester) async {
    tryout.shop.isSilent = true;
    await open(tester);
    expect(find.textContaining("can't be reached"), findsOneWidget);
    expect(find.text('Get Pro'), findsNothing);
    tryout.shop.isSilent = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Get Pro'), findsOneWidget);
  });

  testPlans('says so when this app has no shop', (tester) async {
    await open(tester);
    expect(find.textContaining("can't be bought in this copy"), findsOneWidget);
    expect(find.text('Try it for free: up to 250 pages'), findsOneWidget);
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
    await other.shop.buy(await other.offer(maxYearly));
    other.shop.answer(PurchaseState.paid);
    tryout.shop.restore(other.shop.toJson());
    await tester.tap(find.text('Bring back my plan'));
    await tester.pumpAndSettle();
    expect(find.text('Your plan is back.'), findsOneWidget);
    expect(find.text('Your plan: Max, yearly'), findsOneWidget);
  });

  testPlans('has both plans beside each other where there is room', (
    tester,
  ) async {
    await open(tester, size: const Size(900, 1400));
    final pro = tester.getRect(find.text('Get Pro'));
    final max = tester.getRect(find.text('Get Max'));
    expect(pro.top, max.top);
    expect(max.left, greaterThan(pro.right));
  });
}

/// A shop in a country whose prices are long.
class _DearShop extends PretendShop {
  @override
  Future<List<ShopOffer>> offers() async => [
    for (final offer in await super.offers())
      ShopOffer(
        id: offer.id,
        plan: offer.plan,
        price: 'IDR 1.250.000.000,00',
        amount: offer.amount,
      ),
  ];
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
