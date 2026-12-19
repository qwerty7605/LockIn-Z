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

    expect(find.text('Energy'), findsOneWidget);
    expect(find.text('Cells use ATP.'), findsOneWidget);
    // 1,000 × $0.15 + 200 × $0.60 per million.
    expect(find.text('Used 1,200 tokens, about \$0.0003.'), findsOneWidget);
    expect(find.text('Make again'), findsOneWidget);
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

    expect(find.textContaining('run out of OpenAI credit'), findsOneWidget);
    expect(find.text('Make summary'), findsOneWidget);
  });
}
