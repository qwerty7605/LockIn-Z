import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/phone_voice.dart';
import 'package:lockin_z/ui/editor/view_models/editor_view_model.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:lockin_z/ui/reading/widgets/reading_bar.dart';
import 'package:lockin_z/ui/reading/widgets/voice_sheet.dart';
import 'package:provider/provider.dart';

import '../../helpers/ai.dart';
import '../../helpers/database.dart';
import '../../helpers/editor.dart';
import '../../helpers/handwriting.dart';
import '../../helpers/study.dart';
import '../../helpers/voice.dart';

void main() {
  testWidgetsWithDatabase('a notebook is read page by page when asked, and '
      'stops when closed', (tester, db) async {
    final notebook = await notebookWithPages(db, ['First page.', 'Second.']);
    final voice = FakeVoice();
    await pumpEditor(tester, db, notebook.id, voice: voice);
    expect(voice.said, isEmpty);
    expect(find.byType(ReadingBar), findsNothing);

    await pickInMenu(tester, 'Read aloud');
    expect(voice.said.single.text, 'First page.');
    expect(find.text('First page.'), findsOneWidget);

    voice.tell(VoiceEvent.done);
    await tester.pumpAndSettle();
    expect(voice.said.last.text, 'Second.');
    final editor = tester
        .element(find.byType(PageCanvas).first)
        .read<EditorViewModel>();
    expect(editor.currentPage, 1);

    await tester.tap(find.byTooltip('Pause'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Go on'), findsOneWidget);
    await tester.tap(find.byTooltip('Speed, voice and sleep timer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('1.5×'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Go on'));
    await tester.pumpAndSettle();
    expect(voice.said.last, (text: 'Second.', speed: 1.5, language: null));

    await tester.tap(find.byTooltip('Speed, voice and sleep timer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Sleep timer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('30 minutes'));
    await tester.pumpAndSettle();
    expect(find.text('Pauses in 30 min'), findsOneWidget);
    await tester.tap(find.byTooltip('Speed, voice and sleep timer'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Voice'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Filipino (PH)'));
    await tester.pumpAndSettle();
    expect(voice.said.last.language, 'fil-PH');

    await tester.tap(find.byTooltip('Stop reading'));
    await tester.pumpAndSettle();
    expect(find.byType(ReadingBar), findsNothing);
    expect(voice.isTaken, isFalse);
  });

  testWidgetsWithDatabase("handwriting that can't be read yet is asked about "
      'first', (tester, db) async {
    final notebook = await notebookWith(db, 'Typed.');
    await writeByHand(db, notebook.id);
    final reader = FakeHandwritingReader()..ready.clear();
    final voice = FakeVoice();
    await pumpEditor(
      tester,
      db,
      notebook.id,
      voice: voice,
      handwriting: reader,
    );

    await pickInMenu(tester, 'Read aloud');
    expect(find.text('Download a language first'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(ReadingBar), findsNothing);

    await pickInMenu(tester, 'Read aloud');
    await tester.tap(find.text('Leave them out'));
    await tester.pumpAndSettle();
    expect(voice.said.single.text, 'Typed.');
    await tester.tap(find.byTooltip('Stop reading'));
    await tester.pumpAndSettle();

    await pickInMenu(tester, 'Read aloud');
    reader.answers.add('By hand.');
    await tester.tap(find.text('Download'));
    await tester.pumpAndSettle();
    expect(voice.said.last.text, startsWith('Typed.'));
    voice.tell(VoiceEvent.done);
    await tester.pumpAndSettle();
    expect(voice.said.last.text, 'By hand.');
    await tester.tap(find.byTooltip('Stop reading'));
    await tester.pumpAndSettle();
  });

  testWidgetsWithDatabase('an empty notebook says there’s nothing to read', (
    tester,
    db,
  ) async {
    final notebook = await notebookWith(db, '…');
    final voice = FakeVoice();
    await pumpEditor(tester, db, notebook.id, voice: voice);
    await pickInMenu(tester, 'Read aloud');
    expect(find.textContaining('nothing here to read'), findsOneWidget);
    expect(find.byType(ReadingBar), findsNothing);
  });

  testWidgetsWithDatabase('a summary is read from its top', (tester, db) async {
    final notebook = await notebookWith(db, 'Mitochondria make ATP.');
    final voice = FakeVoice();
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
    await pumpStudy(tester, db, notebook.id, openAi: openAi, voice: voice);
    await tester.tap(find.text('Make summary'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Make it'));
    await tester.pumpAndSettle();
    expect(voice.said, isEmpty);

    await tester.ensureVisible(find.text('Read aloud'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Read aloud'));
    await tester.pumpAndSettle();
    voice.tell(VoiceEvent.done);
    await tester.pumpAndSettle();
    expect(
      [for (final one in voice.said) one.text],
      ['Energy', 'Mitochondria make ATP.'],
    );
    // Stop in the notification.
    voice.tell(VoiceEvent.stop);
    await tester.pumpAndSettle();
    expect(find.byType(ReadingBar), findsNothing);
    expect(find.text('Read aloud'), findsOneWidget);
  });

  testWidgetsWithDatabase('cards are read only once that’s turned on, until '
      'it’s off', (tester, db) async {
    final notebook = await notebookWith(db, 'Notes');
    final study = studyRepository(db, openAi: FakeOpenAi());
    await study.addFlashcard(notebook.id, front: 'Powerhouse?', back: 'It is');
    final voice = FakeVoice();
    await pumpStudy(
      tester,
      db,
      notebook.id,
      openAi: FakeOpenAi(),
      voice: voice,
    );
    await tester.tap(find.text('Flashcards'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();
    expect(voice.said, isEmpty);

    await tester.tap(find.byTooltip('Read cards aloud'));
    await tester.pumpAndSettle();
    // The answer isn't given away.
    expect(voice.said.map((one) => one.text), ['Powerhouse?']);
    await tester.tap(find.text('Show answer'));
    await tester.pumpAndSettle();
    expect(voice.said.last.text, 'It is');

    await tester.tap(find.byTooltip('Stop reading cards aloud'));
    await tester.pumpAndSettle();
    expect(voice.isTaken, isFalse);
    await tester.tap(find.text('Forgot'));
    await tester.pumpAndSettle();
    expect(voice.said, hasLength(2));
  });

  testWidgetsWithDatabase('a phone that can’t read aloud doesn’t offer it', (
    tester,
    db,
  ) async {
    final notebook = await notebookWith(db, 'Notes');
    final voice = FakeVoice()..isAvailable = false;
    await pumpEditor(tester, db, notebook.id, voice: voice);
    await tester.tap(find.byTooltip('More options'));
    await tester.pumpAndSettle();
    expect(find.text('Read aloud'), findsNothing);
  });

  test('voices have names people know', () {
    expect(voiceName('en-US'), 'English (US)');
    expect(voiceName('fil-PH'), 'Filipino (PH)');
    expect(voiceName('zh-Hant-TW'), 'Chinese (TW)');
    expect(voiceName('xx'), 'xx');
  });
}
