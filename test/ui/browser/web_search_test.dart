import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/web_images.dart';
import 'package:lockin_z/domain/models/search_engine.dart';
import 'package:lockin_z/ui/browser/web_page.dart';
import 'package:lockin_z/ui/browser/widgets/browser_screen.dart';
import 'package:lockin_z/ui/browser/widgets/browser_view.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:material_ui/material_ui.dart';

import '../../helpers/database.dart';
import '../../helpers/editor.dart';
import '../../helpers/files.dart';
import '../../helpers/images.dart';
import '../../helpers/web.dart';

const _tablet = Size(1280, 800);
const _webPage = ValueKey('web page');

/// Opens web search and searches for [typed].
Future<void> _search(WidgetTester tester, String typed) async {
  if (find.byType(TextField).evaluate().isEmpty) {
    await tester.tap(find.byTooltip('Web search'));
    await tester.pumpAndSettle();
  }
  await tester.enterText(find.byType(TextField), typed);
  await tester.testTextInput.receiveAction(TextInputAction.search);
  await tester.pumpAndSettle();
}

bool _addressFocused(WidgetTester tester) =>
    tester.widget<TextField>(find.byType(TextField)).focusNode!.hasFocus;

/// A picture the fake picture decoder can read, written into an address.
String _pictureAddress() =>
    'data:image/png;base64,${base64Encode(fakeImage(400, 300))}';

/// Keeps web pictures in a folder that goes after the test.
WebImages _webImages() {
  final temp = Directory.systemTemp.createTempSync('web_search_test');
  addTearDown(() => temp.deleteSync(recursive: true));
  return WebImages(
    newClient: () => MockClient((_) async => http.Response('', 404)),
    directory: () async => Directory('${temp.path}/web'),
  );
}

Future<List<PageTextRow>> _texts(AppDatabase db) =>
    db.select(db.pageTexts).get();

