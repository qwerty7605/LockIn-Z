import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/ai_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/ai_usage.dart';
import 'package:lockin_z/ui/ai/view_models/ai_settings_view_model.dart';
import 'package:lockin_z/ui/ai/widgets/ai_settings_screen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/ai.dart';
import '../../helpers/database.dart';

void main() {
  Future<void> pumpScreen(WidgetTester tester, AiRepository ai) async {
    tester.view
      ..physicalSize = const Size(412, 1400)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(
        home: ChangeNotifierProvider(
          create: (_) => AiSettingsViewModel(aiRepository: ai),
          child: const AiSettingsScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgetsWithDatabase('saves a key OpenAI accepts, and says when it '
      "doesn't", (tester, db) async {
    final keys = MemoryKeyStore();
    var accept = false;
    final ai = AiRepository(
      SettingsRepository(db),
      keyStore: keys,
      openAi: FakeOpenAi((_) => accept ? modelsList() : openAiError(401)),
    );
    await pumpScreen(tester, ai);

    await tester.enterText(find.byType(TextField).first, 'sk-wrong');
    await tester.tap(find.text('Save key'));
    await tester.pumpAndSettle();

    expect(find.textContaining("OpenAI didn't accept the key"), findsOneWidget);
    expect(keys.key, isNull);

    accept = true;
    await tester.enterText(find.byType(TextField).first, 'sk-proj-right9876');
    await tester.tap(find.text('Save key'));
    await tester.pumpAndSettle();

    expect(keys.key, 'sk-proj-right9876');
    expect(find.text('Key saved'), findsOneWidget);
    expect(find.textContaining('Ends in 9876'), findsOneWidget);

    await tester.tap(find.text('Remove'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Remove').last);
    await tester.pumpAndSettle();

    expect(keys.key, isNull);
    expect(find.text('Save key'), findsOneWidget);
  });

  testWidgetsWithDatabase('shows what has been used and about what it cost', (
    tester,
    db,
  ) async {
    final settings = SettingsRepository(db);
    await settings.setAiUsage(
      AiUsage(
        requests: 12,
        tokens: const AiTokens(input: 50000, output: 10000),
        since: DateTime.utc(2026, 12, 19),
      ),
    );
    final ai = AiRepository(
      settings,
      keyStore: MemoryKeyStore(),
      openAi: FakeOpenAi(),
    );
    await pumpScreen(tester, ai);

    expect(find.textContaining('Asked the AI 12 times since'), findsOneWidget);
    expect(
      find.text('It read 50,000 tokens and wrote 10,000.'),
      findsOneWidget,
    );
    // 50,000 × $0.15 + 10,000 × $0.60 per million.
    expect(find.text('About \$0.0135 at gpt-4o-mini prices.'), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, 'my-own-model');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();

    expect(await ai.model(), 'my-own-model');
    expect(
      find.text("The app doesn't know what my-own-model costs."),
      findsOneWidget,
    );

    await tester.ensureVisible(find.text('Count from zero'));
    await tester.tap(find.text('Count from zero'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Count from zero'));
    await tester.pumpAndSettle();

    expect(find.text('Nothing yet.'), findsOneWidget);
    expect((await ai.usage()).requests, 0);
  });
}
