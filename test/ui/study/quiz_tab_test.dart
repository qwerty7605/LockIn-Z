import 'package:flutter_test/flutter_test.dart';

import '../../helpers/ai.dart';
import '../../helpers/database.dart';
import '../../helpers/study.dart';

void main() {
  testWidgetsWithDatabase('makes a quiz, takes it and keeps the score', (
    tester,
    db,
  ) async {
    final notebook = await notebookWith(db, 'Mitochondria make ATP.');
    await pumpStudy(
      tester,
      db,
      notebook.id,
      openAi: FakeOpenAi(
        (_) => chatAnswer({
          'questions': [
            for (final question in ['What makes ATP?', 'What is ATP?'])
              {
                'question': question,
                'choices': ['Right', 'Wrong 1', 'Wrong 2', 'Wrong 3'],
                'answer': 0,
                'explanation': 'The notes say so.',
              },
          ],
        }),
      ),
    );
    await tester.tap(find.text('Quiz'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Make quiz'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Make it'));
    await tester.pumpAndSettle();
    expect(find.text('2 questions'), findsOneWidget);

    await tester.tap(find.text('Start quiz'));
    await tester.pumpAndSettle();
    expect(find.text('Question 1 of 2'), findsOneWidget);
    expect(find.text('What makes ATP?'), findsOneWidget);

    await tester.tap(find.text('Right'));
    await tester.pumpAndSettle();
    expect(find.text('Right!'), findsOneWidget);
    expect(find.text('The notes say so.'), findsOneWidget);

    await tester.tap(find.text('Next'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Wrong 1'));
    await tester.pumpAndSettle();
    expect(find.text('Not quite.'), findsOneWidget);

    await tester.tap(find.text('See score'));
    await tester.pumpAndSettle();
    expect(find.text('You got 1 of 2 right'), findsOneWidget);

    await tester.tap(find.text('Done'));
    await tester.pumpAndSettle();
    expect(find.text('Last time you got 1 of 2 right.'), findsOneWidget);
  });

  testWidgetsWithDatabase('asks for as many questions as picked', (
    tester,
    db,
  ) async {
    final notebook = await notebookWith(db, 'Mitochondria make ATP.');
    final openAi = FakeOpenAi(
      (_) => chatAnswer({
        'questions': [
          {
            'question': 'What makes ATP?',
            'choices': ['Right', 'Wrong 1', 'Wrong 2', 'Wrong 3'],
            'answer': 0,
            'explanation': 'The notes say so.',
          },
        ],
      }),
    );
    await pumpStudy(tester, db, notebook.id, openAi: openAi);
    await tester.tap(find.text('Quiz'));
    await tester.pumpAndSettle();
    String asked(int request) =>
        ((openAi.chats[request]['messages'] as List)[0] as Map)['content']
            as String;

    await tester.tap(find.text('Make quiz'));
    await tester.pumpAndSettle();
    expect(find.text('How many questions'), findsOneWidget);
    expect(find.text('More takes longer to make.'), findsNothing);
    await tester.tap(find.text('50'));
    await tester.pumpAndSettle();
    expect(find.text('More takes longer to make.'), findsOneWidget);
    await tester.tap(find.text('Make it'));
    await tester.pumpAndSettle();
    expect(asked(0), contains('quiz of 50 questions'));

    // It remembers the number for next time.
    await tester.tap(find.text('Make a new quiz'));
    await tester.pumpAndSettle();
    expect(find.text('More takes longer to make.'), findsOneWidget);
    await tester.tap(find.text('Make it'));
    await tester.pumpAndSettle();
    expect(asked(1), contains('quiz of 50 questions'));
  });
}
