import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/flashcard.dart';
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
    );
    await tester.tap(find.text('Flashcards'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Make flashcards'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Make it'));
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

  testWidgetsWithDatabase('a review goes on without cards reviewed on another '
      'screen', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final study = studyRepository(db, openAi: FakeOpenAi());
    for (final front in ['One?', 'Two?', 'Three?']) {
      await study.addFlashcard(notebook.id, front: front, back: 'So');
    }
    await pumpStudy(tester, db, notebook.id, openAi: FakeOpenAi());
    await tester.tap(find.text('Flashcards'));
    await tester.pumpAndSettle();
    expect(find.text('3 cards to review'), findsOneWidget);
    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();
    expect(find.text('3 cards left'), findsOneWidget);

    // As when a reminder is tapped meanwhile.
    for (final card in (await study.dueFlashcards()).take(2)) {
      await study.review(card, ReviewRating.easy);
    }
    await tester.pumpAndSettle();
    expect(find.text('1 card left'), findsOneWidget);

    await tester.tap(find.text('Show answer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Easy'));
    await tester.pumpAndSettle();
    expect(find.textContaining('You reviewed 1 card.'), findsOneWidget);
    await tester.tap(find.text('Back to cards'));
    await tester.pumpAndSettle();
    expect(find.text('All caught up'), findsOneWidget);
  });

  testWidgetsWithDatabase('a forgotten card comes back in the same review', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpStudy(tester, db, notebook.id, openAi: FakeOpenAi());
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
    await pumpStudy(tester, db, notebook.id, openAi: FakeOpenAi());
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
    // It comes back the same, with when it's due.
    await tester.tap(find.text('Undo'));
    await tester.pumpAndSettle();
    expect(find.text('Powerhouse?'), findsOneWidget);
    expect(find.text('The mitochondrion'), findsOneWidget);
    expect(find.text('1 card to review'), findsOneWidget);
  });

  testWidgetsWithDatabase('a card needs both sides, and keeps what is typed', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpStudy(tester, db, notebook.id, openAi: FakeOpenAi());
    await tester.tap(find.text('Flashcards'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Or write your own card'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField).at(0), 'Powerhouse?');
    await tester.enterText(find.byType(TextField).at(1), '  ');
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Type the answer.'), findsOneWidget);
    expect(find.text('Type a question or a term.'), findsNothing);
    expect(find.text('Powerhouse?'), findsOneWidget);
    await tester.enterText(find.byType(TextField).at(1), 'Mitochondria');
    await tester.pumpAndSettle();
    expect(find.text('Type the answer.'), findsNothing);
    await tester.tap(find.text('Save'));
    await tester.pumpAndSettle();
    expect(find.text('Mitochondria'), findsOneWidget);
    expect(find.text('1 card to review'), findsOneWidget);
  });

  testWidgetsWithDatabase('a card closed half written is asked about', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpStudy(tester, db, notebook.id, openAi: FakeOpenAi());
    Future<void> tap(String words) async {
      await tester.tap(find.text(words));
      await tester.pumpAndSettle();
    }

    await tap('Flashcards');
    await tap('Or write your own card');
    await tap('Cancel');
    expect(find.byType(AlertDialog), findsNothing);

    await tap('Or write your own card');
    await tester.enterText(find.byType(TextField).at(0), 'Powerhouse?');
    await tap('Cancel');
    expect(find.text('Close without saving?'), findsOneWidget);
    await tap('Keep editing');
    expect(find.text('Powerhouse?'), findsOneWidget);
    await tap('Cancel');
    await tap("Don't save");
    expect(find.byType(AlertDialog), findsNothing);
    expect(find.text('Powerhouse?'), findsNothing);
  });

  testWidgetsWithDatabase('a tap anywhere on the card turns it over', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpStudy(tester, db, notebook.id, openAi: FakeOpenAi());
    await writeCard(tester, 'Powerhouse?', 'Mitochondria');
    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();

    // Near the card's corner, away from the words.
    final card = tester.getRect(find.byType(Card));
    await tester.tapAt(card.bottomRight - const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.text('Mitochondria'), findsOneWidget);
    expect(find.text('Good'), findsOneWidget);

    await tester.tapAt(card.topLeft + const Offset(20, 20));
    await tester.pumpAndSettle();
    expect(find.text('Mitochondria'), findsNothing);
  });

  testWidgetsWithDatabase(
    'with smart review off, the cards are flipped through without rating',
    (tester, db) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await pumpStudy(tester, db, notebook.id, openAi: FakeOpenAi());
      await writeCard(tester, 'Powerhouse?', 'Mitochondria');
      await writeCard(tester, 'Energy?', 'ATP');

      await tester.tap(find.text('Smart review'));
      await tester.pumpAndSettle();
      expect(find.text('Review'), findsNothing);
      expect(await SettingsRepository(db).spacedReview(), isFalse);

      await tester.tap(find.text('Practice'));
      await tester.pumpAndSettle();
      expect(find.text('Card 1 of 2'), findsOneWidget);
      expect(find.text('Powerhouse?'), findsOneWidget);
      expect(find.text('Forgot'), findsNothing);

      await tester.tap(find.text('Powerhouse?'));
      await tester.pumpAndSettle();
      expect(find.text('Mitochondria'), findsOneWidget);
      expect(find.text('Good'), findsNothing);

      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      expect(find.text('Energy?'), findsOneWidget);
      await tester.tap(find.text('Previous'));
      await tester.pumpAndSettle();
      expect(find.text('Powerhouse?'), findsOneWidget);
      await tester.tap(find.text('Next'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Finish'));
      await tester.pumpAndSettle();

      expect(find.text('Done for now'), findsOneWidget);
      expect(find.textContaining('You went through 2 cards.'), findsOneWidget);
      await tester.tap(find.text('Back to cards'));
      await tester.pumpAndSettle();
      // Nothing was rated, so both are still new and due.
      final cards = await studyRepository(
        db,
        openAi: FakeOpenAi(),
      ).flashcards(notebook.id);
      expect(cards.every((card) => card.isNew), isTrue);
    },
  );

  testWidgetsWithDatabase('asks for as many cards as picked', (
    tester,
    db,
  ) async {
    final notebook = await notebookWith(db, 'Mitochondria make ATP.');
    final openAi = FakeOpenAi(
      (_) => chatAnswer({
        'cards': [
          {'front': 'What makes ATP?', 'back': 'Mitochondria'},
        ],
      }),
    );
    await pumpStudy(tester, db, notebook.id, openAi: openAi);
    await tester.tap(find.text('Flashcards'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Make flashcards'));
    await tester.pumpAndSettle();
    expect(find.text('How many cards'), findsOneWidget);
    await tester.tap(find.text('30'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Make it'));
    await tester.pumpAndSettle();

    expect(taskOf(openAi.chats.single), contains('Make 30 flashcards'));
    expect(find.text('What makes ATP?'), findsOneWidget);
  });
}

/// Writes a flashcard from the Flashcards tab.
Future<void> writeCard(WidgetTester tester, String front, String back) async {
  if (find.text('Flashcards').evaluate().isNotEmpty &&
      find.text('Add card').evaluate().isEmpty &&
      find.text('Or write your own card').evaluate().isEmpty) {
    await tester.tap(find.text('Flashcards'));
    await tester.pumpAndSettle();
  }
  final add = find.text('Or write your own card').evaluate().isNotEmpty
      ? find.text('Or write your own card')
      : find.text('Add card');
  await tester.tap(add);
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).at(0), front);
  await tester.enterText(find.byType(TextField).at(1), back);
  await tester.tap(find.text('Save'));
  await tester.pumpAndSettle();
}
