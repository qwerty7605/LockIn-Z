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
import 'package:lucide_icons_flutter/lucide_icons.dart';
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

  /// The Study screen of a notebook, for who has [plan], of which [used] are
  /// used.
  void testNote(
    String description,
    Future<void> Function(WidgetTester tester) body, {
    PaidPlan? plan,
    double used = 0,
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
    openAi = summaries(1);
    final notebook = await notebookWith(db, 'Mitochondria make ATP.');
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
    expect(find.text('Free to try: 5 PDFs'), findsOneWidget);
    expect(plans.plans.yours, isNull);
    await makeSummary(tester);
    expect(find.text('Energy'), findsOneWidget);
    expect(find.text('About 4 of 5 free PDFs left'), findsOneWidget);
    expect(find.text('About 4 of 5 free PDFs left.'), findsOneWidget);
    expect(find.textContaining('tokens'), findsNothing);
  });

  testNote(
    'says on every tab what is left',
    (tester) async {
      for (final tab in ['Summary', 'Flashcards', 'Quiz']) {
        await tester.tap(find.widgetWithText(Tab, tab));
        await tester.pumpAndSettle();
        expect(
          find.text('About 12 of 15 PDFs left this month'),
          findsOneWidget,
          reason: tab,
        );
      }
    },
    plan: basicMonthly,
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
            "You've used this month's 15 PDFs. You get 15 new ones on Jan 27.",
          ),
          findsOneWidget,
        );
        expect(canTap(tester, 'Get 35 more'), isTrue);
      }
      // What needs no AI is there as ever.
      await tester.tap(find.widgetWithText(Tab, 'Flashcards'));
      await tester.pumpAndSettle();
      expect(canTap(tester, 'Or write your own card'), isTrue);
    },
    plan: basicMonthly,
    used: 15,
  );

  testNote(
    'says so under what was made before too',
    (tester) async {
      await makeSummary(tester);
      expect(find.text('Energy'), findsOneWidget);
      expect(canTap(tester, 'Make again'), isFalse);
      expect(find.text('Get 35 more'), findsOneWidget);
      // And in the message about what was made.
      expect(
        find.textContaining("You've used this month's 15 PDFs."),
        findsNWidgets(2),
      );
      expect(find.textContaining('Less than'), findsNothing);

      await tester.tap(find.widgetWithText(Tab, 'Flashcards'));
      await tester.pumpAndSettle();
      await tester
          .element(find.byType(TabBarView))
          .read<StudyViewModel>()
          .addFlashcard(front: 'ATP', back: 'Energy');
      await tester.pumpAndSettle();
      expect(canTap(tester, 'Make with AI'), isFalse);
      expect(canTap(tester, 'Review'), isTrue);
      expect(find.text('Get 35 more'), findsOneWidget);
    },
    plan: basicMonthly,
    used: 14,
  );

  testNote('the free try leads to the plans once it is used up', (
    tester,
  ) async {
    expect(find.text("You've used your 5 free PDFs."), findsOneWidget);
    expect(find.text('Get 35 more'), findsNothing);
    expect(canTap(tester, 'See the plans'), isTrue);
  }, used: 5);

  testNote(
    'tells when the server says there is nothing left after all',
    (tester) async {
      // Used up meanwhile, on another phone.
      tryout.server.use(12);
      expect(canTap(tester, 'Make summary'), isTrue);
      await makeSummary(tester);
      expect(openAi.requests, isEmpty);
      expect(
        find.text("You've used all the PDFs you have for now."),
        findsOneWidget,
      );
      expect(canTap(tester, 'Make summary'), isFalse);
      expect(find.text('Get 35 more'), findsOneWidget);
    },
    plan: basicMonthly,
    used: 3,
  );

  testNote(
    'there are new ones once the month is over',
    (tester) async {
      expect(canTap(tester, 'Make summary'), isFalse);
      tryout.now = DateTime.utc(2027, 1, 28);
      await plans.refresh();
      await tester.pumpAndSettle();
      expect(canTap(tester, 'Make summary'), isTrue);
      expect(find.text('All 15 PDFs left this month'), findsOneWidget);
    },
    plan: basicMonthly,
    used: 15,
  );

  /// Opens Settings, scrolled to its last row, from the home screen.
  Future<void> openSettings(WidgetTester tester) async {
    await openPart(tester, 'Settings');
    await tester.scrollUntilVisible(find.byIcon(LucideIcons.sparkles), 100);
    await tester.pumpAndSettle();
  }

  testWidgetsWithDatabase('the server is asked about plans only where the '
      'study tools are', (tester, db) async {
    final server = TroubledPlanServer(PretendPlanServer());
    final notebook = await notebookWith(db, 'Mitochondria make ATP.');
    await pumpApp(tester, db, planServer: server, openAi: summaries(1));
    await openSettings(tester);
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
    expect(find.text('AI usage'), findsNothing);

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
    await tester.scrollUntilVisible(find.text('Get Basic'), 100);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Get Basic'));
    await tester.pumpAndSettle();
    preview.shop.answer(PurchaseState.paid);
    await tester.pumpAndSettle();
    router.pop();
    await tester.pumpAndSettle();
    expect(find.text('All 15 PDFs left this month'), findsOneWidget);
    expect(canTap(tester, 'Make summary'), isTrue);

    // Plans have the place in Settings of what the AI used.
    router.go(Routes.notebooks);
    await tester.pumpAndSettle();
    await openSettings(tester);
    expect(find.text('Plans'), findsOneWidget);
    expect(find.text('AI usage'), findsNothing);
    await tester.tap(find.text('Plans'));
    await tester.pumpAndSettle();
    expect(find.text('Your plan: Basic, monthly'), findsOneWidget);

    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    preview.dispose();
  });
}
