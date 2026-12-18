import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/ai.dart';
import '../../helpers/database.dart';
import '../../helpers/study.dart';

void main() {
  testWidgetsWithDatabase('makes flashcards with the AI and reviews them', (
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
          'cards': [
            {'front': 'What makes ATP?', 'back': 'Mitochondria'},
            {'front': 'What is ATP for?', 'back': 'Energy'},
          ],
        }),
      ),
      keys: MemoryKeyStore('sk-test'),
    );
    await tester.tap(find.text('Flashcards'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Make flashcards'));
    await tester.pumpAndSettle();

    expect(find.text('2 cards to review'), findsOneWidget);
    expect(find.text('What makes ATP?'), findsOneWidget);

    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();

    expect(find.text('2 cards left'), findsOneWidget);
    expect(find.text('What makes ATP?'), findsOneWidget);
    expect(find.text('Mitochondria'), findsNothing);

    await tester.tap(find.text('Show answer'));
    await tester.pumpAndSettle();
    expect(find.text('Mitochondria'), findsOneWidget);
    expect(find.text('Easy'), findsOneWidget);

    await tester.tap(find.text('Easy'));
    await tester.pumpAndSettle();
    expect(find.text('What is ATP for?'), findsOneWidget);

    await tester.tap(find.text('Show answer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Easy'));
    await tester.pumpAndSettle();

    expect(find.text('Done for now'), findsOneWidget);
    expect(find.textContaining('You reviewed 2 cards.'), findsOneWidget);

    await tester.tap(find.text('Back to cards'));
    await tester.pumpAndSettle();

    expect(find.text('All caught up'), findsOneWidget);
  });

  testWidgetsWithDatabase('a forgotten card comes back in the same review', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpStudy(
      tester,
      db,
      notebook.id,
      openAi: FakeOpenAi(),
      keys: MemoryKeyStore(),
    );
    await tester.tap(find.text('Flashcards'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Or write your own card'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Powerhouse?');
    await tester.enterText(find.byType(TextField).at(1), 'Mitochondria');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Show answer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Forgot'));
    await tester.pumpAndSettle();

    expect(find.text('Powerhouse?'), findsOneWidget);
    expect(find.text('1 card left'), findsOneWidget);

    await tester.tap(find.text('Show answer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Good'));
    await tester.pumpAndSettle();

    expect(find.text('Done for now'), findsOneWidget);
  });

  testWidgetsWithDatabase('writes, changes and deletes a card', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpStudy(
      tester,
      db,
      notebook.id,
      openAi: FakeOpenAi(),
      keys: MemoryKeyStore(),
    );
    await tester.tap(find.text('Flashcards'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Or write your own card'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Powerhouse?');
    await tester.enterText(find.byType(TextField).at(1), 'Mitochondria');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();

    expect(find.text('1 card to review'), findsOneWidget);

    await tester.tap(find.text('Powerhouse?'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(1), 'The mitochondrion');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('The mitochondrion'), findsOneWidget);

    await tester.tap(find.text('Powerhouse?'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Delete'));
    await tester.pumpAndSettle();

    expect(find.text('Or write your own card'), findsOneWidget);
  });
}
