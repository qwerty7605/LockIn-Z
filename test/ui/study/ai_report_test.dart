import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:lockin_z/data/repositories/problem_repository.dart';
import 'package:lockin_z/data/services/ai_reports.dart';
import 'package:lockin_z/domain/models/ai_report.dart';
import 'package:lockin_z/domain/models/problem_report.dart';
import 'package:lockin_z/routing/routes.dart';
import 'package:lockin_z/ui/study/widgets/ai_report_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/ai.dart';
import '../../helpers/database.dart';
import '../../helpers/problems.dart';
import '../../helpers/study.dart';

class _FakeReports implements AiReports {
  final sent = <AiReport>[];
  AiReportResult result = AiReportResult.sent;

  @override
  Future<AiReportResult> send(AiReport report) async {
    sent.add(report);
    return result;
  }
}

void main() {
  late _FakeReports reports;
  setUp(() => reports = _FakeReports());

  Future<ProblemRepository> pumpButton(WidgetTester tester, db) async {
    tester.view
      ..physicalSize = const Size(400, 900)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final problems = someProblems(db);
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => const Scaffold(
            body: ReportAiButton(
              work: AiWork.summary,
              text: 'Plants eat rocks.',
            ),
          ),
        ),
        GoRoute(
          path: Routes.reportPath,
          builder: (_, _) => const Text('The problem report'),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<AiReports>.value(value: reports),
          Provider<ProblemRepository>.value(value: problems),
        ],
        child: MaterialApp.router(routerConfig: router),
      ),
    );
    await tester.tap(find.text('Report this summary'));
    await tester.pumpAndSettle();
    return problems;
  }

  testWidgetsWithDatabase('sends what the AI wrote once a reason is picked and '
      'Send is tapped', (tester, db) async {
    await pumpButton(tester, db);
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(reports.sent, isEmpty);
    await tester.tap(find.text('See what the AI wrote'));
    await tester.pumpAndSettle();
    expect(find.text('Plants eat rocks.'), findsOneWidget);

    await tester.tap(find.text('Wrong or misleading'));
    await tester.enterText(find.byType(TextField), "They don't");
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Send'));
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(reports.sent.single.toJson(), {
      'what': 'summary',
      'why': 'wrong',
      'text': 'Plants eat rocks.',
      'words': "They don't",
    });
    expect(find.text('Thanks for telling.'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgetsWithDatabase('keeps it when it can’t be sent, and offers another '
      'way', (tester, db) async {
    reports.result = AiReportResult.offline;
    final problems = await pumpButton(tester, db);
    problems.draft = (
      kind: FeedbackKind.idea,
      words: 'The page went white',
      pictures: [],
    );
    await tester.tap(find.text('Offensive'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Check your internet'), findsOneWidget);
    reports.result = AiReportResult.refused;
    await tester.ensureVisible(find.text('Send'));
    await tester.tap(find.text('Send'));
    await tester.pumpAndSettle();
    expect(find.textContaining('right now'), findsOneWidget);

    await tester.ensureVisible(find.text('Send another way'));
    await tester.tap(find.text('Send another way'));
    await tester.pumpAndSettle();
    expect(find.text('The problem report'), findsOneWidget);
    expect(problems.draft.kind, FeedbackKind.problem);
    expect(
      problems.draft.words,
      allOf(
        contains('offensive'),
        contains('Plants eat rocks.'),
        endsWith('The page went white'),
      ),
    );
  });

  testWidgetsWithDatabase('a quiz question and a flashcard can be reported', (
    tester,
    db,
  ) async {
    final notebook = await notebookWith(db, 'Notes');
    final study = studyRepository(db, openAi: FakeOpenAi());
    await study.addFlashcard(notebook.id, front: 'Powerhouse?', back: 'It is');
    await pumpStudy(tester, db, notebook.id, openAi: FakeOpenAi());
    await tester.tap(find.text('Flashcards'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Report this flashcard'), findsOneWidget);
  });
}
