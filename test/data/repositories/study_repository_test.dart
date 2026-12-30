import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/ai_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/study_repository.dart';
import 'package:lockin_z/domain/models/flashcard.dart';

import '../../helpers/ai.dart';
import '../../helpers/study.dart';

void main() {
  late AppDatabase db;
  late DateTime now;

  setUp(() {
    now = DateTime.utc(2026, 12, 19, 9);
    db = AppDatabase(NativeDatabase.memory());
  });
  tearDown(() => db.close());

  StudyRepository study(FakeOpenAi openAi) =>
      studyRepository(db, openAi: openAi, clock: () => now);

  test(
    'every request starts the same, so OpenAI can reuse the notes',
    () async {
      final notebook = await notebookWith(db, 'Mitochondria make ATP.');
      final openAi = FakeOpenAi(
        (_) => chatAnswer({
          'sections': [
            {
              'heading': 'Cells',
              'points': ['Mitochondria make ATP.'],
            },
          ],
          'cards': [
            {'front': 'What makes ATP?', 'back': 'Mitochondria'},
          ],
          'questions': [
            {
              'question': 'What makes ATP?',
              'right': 'Mitochondria',
              'wrong': ['Ribosomes', 'Nuclei', 'Vacuoles'],
              'explanation': 'The notes say so.',
            },
          ],
        }),
      );
      final repository = study(openAi);

      await repository.makeSummary(notebook.id);
      await repository.makeFlashcards(notebook.id, count: 30);
      await repository.makeQuiz(notebook.id, focus: 'Only ATP');

      final [summary, cards, quiz] = openAi.chats;
      for (final chat in [cards, quiz]) {
        expect(instructionsOf(chat), instructionsOf(summary));
        expect(notesOf(chat), notesOf(summary));
        expect(chat['response_format'], summary['response_format']);
        expect(chat['model'], summary['model']);
        expect(chat['reasoning_effort'], summary['reasoning_effort']);
      }
      // What to make comes after the notes.
      expect(taskOf(summary), contains('Fill in `sections`'));
      expect(taskOf(cards), contains('Fill in `cards`'));
      expect(taskOf(quiz), contains('Fill in `questions`'));
      expect(taskOf(quiz), endsWith('Student: "Only ATP"'));
    },
  );

  group('only some of the pages', () {
    const some = (first: 2, last: 3);

    test('are all the AI gets, for whatever it makes', () async {
      final notebook = await notebookWithPages(db, [
        'My diary',
        'Mitochondria make ATP.',
        'Cells use ATP.',
        'My password',
      ]);
      final openAi = FakeOpenAi((_) => chatAnswer({}));
      final repository = study(openAi);

      for (final make in [
        repository.makeSummary,
        repository.makeFlashcards,
        repository.makeQuiz,
      ]) {
        await expectLater(
          make(notebook.id, pages: some),
          throwsA(isA<AiException>()),
        );
      }

      expect(openAi.chats, hasLength(3));
      for (final chat in openAi.chats) {
        expect(
          notesOf(chat),
          'Page 2\nMitochondria make ATP.\n\nPage 3\nCells use ATP.',
        );
        expect(jsonEncode(chat), isNot(contains('My diary')));
        expect(jsonEncode(chat), isNot(contains('My password')));
      }
    });

    test('share the cards among them', () async {
      final notebook = await notebookWithPages(db, [
        for (var page = 0; page < 6; page++) 'x' * 100,
      ]);
      final openAi = FakeOpenAi((_) => chatAnswer({}));

      await expectLater(
        study(openAi).makeFlashcards(notebook.id, pages: some, count: 30),
        throwsA(isA<AiException>()),
      );

      expect(
        taskOf(openAi.chats.single),
        contains('fair share: page 2: 15 cards; page 3: 15 cards.'),
      );
    });

    test('cost nothing when they have no words', () async {
      final notebook = await notebookWithPages(db, ['Cells', ' ', ' ']);
      final openAi = FakeOpenAi((_) => chatAnswer({}));

      await expectLater(
        study(openAi).makeSummary(notebook.id, pages: some),
        throwsA(
          isA<NothingToStudyException>().having((e) => e.pages, 'pages', some),
        ),
      );
      expect(openAi.requests, isEmpty);
    });
  });

  group('fair shares', () {
    test('ask each part of the notes for its share, by its text', () async {
      final notebook = await notebookWithPages(db, [
        'a' * 300,
        'b' * 100,
        'c' * 100,
      ]);
      final openAi = FakeOpenAi((_) => chatAnswer({'cards': <Object>[]}));

      await expectLater(
        study(openAi).makeFlashcards(notebook.id, count: 15),
        throwsA(isA<AiException>()),
      );

      expect(
        taskOf(openAi.chats.single),
        contains(
          'Give each part of the notes its fair share: page 1: 9 cards; '
          'page 2: 3 cards; page 3: 3 cards.',
        ),
      );
    });

    test('cut the notes into runs of pages with about as much text', () async {
      final notebook = await notebookWithPages(db, [
        for (var page = 0; page < 6; page++) 'x' * 100,
      ]);
      final openAi = FakeOpenAi((_) => chatAnswer({'questions': <Object>[]}));

      await expectLater(
        study(openAi).makeQuiz(notebook.id, count: 10),
        throwsA(isA<AiException>()),
      );

      expect(
        taskOf(openAi.chats.single),
        contains('pages 1–3: 5 questions; pages 4–6: 5 questions.'),
      );
    });

    test('give a part too small for a share to the one before', () async {
      final notebook = await notebookWithPages(db, [
        'a' * 1000,
        'b' * 1000,
        'c' * 1000,
        'd',
      ]);
      final openAi = FakeOpenAi((_) => chatAnswer({'cards': <Object>[]}));

      await expectLater(
        study(openAi).makeFlashcards(notebook.id, count: 15),
        throwsA(isA<AiException>()),
      );

      expect(
        taskOf(openAi.chats.single),
        contains('pages 1–2: 10 cards; pages 3–4: 5 cards.'),
      );
    });

    test('are left out for short notes and requests of their own', () async {
      final notebook = await notebookWithPages(db, ['a' * 100, 'b' * 100]);
      final openAi = FakeOpenAi((_) => chatAnswer({'cards': <Object>[]}));
      final repository = study(openAi);

      for (final (count, focus) in [(5, null), (30, 'Only page 2')]) {
        await expectLater(
          repository.makeFlashcards(notebook.id, count: count, focus: focus),
          throwsA(isA<AiException>()),
        );
      }

      for (final chat in openAi.chats) {
        expect(taskOf(chat), isNot(contains('fair share')));
      }
    });

    test('are kept when the AI makes too many from one part', () async {
      final notebook = await notebookWithPages(db, ['a' * 100, 'b' * 100]);
      final openAi = FakeOpenAi(
        (_) => chatAnswer({
          'cards': [
            for (var i = 0; i < 18; i++)
              {'page': 1, 'front': 'One $i', 'back': 'Back'},
            for (var i = 0; i < 2; i++)
              {'page': 2, 'front': 'Two $i', 'back': 'Back'},
          ],
        }),
      );

      final made = await study(openAi).makeFlashcards(notebook.id, count: 10);

      final fronts = [for (final card in made.value) card.front];
      expect(fronts, hasLength(10));
      // Both from page 2, and the rest spread over page 1, in order.
      expect(fronts.where((front) => front.startsWith('Two')), [
        'Two 0',
        'Two 1',
      ]);
      expect(fronts.first, 'One 0');
      expect(fronts, contains('One 17'));
    });

    test('are kept for quizzes too', () async {
      final notebook = await notebookWithPages(db, ['a' * 100, 'b' * 100]);
      Map<String, Object?> question(int page, int i) => {
        'page': page,
        'question': 'Q$page.$i',
        'right': 'A',
        'wrong': ['B', 'C', 'D'],
        'explanation': 'Because.',
      };
      final openAi = FakeOpenAi(
        (_) => chatAnswer({
          'questions': [
            for (var i = 0; i < 3; i++) question(1, i),
            for (var i = 0; i < 12; i++) question(2, i),
          ],
        }),
      );

      final made = await study(openAi).makeQuiz(notebook.id, count: 10);

      final asked = [for (final q in made.value.questions) q.question];
      expect(asked, hasLength(10));
      expect(asked.where((q) => q.startsWith('Q1.')), ['Q1.0', 'Q1.1', 'Q1.2']);
    });

    test('ask for the page each card and question is from', () async {
      final notebook = await notebookWith(db, 'Mitochondria make ATP.');
      final openAi = FakeOpenAi((_) => chatAnswer({'cards': <Object>[]}));

      await expectLater(
        study(openAi).makeFlashcards(notebook.id),
        throwsA(isA<AiException>()),
      );

      final format = openAi.chats.single['response_format'] as Map;
      final schema = (format['json_schema'] as Map)['schema'] as Map;
      Map<String, Object?> itemOf(String part) {
        final list = ((schema['properties'] as Map)[part] as Map)['anyOf'];
        return ((list as List).first as Map)['items'] as Map<String, Object?>;
      }

      expect((itemOf('cards')['properties'] as Map).keys.first, 'page');
      expect((itemOf('questions')['properties'] as Map).keys.first, 'page');
    });
  });

  test('ask for one thing a card and believable wrong choices', () async {
    final notebook = await notebookWith(db, 'Mitochondria make ATP.');
    final openAi = FakeOpenAi((_) => chatAnswer({}));
    final repository = study(openAi);

    await expectLater(
      repository.makeFlashcards(notebook.id),
      throwsA(isA<AiException>()),
    );
    await expectLater(
      repository.makeQuiz(notebook.id),
      throwsA(isA<AiException>()),
    );

    final [cards, quiz] = [for (final chat in openAi.chats) taskOf(chat)];
    expect(cards, contains('never join two questions with "and"'));
    expect(cards, contains('split a list of more than three things'));
    // The AI wrote "(Page 2)" after every answer until told not to.
    expect(cards, contains("in `page` only, not in the card's words"));
    expect(quiz, contains('mistakes a student could really make'));
    expect(quiz, contains('no "all of the above"'));
    expect(quiz, contains('Give its right answer, then three wrong ones'));
    // Written right after the right answer, the wrong ones match it: the
    // right one was the longest in 22% of questions, down from 66% when
    // all four came at once.
    expect(quiz, contains('so its length gives nothing away'));
  });

  group('summaries', () {
    test('are made from the notes, kept, and replaced by the next', () async {
      final notebook = await notebookWith(db, 'Mitochondria make ATP.');
      final openAi = FakeOpenAi(
        (_) => chatAnswer({
          'sections': [
            {
              'heading': 'Cells',
              'points': ['Mitochondria make ATP.', ' '],
            },
            {'heading': '', 'points': <String>[]},
          ],
        }),
      );

      final made = await study(openAi).makeSummary(notebook.id);

      expect(made.tokens.total, 1200);
      final chat = openAi.chats.single;
      expect(taskOf(chat), contains('Summarize'));
      expect(notesOf(chat), 'Page 1\nMitochondria make ATP.');
      expect(taskOf(chat), isNot(contains('Student:')));

      await study(openAi)
          .makeSummary(notebook.id, focus: '  Only ATP, in simple words ');
      expect(
        taskOf(openAi.chats.last),
        endsWith('Student: "Only ATP, in simple words"'),
      );
      final format = chat['response_format'] as Map;
      expect((format['json_schema'] as Map)['strict'], isTrue);
      // It names the notes' language first, which keeps it writing in it.
      final schema = (format['json_schema'] as Map)['schema'] as Map;
      expect((schema['properties'] as Map).keys, [
        'language',
        'sections',
        'cards',
        'questions',
      ]);
      expect(schema['required'], [
        'language',
        'sections',
        'cards',
        'questions',
      ]);
      expect(
        instructionsOf(chat),
        contains('Start with the language the notes are mostly in'),
      );

      final kept = (await study(openAi).summary(notebook.id))!;
      expect(kept.sections.single.heading, 'Cells');
      expect(kept.sections.single.points, ['Mitochondria make ATP.']);
      expect(kept.createdAt, now);
      // So backups take it.
      expect(
        (await NotebookRepository(
          db,
        ).watchNotebook(notebook.id).first)!.updatedAt,
        now,
      );

      now = now.add(const Duration(days: 1));
      await study(
        FakeOpenAi(
          (_) => chatAnswer({
            'sections': [
              {
                'heading': 'Energy',
                'points': ['ATP'],
              },
            ],
          }),
        ),
      ).makeSummary(notebook.id);
      final replaced = (await study(openAi).summary(notebook.id))!;
      expect(replaced.sections.single.heading, 'Energy');
      expect(replaced.createdAt, now);
    });

    test('get the words in a photo, and never the photo', () async {
      final notebook = await notebookWith(db, 'My notes');
      final (photos, photo) = await placePhoto(db, notebook.id, [
        'Osmosis moves water.',
      ], y: 100);
      final openAi = FakeOpenAi(
        (_) => chatAnswer({
          'sections': [
            {
              'heading': 'Osmosis',
              'points': ['It moves water.'],
            },
          ],
        }),
      );

      await studyRepository(
        db,
        openAi: openAi,
        pictureWords: photos,
      ).makeSummary(notebook.id);

      final request = openAi.requests.single;
      expect(
        notesOf(openAi.chats.single),
        'Page 1\nMy notes\nOsmosis moves water.',
      );
      expect(request.body, isNot(contains(base64Encode(photo))));
      expect(request.body, isNot(contains('image')));
      for (final message in openAi.chats.single['messages'] as List) {
        // Only words: pictures would come as a list of parts.
        expect((message as Map)['content'], isA<String>());
      }
    });

    test('get the words of a scanned PDF, and never its pages', () async {
      final scan = FakeScannedPdf(db, [
        ['Osmosis moves water.'],
      ]);
      final notebook = await scan.import();
      final openAi = FakeOpenAi(
        (_) => chatAnswer({
          'sections': [
            {
              'heading': 'Osmosis',
              'points': ['It moves water.'],
            },
          ],
        }),
      );

      await studyRepository(
        db,
        openAi: openAi,
        scannedPdf: scan,
      ).makeSummary(notebook.id);

      expect(notesOf(openAi.chats.single), 'Page 1\nOsmosis moves water.');
      for (final message in openAi.chats.single['messages'] as List) {
        // Only words: pictures would come as a list of parts.
        expect((message as Map)['content'], isA<String>());
      }
    });

    test("aren't made of a notebook with no words", () async {
      final notebook = await NotebookRepository(db).createNotebook('Empty');
      final openAi = FakeOpenAi((_) => chatAnswer({}));

      await expectLater(
        study(openAi).makeSummary(notebook.id),
        throwsA(isA<NothingToStudyException>()),
      );
      expect(openAi.requests, isEmpty);
    });

    test('an empty answer keeps the summary before', () async {
      final notebook = await notebookWith(db, 'Notes');
      await study(
        FakeOpenAi(
          (_) => chatAnswer({
            'sections': [
              {
                'heading': 'Old',
                'points': ['Kept'],
              },
            ],
          }),
        ),
      ).makeSummary(notebook.id);

      await expectLater(
        study(FakeOpenAi((_) => chatAnswer({'sections': <Object>[]})))
            .makeSummary(notebook.id),
        throwsA(isA<AiException>()),
      );
      expect(
        (await study(FakeOpenAi()).summary(notebook.id))!
            .sections
            .single
            .heading,
        'Old',
      );
    });

    test('go with their notebook', () async {
      final notebook = await notebookWith(db, 'Notes');
      await study(
        FakeOpenAi(
          (_) => chatAnswer({
            'sections': [
              {
                'heading': 'A',
                'points': ['B'],
              },
            ],
          }),
        ),
      ).makeSummary(notebook.id);

      await NotebookRepository(db).deleteNotebook(notebook.id);

      expect(await study(FakeOpenAi()).summary(notebook.id), isNull);
    });
  });

  group('flashcards', () {
    test('are made from the notes, new ones only, in order', () async {
      final notebook = await notebookWith(db, 'Mitochondria make ATP.');
      final repository = study(FakeOpenAi());
      await repository.addFlashcard(
        notebook.id,
        front: 'What makes ATP?',
        back: 'Mitochondria',
      );
      now = now.add(const Duration(minutes: 1));
      final openAi = FakeOpenAi(
        (_) => chatAnswer({
          'cards': [
            {'front': 'What is ATP?', 'back': 'Energy for cells'},
            {'front': 'what makes ATP', 'back': 'Repeat'},
            {'front': ' ', 'back': 'Empty'},
            {'front': 'Where is ATP made?', 'back': 'In mitochondria'},
          ],
        }),
      );

      final made = await study(openAi).makeFlashcards(notebook.id);

      expect(
        [for (final card in made.value) card.front],
        ['What is ATP?', 'Where is ATP made?'],
      );
      expect(taskOf(openAi.chats.single), contains('- What makes ATP?'));
      final kept = await repository.flashcards(notebook.id);
      expect(
        [for (final card in kept) card.front],
        ['What makes ATP?', 'What is ATP?', 'Where is ATP made?'],
      );
      expect(kept.every((card) => card.isNew && card.isDue(now)), isTrue);
    });

    test('can be asked for 50 at a time, no more', () async {
      final notebook = await notebookWith(db, 'Mitochondria make ATP.');
      var call = 0;
      final openAi = FakeOpenAi(
        (_) => chatAnswer({
          'cards': [
            {'front': 'Card ${++call}', 'back': 'Back'},
          ],
        }),
      );
      final repository = study(openAi);

      await repository.makeFlashcards(notebook.id, count: 50);
      await repository.makeFlashcards(notebook.id, count: 500);

      for (final chat in openAi.chats) {
        final instructions = taskOf(chat);
        expect(instructions, contains('Make 50 flashcards'));
      }
      expect(await repository.flashcards(notebook.id), hasLength(2));
    });

    test('made too many, keep the number asked for, from all along', () async {
      final notebook = await notebookWith(db, 'Mitochondria make ATP.');
      final made = await study(
        FakeOpenAi(
          (_) => chatAnswer({
            'cards': [
              for (var i = 0; i < 57; i++) {'front': 'Card $i', 'back': 'Back'},
            ],
          }),
        ),
      ).makeFlashcards(notebook.id, count: 50);

      final fronts = [for (final card in made.value) card.front];
      expect(fronts, hasLength(50));
      // The first and the last parts of the notes are both still there.
      expect(fronts.first, 'Card 0');
      expect(fronts.last, 'Card 56');
      expect(fronts.toSet(), hasLength(50));
    });

    test('say so when the AI made none that are new', () async {
      final notebook = await notebookWith(db, 'Notes');
      await study(FakeOpenAi())
          .addFlashcard(notebook.id, front: 'A', back: 'B');

      await expectLater(
        study(
          FakeOpenAi(
            (_) => chatAnswer({
              'cards': [
                {'front': 'a', 'back': 'Again'},
              ],
            }),
          ),
        ).makeFlashcards(notebook.id),
        throwsA(isA<AiException>()),
      );
    });

    test('can be changed and deleted', () async {
      final notebook = await notebookWith(db, 'Notes');
      final repository = study(FakeOpenAi());
      final card = await repository.addFlashcard(
        notebook.id,
        front: ' Front ',
        back: ' Back ',
      );

      await repository.editFlashcard(
        card.id,
        front: 'New front',
        back: 'New back',
      );
      final edited = (await repository.flashcards(notebook.id)).single;
      expect((edited.front, edited.back), ('New front', 'New back'));

      await repository.deleteFlashcard(card.id);
      expect(await repository.flashcards(notebook.id), isEmpty);
    });

    test('can be put back with when they are due', () async {
      final notebook = await notebookWith(db, 'Notes');
      final repository = study(FakeOpenAi());
      final card = await repository.addFlashcard(
        notebook.id,
        front: 'A',
        back: 'B',
      );
      final reviewed = await repository.review(card, ReviewRating.easy);
      await repository.deleteFlashcard(card.id);
      await repository.putBackFlashcard(reviewed);
      final back = (await repository.flashcards(notebook.id)).single;
      expect((back.id, back.front, back.back), (card.id, 'A', 'B'));
      expect(back.due, reviewed.due);
      expect(back.schedule, reviewed.schedule);
      expect(back.createdAt, card.createdAt);
    });

    test('come back later the better they were remembered', () async {
      final notebook = await notebookWith(db, 'Notes');
      final repository = study(FakeOpenAi());
      final card = await repository.addFlashcard(
        notebook.id,
        front: 'A',
        back: 'B',
      );

      final next = repository.nextReviews(card);
      expect(next[ReviewRating.again]!, lessThan(next[ReviewRating.good]!));
      expect(next[ReviewRating.good]!, lessThan(next[ReviewRating.easy]!));
      expect(
        next[ReviewRating.easy]!,
        greaterThanOrEqualTo(const Duration(days: 1)),
      );

      final reviewed = await repository.review(card, ReviewRating.easy);
      // When its button said.
      expect(reviewed.due.difference(now), next[ReviewRating.easy]);
      expect(reviewed.isNew, isFalse);
      expect(reviewed.isDue(now), isFalse);
      final kept = (await repository.flashcards(notebook.id)).single;
      expect(kept.due, reviewed.due);
      expect(
        (await NotebookRepository(
          db,
        ).watchNotebook(notebook.id).first)!.updatedAt,
        now,
      );
      expect(kept.schedule, isNotNull);

      // A day and more later, it's remembered from what was kept.
      now = reviewed.due.add(const Duration(hours: 1));
      expect(kept.isDue(now), isTrue);
      final again = await repository.review(kept, ReviewRating.good);
      expect(again.due.difference(now), greaterThan(const Duration(days: 1)));
    });

    test('of all notebooks come the longest due first, without those in '
        'Recently deleted', () async {
      final repository = study(FakeOpenAi());
      final notebooks = NotebookRepository(db);
      final biology = await notebooks.createNotebook('Biology');
      final physics = await notebooks.createNotebook('Physics');
      Future<Flashcard> add(String notebookId, String front) =>
          repository.addFlashcard(notebookId, front: front, back: 'So');
      final first = await add(biology.id, 'Cells?');
      now = now.add(const Duration(minutes: 1));
      await add(physics.id, 'Force?');
      now = now.add(const Duration(minutes: 1));
      await add(biology.id, 'Genes?');
      Future<List<String>> due([Duration within = Duration.zero]) async => [
        for (final card in await repository.dueFlashcards(within: within))
          card.front,
      ];
      expect(await due(), ['Cells?', 'Force?', 'Genes?']);
      expect(
        [for (final card in await repository.cardsDue()) card.notebook],
        ['Biology', 'Physics', 'Biology'],
      );

      // Forgotten, it's due again in a minute.
      await repository.review(first, ReviewRating.again);
      expect(await due(), ['Force?', 'Genes?']);
      expect(await due(const Duration(minutes: 2)), [
        'Force?',
        'Genes?',
        'Cells?',
      ]);
      expect(await repository.cardsDue(), hasLength(3));

      var changes = 0;
      final listening = repository.cardChanges.listen((_) => changes++);
      addTearDown(listening.cancel);
      await notebooks.moveToBin(biology.id);
      await pumpEventQueue();
      expect(changes, 1);
      expect(await due(), ['Force?']);
      final left = await repository.cardsDue();
      expect(left.single.notebookId, physics.id);
      expect(left.single.due, isNotNull);

      await notebooks.restoreFromBin(biology.id);
      await pumpEventQueue();
      expect(changes, 2);
      expect(await due(), ['Force?', 'Genes?']);

      // What's written in a notebook has nothing to do with it.
      await notebooks.renameNotebook(biology.id, 'Biology 2');
      await pumpEventQueue();
      expect(changes, 2);
    });
  });

  group('quizzes', () {
    Map<String, Object?> question(String text) => {
      'question': text,
      'right': 'Right',
      'wrong': ['Wrong 1', 'Wrong 2', 'Wrong 3'],
      'explanation': 'Because.',
    };

    test('are made from the notes, with the choices shuffled', () async {
      final notebook = await notebookWith(db, 'Mitochondria make ATP.');
      final made = await study(
        FakeOpenAi(
          (_) => chatAnswer({
            'questions': [
              for (var i = 0; i < 30; i++) question('Q$i'),
              {
                'question': 'Broken',
                'right': 'Only',
                'wrong': <String>[],
                'explanation': '',
              },
              {
                'question': 'No right answer',
                'wrong': ['A', 'B', 'C'],
              },
            ],
          }),
        ),
      ).makeQuiz(notebook.id);

      final questions = made.value.questions;
      expect(questions, hasLength(StudyRepository.quizLength));
      for (final question in questions) {
        expect(question.choices[question.answer], 'Right');
      }
      // Not all in the first place.
      expect(
        questions.map((question) => question.answer).toSet().length,
        greaterThan(1),
      );

      final kept = (await study(FakeOpenAi()).quiz(notebook.id))!;
      expect(kept.questions.first.question, 'Q0');
      expect(kept.lastScore, isNull);
    });

    test('can have up to 50 questions', () async {
      final notebook = await notebookWith(db, 'Mitochondria make ATP.');
      final openAi = FakeOpenAi(
        (_) => chatAnswer({
          'questions': [for (var i = 0; i < 60; i++) question('Q$i')],
        }),
      );
      final repository = study(openAi);

      final made = await repository.makeQuiz(notebook.id, count: 50);
      await repository.makeQuiz(notebook.id, count: 500);

      expect(made.value.questions, hasLength(50));
      // Too many are cut down from all along, keeping the first and last.
      expect(made.value.questions.first.question, 'Q0');
      expect(made.value.questions.last.question, 'Q59');
      for (final chat in openAi.chats) {
        final instructions = taskOf(chat);
        expect(
          instructions,
          contains('a multiple-choice quiz of 50 questions'),
        );
      }
      expect((await repository.quiz(notebook.id))!.questions, hasLength(50));
    });

    test('keep their last score, until a new quiz', () async {
      final notebook = await notebookWith(db, 'Notes');
      final repository = study(
        FakeOpenAi(
          (_) => chatAnswer({
            'questions': [question('Q')],
          }),
        ),
      );
      await repository.makeQuiz(notebook.id);

      await repository.setQuizScore(notebook.id, 1);
      expect((await repository.quiz(notebook.id))!.lastScore, 1);

      await repository.makeQuiz(notebook.id);
      expect((await repository.quiz(notebook.id))!.lastScore, isNull);
    });

    test('with no usable questions keep the quiz before', () async {
      final notebook = await notebookWith(db, 'Notes');
      await study(
        FakeOpenAi(
          (_) => chatAnswer({
            'questions': [question('Old')],
          }),
        ),
      ).makeQuiz(notebook.id);

      await expectLater(
        study(FakeOpenAi((_) => chatAnswer({'questions': <Object>[]})))
            .makeQuiz(notebook.id),
        throwsA(isA<AiException>()),
      );
      expect(
        (await study(FakeOpenAi()).quiz(notebook.id))!
            .questions
            .single
            .question,
        'Old',
      );
    });
  });
}
