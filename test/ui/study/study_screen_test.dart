import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/notebook_text_repository.dart';
import 'package:lockin_z/data/services/screen_awake.dart';
import 'package:lockin_z/domain/models/notebook_text.dart';
import 'package:lockin_z/ui/study/widgets/study_messages.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/ai.dart';
import '../../helpers/database.dart';
import '../../helpers/handwriting.dart';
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

    expect(find.text('Study guide: Biology'), findsOneWidget);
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

  for (final showsCosts in [false, true]) {
    testWidgetsWithDatabase('makes a summary, and says what it cost '
        '${showsCosts ? "in the developer's own copy" : 'nobody else'}', (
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
      await pumpStudy(
        tester,
        db,
        notebook.id,
        openAi: openAi,
        showsCosts: showsCosts,
      );

      await tester.tap(find.text('Make summary'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Make it'));
      await tester.pumpAndSettle();

      expect(find.text('Energy'), findsOneWidget);
      expect(find.text('Cells use ATP.'), findsOneWidget);
      expect(find.text('Make again'), findsOneWidget);
      if (showsCosts) {
        // 1,000 × $0.10 + 200 × $0.50 per million.
        expect(
          find.text('Only you see this: used 1,200 tokens, about \$0.0002.'),
          findsOneWidget,
        );
      } else {
        // The summary shows it worked, so there's nothing to tell.
        expect(find.byType(SnackBar), findsNothing);
      }
    });
  }

  group("handwriting that can't be read yet", () {
    late FakeHandwritingReader reader;

    FakeOpenAi openAi() => FakeOpenAi(
      (_) => chatAnswer({
        'sections': [
          {
            'heading': 'Energy',
            'points': ['Mitochondria make ATP.'],
          },
        ],
      }),
    );

    setUp(() => reader = FakeHandwritingReader()..ready.clear());

    Future<void> make(WidgetTester tester) async {
      await tester.tap(find.text('Make summary'));
      await tester.pumpAndSettle();
    }

    testWidgetsWithDatabase('is asked about before the AI is used, and then '
        'read', (tester, db) async {
      final notebook = await notebookWith(db, 'Mitochondria make ATP.');
      await writeByHand(db, notebook.id);
      final ai = openAi();
      await pumpStudy(tester, db, notebook.id, openAi: ai, handwriting: reader);

      // Closing the question makes nothing.
      await make(tester);
      expect(find.text('Download a language first'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Make it'), findsNothing);
      expect(ai.chats, isEmpty);

      await make(tester);
      reader.answers.add('ATP is energy');
      await tester.tap(find.text('Download'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Make it'));
      await tester.pumpAndSettle();
      expect(notesOf(ai.chats.single), contains('ATP is energy'));
      expect(find.byType(SnackBar), findsNothing);
    });

    testWidgetsWithDatabase('is looked for before a button is tapped, as the '
        "phone's first answer takes a while", (tester, db) async {
      final notebook = await notebookWith(db, 'Mitochondria make ATP.');
      await writeByHand(db, notebook.id);

      await pumpStudy(
        tester,
        db,
        notebook.id,
        openAi: openAi(),
        handwriting: reader,
      );

      expect(reader.asked, 1);
      expect(find.text('Download a language first'), findsNothing);
    });

    testWidgetsWithDatabase('can be left out, and is not asked about again', (
      tester,
      db,
    ) async {
      final notebook = await notebookWith(db, 'Mitochondria make ATP.');
      await writeByHand(db, notebook.id);
      final ai = openAi();
      await pumpStudy(tester, db, notebook.id, openAi: ai, handwriting: reader);
      await make(tester);
      await tester.tap(find.text('Leave them out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Make it'));
      await tester.pumpAndSettle();
      expect(ai.chats, hasLength(1));
      // They know.
      expect(find.byType(SnackBar), findsNothing);

      await tester.tap(find.text('Make again'));
      await tester.pumpAndSettle();
      expect(find.text('Download a language first'), findsNothing);
      expect(find.text('Make it'), findsOneWidget);
    });

    testWidgetsWithDatabase('is asked about again when there is nothing else', (
      tester,
      db,
    ) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await writeByHand(db, notebook.id);
      final ai = openAi();
      await pumpStudy(tester, db, notebook.id, openAi: ai, handwriting: reader);
      await make(tester);
      await tester.tap(find.text('Leave them out'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Make it'));
      await tester.pumpAndSettle();
      expect(ai.chats, isEmpty);
      expect(find.textContaining('Without the handwriting'), findsOneWidget);

      await make(tester);
      expect(find.text('Download a language first'), findsOneWidget);
    });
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
    // There's one summary, so there's no number to pick, and one page.
    expect(find.textContaining('How many'), findsNothing);
    expect(find.text('From page'), findsNothing);
    // Nobody has a plan it could use some of.
    expect(find.textContaining('Making this uses'), findsNothing);
    expect(
      find.text("Your notes' words are sent to OpenAI for this."),
      findsOneWidget,
    );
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
    expect(
      find.text('The new summary takes the place of the one you have.'),
      findsOneWidget,
    );
  });

  group('from one page to another', () {
    final from = find.widgetWithText(TextField, 'From page');
    final to = find.widgetWithText(TextField, 'To page');

    String typedIn(WidgetTester tester, Finder field) =>
        tester.widget<TextField>(field).controller!.text;

    bool canMake(WidgetTester tester) => tester
        .widget<ButtonStyleButton>(
          find.ancestor(
            of: find.text('Make it'),
            matching: find.bySubtype<ButtonStyleButton>(),
          ),
        )
        .enabled;

    Future<void> type(WidgetTester tester, Finder field, String page) async {
      await tester.enterText(field, page);
      await tester.pumpAndSettle();
    }

    FakeOpenAi openAi() => FakeOpenAi(
      (_) => chatAnswer({
        'sections': [
          {
            'heading': 'Energy',
            'points': ['Mitochondria make ATP.'],
          },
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

    testWidgetsWithDatabase('sends the AI only those, and remembers them', (
      tester,
      db,
    ) async {
      final notebook = await notebookWithPages(db, [
        'Cells',
        'Osmosis',
        'Diffusion',
        'Enzymes',
      ]);
      final ai = openAi();
      await pumpStudy(tester, db, notebook.id, openAi: ai);

      await tester.tap(find.text('Make summary'));
      await tester.pumpAndSettle();
      // All of them, unless the student says so.
      expect((typedIn(tester, from), typedIn(tester, to)), ('1', '4'));
      expect(find.text('This notebook has 4 pages.'), findsOneWidget);
      expect(
        find.text(
          'It covers all of these pages, unless you say what to focus on.',
        ),
        findsOneWidget,
      );
      expect(
        find.text("Your notes' words are sent to OpenAI for this."),
        findsOneWidget,
      );
      await type(tester, from, '2');
      await type(tester, to, '3');
      expect(
        find.text('The words on these pages are sent to OpenAI for this.'),
        findsOneWidget,
      );
      await tester.tap(find.text('Make it'));
      await tester.pumpAndSettle();
      expect(notesOf(ai.chats.single), 'Page 2\nOsmosis\n\nPage 3\nDiffusion');

      // A quiz is most likely about the same pages.
      await tester.tap(find.widgetWithText(Tab, 'Quiz'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Make quiz'));
      await tester.pumpAndSettle();
      expect((typedIn(tester, from), typedIn(tester, to)), ('2', '3'));
      await type(tester, from, '1');
      await type(tester, to, '4');
      await tester.tap(find.text('Make it'));
      await tester.pumpAndSettle();
      expect(notesOf(ai.chats.last), startsWith('Page 1\nCells'));
      expect(notesOf(ai.chats.last), endsWith('Page 4\nEnzymes'));
    });

    testWidgetsWithDatabase("can't be pages there aren't", (tester, db) async {
      final notebook = await notebookWithPages(db, [
        for (var page = 0; page < 12; page++) 'Cells $page',
      ]);
      final ai = openAi();
      await pumpStudy(tester, db, notebook.id, openAi: ai);
      await tester.tap(find.text('Make summary'));
      await tester.pumpAndSettle();
      final button = tester.getRect(find.text('Make it'));

      for (final (first, last, problem) in [
        ('', '12', 'Type page numbers from 1 to 12.'),
        ('0', '12', 'Type page numbers from 1 to 12.'),
        ('3', '13', 'Type page numbers from 1 to 12.'),
        ('9', '4', 'Page 9 comes after page 4.'),
      ]) {
        await type(tester, from, first);
        await type(tester, to, last);
        expect(find.text(problem), findsOneWidget, reason: '$first to $last');
        expect(canMake(tester), isFalse, reason: '$first to $last');
        // And nothing moves.
        expect(tester.getRect(find.text('Make it')), button);
      }

      // Only digits get in, and no more of them than there are.
      await type(tester, from, '-1a');
      expect(typedIn(tester, from), '1');
      await type(tester, to, '1234');
      expect(typedIn(tester, to), '12');
      expect(canMake(tester), isTrue);
      // One page is fine too.
      await type(tester, from, '12');
      expect(canMake(tester), isTrue);
      expect(ai.requests, isEmpty);
    });

    testWidgetsWithDatabase('says before when it is more than the AI reads', (
      tester,
      db,
    ) async {
      const longest = NotebookTextRepository.maxLength;
      final notebook = await notebookWithPages(db, [
        'a' * (longest - 100),
        'b' * 1000,
        'Osmosis',
      ]);
      final ai = openAi();
      await pumpStudy(tester, db, notebook.id, openAi: ai);
      await tester.tap(find.text('Make summary'));
      await tester.pumpAndSettle();
      const warning =
          "That's more than the AI reads at once: it would stop at about "
          'page 2. Choose fewer pages.';
      expect(find.text(warning), findsOneWidget);

      // It can be made all the same, and says where it stopped.
      await tester.tap(find.text('Make it'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'That was more than the AI reads at once, so it stopped at page 2. '
          'What comes after that was left out.',
        ),
        findsOneWidget,
      );
      expect(notesOf(ai.chats.single), isNot(contains('Osmosis')));

      await tester.tap(find.text('Make again'));
      await tester.pumpAndSettle();
      await type(tester, from, '2');
      expect(find.text(warning), findsNothing);
      await tester.tap(find.text('Make it'));
      await tester.pumpAndSettle();
      expect(notesOf(ai.chats.last), endsWith('Page 3\nOsmosis'));
    });

    testWidgetsWithDatabase('says when those have no words', (
      tester,
      db,
    ) async {
      final notebook = await notebookWithPages(db, ['Cells', ' ']);
      final ai = openAi();
      await pumpStudy(tester, db, notebook.id, openAi: ai);
      await tester.tap(find.text('Make summary'));
      await tester.pumpAndSettle();
      await type(tester, from, '2');
      await tester.tap(find.text('Make it'));
      await tester.pumpAndSettle();
      expect(
        find.text('These pages have no words to study. Choose other pages.'),
        findsOneWidget,
      );
      expect(ai.requests, isEmpty);
    });

    testWidgetsWithDatabase('tells that a book may have other numbers', (
      tester,
      db,
    ) async {
      final scan = FakeScannedPdf(db, [
        ['Osmosis moves water.'],
        ['Diffusion moves the rest.'],
      ]);
      final notebook = await scan.import();
      await pumpStudy(
        tester,
        db,
        notebook.id,
        openAi: openAi(),
        scannedPdf: scan,
      );
      await tester.tap(find.text('Make summary'));
      await tester.pumpAndSettle();
      expect(
        find.text(
          'This notebook has 2 pages. '
          "A book's printed page numbers can differ.",
        ),
        findsOneWidget,
      );
    });
  });

  testWidgetsWithDatabase('says when there are only pictures without words', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Cats');
    final (photos, _) = await placePhoto(db, notebook.id, const []);
    final openAi = FakeOpenAi();
    await pumpStudy(
      tester,
      db,
      notebook.id,
      openAi: openAi,
      pictureWords: photos,
    );

    await tester.tap(find.text('Make summary'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Make it'));
    await tester.pumpAndSettle();

    expect(find.textContaining('No words could be read'), findsOneWidget);
    expect(openAi.requests, isEmpty);
  });

  group('a scanned PDF', () {
    /// What reading each page waits for.
    late List<Completer<void>> readings;

    Future<FakeOpenAi> startReading(
      WidgetTester tester,
      AppDatabase db,
      FakeScannedPdf scan,
    ) async {
      final notebook = await scan.import();
      readings = [Completer(), Completer()];
      scan.scanner.wait = readings.first.future;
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
      await pumpStudy(
        tester,
        db,
        notebook.id,
        openAi: openAi,
        scannedPdf: scan,
      );
      await tester.tap(find.text('Make summary'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Make it'));
      await tester.pumpAndSettle();
      return openAi;
    }

    testWidgetsWithDatabase('is read page by page first', (tester, db) async {
      final scan = FakeScannedPdf(db, [
        ['Osmosis moves water.'],
        ['Diffusion moves the rest.'],
      ]);
      final openAi = await startReading(tester, db, scan);

      double done() => tester
          .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
          .value!;

      expect(find.text('Reading scanned pages: page 1 of 2'), findsOneWidget);
      expect(find.textContaining('Your phone reads each page'), findsOneWidget);
      expect(done(), 0);

      scan.scanner.wait = readings.last.future;
      readings.first.complete();
      await tester.pumpAndSettle();
      expect(find.text('Reading scanned pages: page 2 of 2'), findsOneWidget);
      expect(done(), 0.5);
      expect(openAi.requests, isEmpty);

      readings.last.complete();
      await tester.pumpAndSettle();
      expect(find.text('Osmosis'), findsOneWidget);
      expect(find.textContaining('Reading scanned pages'), findsNothing);
      expect(
        notesOf(openAi.chats.single),
        'Page 1\nOsmosis moves water.\n\nPage 2\nDiffusion moves the rest.',
      );
    });

    testWidgetsWithDatabase('is read no further once the user leaves', (
      tester,
      db,
    ) async {
      final scan = FakeScannedPdf(db, [
        ['Osmosis moves water.'],
        ['Diffusion moves the rest.'],
      ]);
      final openAi = await startReading(tester, db, scan);

      await tester.pumpWidget(const SizedBox());
      readings.first.complete();
      await tester.pumpAndSettle();

      expect(scan.scanner.scanned, hasLength(1));
      expect(scan.reader.opened.single.closed, isTrue);
      expect(openAi.requests, isEmpty);
      // What was read is kept for next time.
      final kept = await db.select(db.pdfScanWords).getSingle();
      expect(kept.words, 'Osmosis moves water.');
    });

    testWidgets('keeps the screen on only while its pages are read', (
      tester,
    ) async {
      final screen = _FakeScreenAwake();
      Future<void> show(ScanProgress? progress) => tester.pumpWidget(
        MaterialApp(
          home: Making('Writing…', scanProgress: progress, screenAwake: screen),
        ),
      );

      await show(null);
      expect(screen.asked, isEmpty);
      await show((page: 1, pages: 2));
      await show((page: 2, pages: 2));
      expect(screen.asked, [true]);
      await show(null);
      expect(screen.asked, [true, false]);

      // The same if the user leaves in between.
      await show((page: 1, pages: 2));
      await tester.pumpWidget(const SizedBox());
      expect(screen.asked, [true, false, true, false]);
    });
  });

  for (final (who, showsCosts, says) in [
    ('users', false, "Study guides aren't working right now. Try again later."),
    (
      'the developer, with what is behind it',
      true,
      "Study guides aren't working right now. Try again later.\n"
          'Only you see this: the OpenAI credit has run out.',
    ),
  ]) {
    testWidgetsWithDatabase('tells $who that nothing was made', (
      tester,
      db,
    ) async {
      final notebook = await notebookWith(db, 'Notes');
      await pumpStudy(
        tester,
        db,
        notebook.id,
        openAi: FakeOpenAi((_) => openAiError(429, code: 'insufficient_quota')),
        showsCosts: showsCosts,
      );

      await tester.tap(find.text('Make summary'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Make it'));
      await tester.pumpAndSettle();

      expect(find.text(says), findsOneWidget);
      expect(find.text('Make summary'), findsOneWidget);
    });
  }
}

/// Keeps what it's asked, in order.
class _FakeScreenAwake implements ScreenAwake {
  final asked = <bool>[];

  @override
  Future<void> keepOn(bool on) async => asked.add(on);
}
