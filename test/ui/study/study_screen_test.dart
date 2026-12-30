import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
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
      expect(find.text('Read your handwriting'), findsOneWidget);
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
      expect(find.text('Read your handwriting'), findsNothing);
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
      expect(find.text('Read your handwriting'), findsNothing);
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
      expect(find.text('Read your handwriting'), findsOneWidget);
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
    // There's one summary, so there's no number to pick.
    expect(find.textContaining('How many'), findsNothing);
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
