import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/ai_repository.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/study_repository.dart';

import '../../helpers/ai.dart';
import '../../helpers/study.dart';

void main() {
  late AppDatabase db;
  late MemoryKeyStore keys;
  var now = DateTime.utc(2026, 12, 19, 9);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    keys = MemoryKeyStore('sk-test');
  });
  tearDown(() => db.close());

  StudyRepository study(FakeOpenAi openAi) =>
      studyRepository(db, openAi: openAi, keys: keys, clock: () => now);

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
      final messages = chat['messages'] as List;
      expect((messages[0] as Map)['content'], contains('Summarize'));
      expect((messages[1] as Map)['content'], 'Page 1\nMitochondria make ATP.');
      final format = chat['response_format'] as Map;
      expect((format['json_schema'] as Map)['strict'], isTrue);

      final kept = (await study(openAi).summary(notebook.id))!;
      expect(kept.sections.single.heading, 'Cells');
      expect(kept.sections.single.points, ['Mitochondria make ATP.']);
      expect(kept.createdAt, now);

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
}