void main() {
  testWidgetsWithDatabase('opens beside the pages on tablets', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final pages = FakeWebPages();
    await pumpEditor(tester, db, notebook.id, size: _tablet, webPages: pages);

    await tester.tap(find.byTooltip('Web search'));
    await tester.pumpAndSettle();

    expect(find.text('Search the web'), findsOneWidget);
    expect(find.byType(PageCanvas), findsWidgets);
    expect(pages.made, isEmpty);
    // Ready to type a search, though the pages had the keys.
    expect(_addressFocused(tester), isTrue);

    await _search(tester, 'krebs cycle');

    expect(find.byKey(_webPage), findsOneWidget);
    expect(pages.last.opened, [SearchEngine.google.results('krebs cycle')]);
    expect(find.text('krebs cycle'), findsOneWidget);

    // The button that opened it closes it.
    await tester.tap(find.byTooltip('Close web search').first);
    await tester.pumpAndSettle();

    expect(find.byKey(_webPage), findsNothing);
    expect(find.byType(PageCanvas), findsWidgets);
  });

  testWidgetsWithDatabase('opens over the pages on phones, and stays where it '
      'was', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final pages = FakeWebPages();
    await pumpEditor(tester, db, notebook.id, webPages: pages);

    await tester.tap(find.byTooltip('Web search'));
    await tester.pumpAndSettle();

    expect(_addressFocused(tester), isTrue);

    await _search(tester, 'mitosis');

    expect(find.byType(BrowserScreen), findsOneWidget);
    expect(find.byType(PageCanvas), findsNothing);

    await tester.tap(find.byTooltip('Close web search'));
    await tester.pumpAndSettle();

    expect(find.byType(BrowserScreen), findsNothing);
    expect(find.byType(PageCanvas), findsWidgets);

    await tester.tap(find.byTooltip('Web search'));
    await tester.pumpAndSettle();

    expect(find.byKey(_webPage), findsOneWidget);
    expect(find.text('mitosis'), findsOneWidget);
    expect(pages.made, hasLength(1));
  });

  testWidgetsWithDatabase('Back goes back on the website first, on phones', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    await _search(tester, 'cell');
    await _search(tester, 'example.com');

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(BrowserScreen), findsOneWidget);
    expect(find.text('cell'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    expect(find.byType(BrowserScreen), findsNothing);
    expect(find.text('Biology'), findsOneWidget);
  });

  testWidgetsWithDatabase('puts selected text on the page', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final pages = FakeWebPages();
    await pumpEditor(tester, db, notebook.id, webPages: pages);
    await _search(tester, 'krebs cycle');

    expect(find.text('Add text to page'), findsNothing);

    pages.last
      ..selectedText = 'The Krebs cycle\nmakes ATP.'
      ..select(true);
    await tester.pump();
    await tester.tap(find.text('Add text to page'));
    await tester.pumpAndSettle();

    expect(find.text('Text added to page 1.'), findsOneWidget);
    expect(find.text('Add text to page'), findsNothing);
    expect((await _texts(db)).single.content, 'The Krebs cycle\nmakes ATP.');

    // Show goes back to the page.
    await tester.tap(find.text('Show'));
    await tester.pumpAndSettle();

    expect(find.byType(BrowserScreen), findsNothing);
  });

  testWidgetsWithDatabase('offers a held picture, and puts it on the page', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final pages = FakeWebPages();
    await pumpEditor(
      tester,
      db,
      notebook.id,
      webPages: pages,
      webImages: _webImages(),
    );
    await _search(tester, 'cell');

    // A page can't offer pictures by itself.
    pages.last.hold(_pictureAddress());
    await tester.pumpAndSettle();

    expect(find.text('Add this picture to your page?'), findsNothing);

    final finger = await tester.startGesture(
      tester.getCenter(find.byKey(_webPage)),
    );
    await tester.pump(const Duration(milliseconds: 400));
    pages.last.hold(_pictureAddress(), name: 'A cell');
    await readFiles(tester);
    await finger.up();
    // The picture loads first, which takes longer on slow computers.
    await readFilesUntil(
      tester,
      () async =>
          find.text('Add this picture to your page?').evaluate().isNotEmpty,
    );
    await settleWithFiles(tester);

    expect(find.text('Add this picture to your page?'), findsOneWidget);

    await tester.tap(find.text('Add to page'));
    await readFilesUntil(
      tester,
      () async => (await db.select(db.pageImages).get()).isNotEmpty,
    );
    await settleWithFiles(tester);

    expect(await db.select(db.pageImages).get(), hasLength(1));
    expect(find.text('Picture added to page 1.'), findsOneWidget);

    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();

    expect(find.text('Picture added to page 1.'), findsNothing);
  });

  testWidgetsWithDatabase('a held picture dragged onto the page goes there, on '
      'tablets', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final pages = FakeWebPages();
    await pumpEditor(
      tester,
      db,
      notebook.id,
      size: _tablet,
      webPages: pages,
      webImages: _webImages(),
    );
    await _search(tester, 'cell');
    final page = tester.getTopLeft(find.byType(PageCanvas).first);

    final finger = await tester.startGesture(
      tester.getCenter(find.byKey(_webPage)),
    );
    await tester.pump(const Duration(milliseconds: 400));
    pages.last.hold(_pictureAddress());
    await readFiles(tester);
    await finger.moveBy(const Offset(-100, 0));
    await tester.pump();

    expect(find.text('Drag onto your page'), findsOneWidget);

    await finger.moveTo(page + const Offset(200, 200));
    await tester.pump();

    expect(find.text('Drop on a page'), findsOneWidget);

    await finger.up();
    await readFilesUntil(
      tester,
      () async => (await db.select(db.pageImages).get()).isNotEmpty,
    );
    await tester.pumpAndSettle();

    expect(find.text('Drop on a page'), findsNothing);
    expect(await db.select(db.pageImages).get(), hasLength(1));
  });

  testWidgetsWithDatabase("says why links don't open", (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final pages = FakeWebPages();
    await pumpEditor(tester, db, notebook.id, webPages: pages);
    await _search(tester, 'cell notes');

    String? copied;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied = (call.arguments as Map<Object?, Object?>)['text'] as String?;
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    final pdf = Uri.parse('https://example.org/cells.pdf');
    pages.last.listener.mayOpen(pdf);
    await tester.pumpAndSettle();

    expect(
      find.textContaining("Web search can't open PDF files."),
      findsOneWidget,
    );

    // It goes, not to hide the page.
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();

    expect(
      find.textContaining("Web search can't open PDF files."),
      findsNothing,
    );

    pages.last.listener.mayOpen(pdf);
    await tester.pumpAndSettle();

    await tester.tap(find.text('Copy link'));
    await tester.pumpAndSettle();

    expect(find.text('Link copied.'), findsOneWidget);
    expect(copied, pdf.toString());
  });

  testWidgetsWithDatabase('says why a page could not be shown', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final pages = FakeWebPages();
    await pumpEditor(tester, db, notebook.id, webPages: pages);
    await _search(tester, 'khanacademy.org');

    final url = Uri.parse('https://khanacademy.org');
    pages.last.fail(url, WebPageProblem.offline);
    await tester.pump();

    expect(find.text("You're offline"), findsOneWidget);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text("You're offline"), findsNothing);
    expect(pages.last.opened.last, url);
  });

  testWidgetsWithDatabase('the address shows its start, which says the '
      'website', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    const long = 'en.wikipedia.org/wiki/Mitochondrion_and_the_other_organelles';

    await _search(tester, long);

    final scroll = tester.state<ScrollableState>(
      find.descendant(
        of: find.byType(TextField),
        matching: find.byType(Scrollable),
      ),
    );
    expect(scroll.position.maxScrollExtent, greaterThan(0));
    expect(scroll.position.pixels, 0);
  });

  testWidgetsWithDatabase('the line between the pages and web search '
      'follows the finger, on tablets', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: _tablet);
    await tester.tap(find.byTooltip('Web search'));
    await tester.pumpAndSettle();
    double width() => tester.getSize(find.byType(BrowserView)).width;
    final before = width();

    // A finger moves more often than the screen is drawn.
    final finger = await tester.startGesture(
      tester.getCenter(
        find.byWidgetPredicate(
          (widget) =>
              widget is Semantics &&
              widget.properties.label == 'Drag to resize web search',
        ),
      ),
    );
    for (var move = 0; move < 5; move++) {
      await finger.moveBy(const Offset(-30, 0));
    }
    await finger.up();
    await tester.pumpAndSettle();

    expect(width() - before, closeTo(150, 1));
  });

  testWidgetsWithDatabase('searches with the website picked', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final pages = FakeWebPages();
    await pumpEditor(tester, db, notebook.id, size: _tablet, webPages: pages);
    await tester.tap(find.byTooltip('Web search'));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Searching with Google'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('DuckDuckGo'));
    await tester.pumpAndSettle();

    expect(find.text('Searching with DuckDuckGo'), findsOneWidget);
    expect(
      await SettingsRepository(db).searchEngine(),
      SearchEngine.duckDuckGo,
    );

    await _search(tester, 'osmosis');

    expect(pages.last.opened, [SearchEngine.duckDuckGo.results('osmosis')]);
  });

  testWidgetsWithDatabase("keys typed in the address box don't change the "
      'page', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id, size: _tablet);
    await tester.dragFrom(
      tester.getTopLeft(find.byType(PageCanvas).first) + const Offset(150, 150),
      const Offset(80, 40),
    );
    await tester.pumpAndSettle();
    expect(await db.select(db.strokes).get(), hasLength(1));
    await tester.tap(find.byTooltip('Web search'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'atp');

    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(await db.select(db.strokes).get(), hasLength(1));

    // Back on the notes, they do.
    await tester.tap(find.text('Biology'));
    await tester.pumpAndSettle();
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyZ);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();

    expect(await db.select(db.strokes).get(), isEmpty);
  });
}
