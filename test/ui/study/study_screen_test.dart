import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/ai.dart';
import '../../helpers/database.dart';
import '../../helpers/study.dart';

void main() {
  testWidgetsWithDatabase('makes nothing in builds without AI', (
    tester,
    db,
  ) async {
    final notebook = await notebookWith(db, 'Notes');
    await pumpStudy(
      tester,
      db,
      notebook.id,
      openAi: FakeOpenAi.withoutServer(),
    );

    expect(find.text('Study: Biology'), findsOneWidget);
    expect(find.textContaining("aren't switched on"), findsOneWidget);
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Make summary'),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgetsWithDatabase('makes a summary and says what it used', (
    tester,
    db,
  ) async {
    final notebook = await notebookWith(db, 'Mitochondria make ATP.');
    final openAi = FakeOpenAi(
      (_) => chatAnswer({
        'sections': [
          {
            'heading': 'Energy',
            'points': ['Mitochondria make ATP.', 'Cells use ATP.'],
          },
        ],
      }),
    );
    await pumpStudy(tester, db, notebook.id, openAi: openAi);

    await tester.tap(find.text('Make summary'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Make it'));
    await tester.pumpAndSettle();

    expect(find.text('Energy'), findsOneWidget);
    expect(find.text('Cells use ATP.'), findsOneWidget);
    // 1,000 × $0.10 + 200 × $0.50 per million.
    expect(find.text('Used 1,200 tokens, about \$0.0002.'), findsOneWidget);
    expect(find.text('Make again'), findsOneWidget);
  });

  testWidgetsWithDatabase('tells the AI what to focus on', (tester, db) async {
    final notebook = await notebookWith(db, 'Mitochondria make ATP.');
    final openAi = FakeOpenAi(
      (_) => chatAnswer({
        'sections': [
          {
            'heading': 'Energy',
            'points': ['Mitochondria make ATP.'],
          },
        ],
      }),
    );
    await pumpStudy(tester, db, notebook.id, openAi: openAi);

    await tester.tap(find.text('Make summary'));
    await tester.pumpAndSettle();
    // Closing it makes nothing.
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(openAi.chats, isEmpty);

    await tester.tap(find.text('Make summary'));
    await tester.pumpAndSettle();
    // There's one summary, so there's no number to pick.
    expect(find.textContaining('How many'), findsNothing);
    await tester.enterText(find.byType(TextField), 'Only ATP');
    await tester.tap(find.text('In simple words'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Make it'));
    await tester.pumpAndSettle();

    expect(
      taskOf(openAi.chats.single),
      contains('"Only ATP. In simple words"'),
    );
    expect(find.text('Energy'), findsOneWidget);

    // It remembers the request for next time.
    await tester.tap(find.text('Make again'));
    await tester.pumpAndSettle();
    expect(find.text('Only ATP. In simple words'), findsOneWidget);
  });

  testWidgetsWithDatabase('says why nothing was made', (tester, db) async {
    final notebook = await notebookWith(db, 'Notes');
    await pumpStudy(
      tester,
      db,
      notebook.id,
      openAi: FakeOpenAi((_) => openAiError(429, code: 'insufficient_quota')),
    );

    await tester.tap(find.text('Make summary'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Make it'));
    await tester.pumpAndSettle();

    expect(find.textContaining('run out of OpenAI credit'), findsOneWidget);
    expect(find.text('Make summary'), findsOneWidget);
  });

  testWidgetsWithDatabase('the study tools stay closed until a code opens '
      'them', (tester, db) async {
    final notebook = await notebookWith(db, 'Mitochondria make ATP.');
    final openAi = FakeOpenAi(
      (request) => request.url.path == '/v1/access'
          ? accessAnswer(request, works: 'GOOD-CODE-1234')
          : chatAnswer({
              'sections': [
                {
                  'heading': 'Energy',
                  'points': ['Mitochondria make ATP.'],
                },
              ],
            }),
    );
    await pumpStudy(tester, db, notebook.id, openAi: openAi, locked: true);
    FilledButton make() =>
        tester.widget(find.widgetWithText(FilledButton, 'Make summary'));

    expect(find.textContaining('closed for now'), findsOneWidget);
    expect(make().onPressed, isNull);

    await tester.tap(find.text('Enter code'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'WRONG-CODE-0000');
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.textContaining("That code doesn't work."), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'GOOD-CODE-1234');
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('The study tools are open on this phone.'), findsOneWidget);
    expect(find.textContaining('closed for now'), findsNothing);
    expect(make().onPressed, isNotNull);

    await tester.tap(find.text('Make summary'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Make it'));
    await tester.pumpAndSettle();
    expect(find.text('Energy'), findsOneWidget);
    expect(
      openAi.requests.last.headers['X-Study-Code'],
      'GOOD-CODE-1234',
    );
  });
}
