import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/ai_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/ai_usage.dart';
import 'package:lockin_z/ui/ai/view_models/ai_usage_view_model.dart';
import 'package:lockin_z/ui/ai/widgets/ai_usage_screen.dart';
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
          create: (_) => AiUsageViewModel(aiRepository: ai),
          child: const AiUsageScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgetsWithDatabase('has no key to paste', (tester, db) async {
    await pumpScreen(
      tester,
      AiRepository(SettingsRepository(db), openAi: FakeOpenAi()),
    );

    expect(find.byType(TextField), findsNothing);
    expect(find.textContaining('ChatGPT (gpt-6-luna)'), findsOneWidget);
    expect(find.text('Nothing yet.'), findsOneWidget);
  });

  testWidgetsWithDatabase('says when this build has no AI', (tester, db) async {
    await pumpScreen(
      tester,
      AiRepository(SettingsRepository(db), openAi: FakeOpenAi.withoutServer()),
    );

    expect(
      find.text("Study tools aren't switched on in this copy of the app."),
      findsOneWidget,
    );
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
    final ai = AiRepository(settings, openAi: FakeOpenAi());
    await pumpScreen(tester, ai);

    expect(find.textContaining('Asked the AI 12 times since'), findsOneWidget);
    expect(
      find.text(
        'It read 50,000 tokens and wrote 10,000, counting its thinking.',
      ),
      findsOneWidget,
    );
    // 50,000 × $0.10 + 10,000 × $0.50 per million.
    expect(find.text('About \$0.0100 at gpt-6-luna prices.'), findsOneWidget);

    await tester.ensureVisible(find.text('Count from zero'));
    await tester.tap(find.text('Count from zero'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Count from zero'));
    await tester.pumpAndSettle();

    expect(find.text('Nothing yet.'), findsOneWidget);
    expect((await ai.usage()).requests, 0);
  });
}
