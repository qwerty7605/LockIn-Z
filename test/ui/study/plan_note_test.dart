import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/plan_repository.dart';
import 'package:lockin_z/data/repositories/plans_preview.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/pretend_plans.dart';
import 'package:lockin_z/data/services/shop.dart';
import 'package:lockin_z/domain/models/study_plan.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/study/view_models/study_view_model.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/ai.dart';
import '../../helpers/app.dart';
import '../../helpers/database.dart';
import '../../helpers/plans.dart';
import '../../helpers/study.dart';

void main() {
  late TryPlans tryout;
  late PlanRepository plans;
  late FakeOpenAi openAi;

  /// A summary that costs as much as [pdfs].
  FakeOpenAi summaries(double pdfs) => FakeOpenAi(
    (_) => chatAnswer(
      {
        'sections': [
          {
            'heading': 'Energy',
            'points': ['Mitochondria make ATP.'],
          },
        ],
      },
      input: 0,
      output: (pdfs * 26000).round(),
    ),
  );

  /// The Study screen of a notebook with [notes], and [morePages] with theirs,
  /// for who has [plan], of which [used] are used, and a refill after that if
  /// [refill].
  void testNote(
    String description,
    Future<void> Function(WidgetTester tester) body, {
    String notes = 'Mitochondria make ATP.',
    List<String> morePages = const [],
    PaidPlan? plan,
    double used = 0,
    bool refill = false,
    int trialPdfs = 5,
  }) => testWidgetsWithDatabase(description, (tester, AppDatabase db) async {
    tryout = TryPlans(SettingsRepository(db), trialPdfs: trialPdfs);
    plans = tryout.open();
    if (plan != null) {
      await plans.refresh();
      await tryout.buy(plans, plan);
    } else if (used > 0) {
      await plans.getStarted();
    }
    tryout.server.use(used);
    if (refill) await tryout.buy(plans, null);
    openAi = summaries(1);
    final notebook = await notebookWithPages(db, [notes, ...morePages]);
    await pumpStudy(
      tester,
      db,
      notebook.id,
      openAi: PretendlyPaidAi(
        tryout.server,
        server: testServer,
        newClient: openAi.newClient,
      ),
      plans: plans,
    );
    await body(tester);
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 1));
    plans.dispose();
  });

  bool canTap(WidgetTester tester, String button) => tester
      .widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text(button),
          matching: find.bySubtype<ButtonStyleButton>(),
        ),
      )
      .enabled;

  Future<void> makeSummary(WidgetTester tester) async {
    await tester.tap(find.text('Make summary'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Make it'));
    await tester.pumpAndSettle();
  }

  testNote('without a plan nothing can be made, and it leads to the plans', (
    tester,
  ) async {
    for (final (tab, make) in [
      ('Summary', 'Make summary'),
      ('Flashcards', 'Make flashcards'),
      ('Quiz', 'Make quiz'),
    ]) {
      await tester.tap(find.widgetWithText(Tab, tab));
      await tester.pumpAndSettle();
      expect(canTap(tester, make), isFalse, reason: tab);
      expect(
        find.text('These are made by AI, which needs a plan.'),
        findsOneWidget,
      );
      expect(canTap(tester, 'See the plans'), isTrue);
    }
    expect(openAi.requests, isEmpty);
  }, trialPdfs: 0);

  testNote('the free try starts with the first thing made', (tester) async {
    expect(find.text('Free to try: up to 250 pages'), findsOneWidget);
    expect(plans.plans.yours, isNull);
    await makeSummary(tester);
    expect(find.text('Energy'), findsOneWidget);
    expect(find.text('20% of your free try used'), findsOneWidget);
    expect(find.text('20% of your free try used.'), findsOneWidget);
    expect(find.textContaining('tokens'), findsNothing);
  });

  group('about how much something will use is told before', () {
    /// As much as 50 pages of notes have.
    final long = 'word ' * 16800;

    /// What the open sheet says about that, as people see it.
    Finder says(String what) =>
        find.text('Making this uses $what.').hitTestable();

    testNote(
      'and goes with how many there will be',
      (tester) async {
        await tester.tap(find.widgetWithText(Tab, 'Quiz'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Make quiz'));
        await tester.pumpAndSettle();
        expect(says('about 1% of this month'), findsOneWidget);
        final button = tester.getRect(find.text('Make it'));
        await tester.tap(find.text('50'));
        await tester.pumpAndSettle();
        expect(says('about 2% of this month'), findsOneWidget);
        // And nothing moves.
        expect(tester.getRect(find.text('Make it')), button);
      },
      notes: long,
      plan: proMonthly,
    );

    testNote(
      'and only counts the pages asked for',
      (tester) async {
        await tester.tap(find.text('Make summary'));
        await tester.pumpAndSettle();
        expect(says('about 4% of this month'), findsOneWidget);
        final button = tester.getRect(find.text('Make it'));

        await tester.enterText(find.widgetWithText(TextField, 'To page'), '1');
        await tester.pumpAndSettle();
        expect(says('about 2% of this month'), findsOneWidget);
        expect(tester.getRect(find.text('Make it')), button);

        // Nothing is said of pages there aren't.
        await tester.enterText(find.widgetWithText(TextField, 'To page'), '');
        await tester.pumpAndSettle();
        expect(
          find.textContaining('Making this uses').hitTestable(),
          findsNothing,
        );
      },
      notes: long,
      morePages: [long, long],
      plan: proMonthly,
    );

    testNote('also when it is next to nothing', (tester) async {
      await tester.tap(find.text('Make summary'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(says('less than 1% of this month'), findsOneWidget);
    }, plan: maxMonthly);

    testNote(
      'of the refill, while there is one',
      (tester) async {
        await tester.tap(find.text('Make summary'));
        await tester.pumpAndSettle();
        expect(says('about 2% of your refill'), findsOneWidget);
      },
      notes: long,
      plan: proMonthly,
      used: 20,
      refill: true,
    );

    testNote('of the free try, before it starts', (tester) async {
      await tester.tap(find.text('Make summary'));
      await tester.pumpAndSettle();
      expect(says('about 7% of your free try'), findsOneWidget);
      expect(plans.plans.yours, isNull);
      expect(openAi.requests, isEmpty);
    }, notes: long);
  });

  testNote(
    'tells how much something just used',
    (tester) async {
      await makeSummary(tester);
      expect(find.text('That used 5%. 20% used this month.'), findsOneWidget);
      expect(find.text('20% used this month'), findsOneWidget);
    },
    plan: proMonthly,
    used: 3,
  );

  testNote(
    'says on every tab what is left',
    (tester) async {
      for (final tab in ['Summary', 'Flashcards', 'Quiz']) {
        await tester.tap(find.widgetWithText(Tab, tab));
        await tester.pumpAndSettle();
        expect(find.text('15% used this month'), findsOneWidget, reason: tab);
      }
    },
    plan: proMonthly,
    used: 3,
  );

  testNote(
    'nothing more can be made once it is used up',
    (tester) async {
      for (final (tab, make) in [
        ('Summary', 'Make summary'),
        ('Flashcards', 'Make flashcards'),
        ('Quiz', 'Make quiz'),
      ]) {
        await tester.tap(find.widgetWithText(Tab, tab));
        await tester.pumpAndSettle();
        expect(canTap(tester, make), isFalse, reason: tab);
        expect(
          find.text(
            "You've used 100% of this month's plan. It resets on Jan 27.",
          ),
          findsOneWidget,
        );
        expect(canTap(tester, 'Get more'), isTrue);
      }
      // What needs no AI is there as ever.
      await tester.tap(find.widgetWithText(Tab, 'Flashcards'));
      await tester.pumpAndSettle();
      expect(canTap(tester, 'Or write your own card'), isTrue);
    },
    plan: proMonthly,
    used: 20,
  );

  testNote(
    'says so under what was made before too',
    (tester) async {
      await makeSummary(tester);
      expect(find.text('Energy'), findsOneWidget);
      expect(canTap(tester, 'Make again'), isFalse);
      expect(find.text('Get more'), findsOneWidget);
      // And in the message about what was made.
      expect(
        find.textContaining("You've used 100% of this month's plan."),
        findsNWidgets(2),
      );
      expect(find.textContaining('99%'), findsNothing);

      await tester.tap(find.widgetWithText(Tab, 'Flashcards'));
      await tester.pumpAndSettle();
      await tester
          .element(find.byType(TabBarView))
          .read<StudyViewModel>()
          .addFlashcard(front: 'ATP', back: 'Energy');
      await tester.pumpAndSettle();
      expect(canTap(tester, 'Make with AI'), isFalse);
      expect(canTap(tester, 'Review'), isTrue);
      expect(find.text('Get more'), findsOneWidget);
    },
    plan: proMonthly,
    used: 19,
  );

  testNote('the free try leads to the plans once it is used up', (
    tester,
  ) async {
    expect(find.text("You've used 100% of your free try."), findsOneWidget);
    expect(find.text('Get more'), findsNothing);
    expect(canTap(tester, 'See the plans'), isTrue);
  }, used: 5);

  testNote(
    'tells when the server says there is nothing left after all',
    (tester) async {
      // Used up meanwhile, on another phone.
      tryout.server.use(17);
      expect(canTap(tester, 'Make summary'), isTrue);
      await makeSummary(tester);
      expect(openAi.requests, isEmpty);
      expect(
        find.text("You've used 100% of your plan for now."),
        findsOneWidget,
      );
      expect(canTap(tester, 'Make summary'), isFalse);
      expect(find.text('Get more'), findsOneWidget);
    },
    plan: proMonthly,
    used: 3,
  );

  testNote(
    'it starts again once the month is over',
    (tester) async {
      expect(canTap(tester, 'Make summary'), isFalse);
      tryout.now = DateTime.utc(2027, 1, 28);
      await plans.refresh();
      await tester.pumpAndSettle();
      expect(canTap(tester, 'Make summary'), isTrue);
      expect(find.text('0% used this month'), findsOneWidget);
    },
    plan: proMonthly,
    used: 20,
  );

  /// Opens Settings, scrolled to its last row, from the home screen.
  Future<void> openSettings(WidgetTester tester) async {
    await openPart(tester, 'Settings');
    await tester.scrollUntilVisible(find.text('Study tools'), 100);
    await tester.drag(find.byType(ListView).last, const Offset(0, -500));
    await tester.pumpAndSettle();
  }

  testWidgetsWithDatabase('the server is asked about plans only where the '
      'study tools are', (tester, db) async {
    final server = TroubledPlanServer(PretendPlanServer());
    final notebook = await notebookWith(db, 'Mitochondria make ATP.');
    await pumpApp(
      tester,
      db,
      planServer: server,
      openAi: summaries(1),
      showAiCosts: true,
    );
    await openSettings(tester);
    expect(find.text('Plans'), findsNothing);
    await tester.tap(find.text('AI usage'));
    await tester.pumpAndSettle();
    expect(server.asked, isEmpty);

    final router = GoRouter.of(tester.element(find.byType(Scaffold).first));
    router.go(Routes.studyPath(notebook.id));
    await tester.pumpAndSettle();
    expect(server.asked, ['overview']);

    // From then on the app knows of them.
    router.go(Routes.notebooks);
    await tester.pumpAndSettle();
    await openSettings(tester);
    expect(find.text('Plans'), findsOneWidget);
    expect(find.text('AI usage'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });

  testWidgetsWithDatabase('a preview has Plans in Settings at once', (
    tester,
    db,
  ) async {
    final preview = PlansPreview(SettingsRepository(db));
    await preview.load();
    await pumpApp(tester, db, plansPreview: preview, openAi: summaries(1));
    await openSettings(tester);
    expect(find.text('Plans'), findsOneWidget);
    expect(find.text('AI usage'), findsNothing);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    preview.dispose();
  });

  testWidgetsWithDatabase('from no plan to one, in the app', (
    tester,
    db,
  ) async {
    final preview = PlansPreview(SettingsRepository(db));
    await preview.load();
    final notebook = await notebookWith(db, 'Mitochondria make ATP.');
    tester.view
      ..physicalSize = const Size(412, 915)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await pumpApp(tester, db, plansPreview: preview, openAi: summaries(1));
    final context = tester.element(find.byType(Scaffold).first);
    final router = GoRouter.of(context);

    router.go(Routes.studyPath(notebook.id));
    await tester.pumpAndSettle();
    expect(canTap(tester, 'Make summary'), isFalse);
    await tester.tap(find.text('See the plans'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(find.text('Get Pro'), 100);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get Pro'));
    await tester.pumpAndSettle();
    preview.shop.answer(PurchaseState.paid);
    await tester.pumpAndSettle();
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('0% used this month'), findsOneWidget);
    expect(canTap(tester, 'Make summary'), isTrue);

    router.go(Routes.notebooks);
    await tester.pumpAndSettle();
    await openSettings(tester);
    expect(find.text('Plans'), findsOneWidget);
    expect(find.text('AI usage'), findsNothing);
    await tester.tap(find.text('Plans'));
    await tester.pumpAndSettle();
    expect(find.text('Your plan: Pro, monthly'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    preview.dispose();
  });
}
