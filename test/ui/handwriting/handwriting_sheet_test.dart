import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/handwriting_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/text_preferences.dart';
import 'package:lockin_z/ui/handwriting/widgets/handwriting_sheet.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../helpers/database.dart';
import '../../helpers/handwriting.dart';

/// Downloads once [finish] is done.
class _SlowReader extends FakeHandwritingReader {
  final finish = Completer<void>();

  @override
  Future<void> download(String language) async {
    await finish.future;
    return super.download(language);
  }
}

void main() {
  /// What the sheet was closed with, once it is.
  var isClosed = false;
  bool? answer;

  Future<void> open(
    WidgetTester tester,
    AppDatabase db,
    FakeHandwritingReader reader, {
    String? without,
  }) async {
    isClosed = false;
    answer = null;
    tester.view
      ..physicalSize = const Size(360, 780)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider(create: (_) => HandwritingRepository(reader: reader)),
          Provider(create: (_) => SettingsRepository(db)),
        ],
        child: MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () async {
                  answer = await showHandwritingSheet(
                    context,
                    why: 'To search what you wrote by hand,',
                    without: without,
                  );
                  isClosed = true;
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Download a language first'), findsOneWidget);
  }

  Future<String> language(AppDatabase db) async =>
      (await SettingsRepository(db).textPreferences()).language;

  testWidgetsWithDatabase('downloads the language, and then it can be read', (
    tester,
    db,
  ) async {
    final reader = _SlowReader()..ready.clear();
    await open(tester, db, reader);
    expect(find.textContaining('about 20 MB'), findsOneWidget);
    final button = tester.getRect(
      find.widgetWithText(FilledButton, 'Download'),
    );

    await tester.tap(find.text('Download'));
    await tester.pump();
    expect(find.text('Downloading English…'), findsOneWidget);
    // It can't be pressed twice, and nothing else can be picked.
    expect(
      tester
          .widget<FilledButton>(find.widgetWithText(FilledButton, 'Download'))
          .onPressed,
      isNull,
    );
    expect(
      tester.getSize(find.widgetWithText(FilledButton, 'Download')),
      button.size,
    );
    expect(isClosed, isFalse);

    reader.finish.complete();
    await tester.pumpAndSettle();
    expect((isClosed, answer), (true, true));
    expect(reader.ready, {'en'});
    expect(await language(db), 'en');
  });

  testWidgetsWithDatabase('says when it does not work, to try again', (
    tester,
    db,
  ) async {
    final reader = FakeHandwritingReader()
      ..ready.clear()
      ..error = Exception('No internet');
    await open(tester, db, reader);
    await tester.tap(find.text('Download'));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isException);
    expect(find.textContaining("Couldn't download English"), findsOneWidget);
    expect(isClosed, isFalse);

    await tester.tap(find.text('Download'));
    await tester.pumpAndSettle();
    expect((isClosed, answer), (true, true));
  });

  testWidgetsWithDatabase('keeps the language picked, once it is there', (
    tester,
    db,
  ) async {
    final settings = SettingsRepository(db);
    await settings.setTextPreferences(
      const TextPreferences(font: 'patrick', auto: true),
    );
    final reader = FakeHandwritingReader()
      ..ready.clear()
      ..ready.add('de');
    await open(tester, db, reader);
    Future<void> pick(String name) async {
      await tester.tap(find.text('I write in'));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        find.text(name).last,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.tap(find.text(name).last);
      await tester.pumpAndSettle();
    }

    await pick('French');
    expect(find.text('Download'), findsOneWidget);
    // Nothing is kept yet.
    expect(await language(db), 'en');
    // This one is on the phone already.
    await pick('German');
    await tester.tap(find.text('Use German'));
    await tester.pumpAndSettle();
    expect((isClosed, answer), (true, true));
    final text = await settings.textPreferences();
    expect((text.language, text.font, text.auto), ('de', 'patrick', true));
  });

  testWidgetsWithDatabase('can be closed, or left without', (tester, db) async {
    final reader = FakeHandwritingReader()..ready.clear();
    await open(tester, db, reader);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect((isClosed, answer), (true, null));

    await open(tester, db, reader, without: 'Leave them out');
    expect(find.text('Cancel'), findsNothing);
    await tester.tap(find.text('Leave them out'));
    await tester.pumpAndSettle();
    expect((isClosed, answer), (true, false));

    await open(tester, db, reader, without: 'Leave them out');
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect((isClosed, answer), (true, null));
    expect(reader.ready, isEmpty);
  });
}
