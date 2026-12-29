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
import 'package:lockin_z/ui/core/floating_window.dart';
import 'package:lockin_z/ui/editor/widgets/page_canvas.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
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

  group('floating over the page,', () {
    final window = find.byType(FloatingWindow);
    final float = find.byTooltip('Float over the page');

    Future<void> tap(WidgetTester tester, Finder what) async {
      await tester.tap(what);
      await tester.pumpAndSettle();
    }

    testWidgetsWithDatabase('it stays in view of the page, on phones', (
      tester,
      db,
    ) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      final pages = FakeWebPages();
      await pumpEditor(tester, db, notebook.id, webPages: pages);
      await _search(tester, 'mitosis');
      expect(find.byType(BrowserScreen), findsOneWidget);

      await tap(tester, float);
      expect(find.byType(BrowserScreen), findsNothing);
      expect(window, findsOneWidget);
      expect(find.byType(PageCanvas), findsWidgets);
      // The same website, still there.
      expect(find.byKey(_webPage), findsOneWidget);
      expect(find.text('mitosis'), findsOneWidget);
      expect(pages.made, hasLength(1));
      // The room is for the address.
      expect(find.byIcon(LucideIcons.search), findsNothing);

      // It opens and closes with the button above, and floats from now on.
      await tap(tester, find.byTooltip('Close web search').first);
      expect(window, findsNothing);
      await tap(tester, find.byTooltip('Web search'));
      expect(window, findsOneWidget);
      expect(await SettingsRepository(db).webSearchFloats(), isTrue);

      await tap(tester, find.byTooltip('Fill the screen'));
      expect(window, findsNothing);
      expect(find.byType(BrowserScreen), findsOneWidget);
      expect(find.byKey(_webPage), findsOneWidget);
      await tap(tester, find.byTooltip('Close web search'));
      await tap(tester, find.byTooltip('Web search'));
      expect(find.byType(BrowserScreen), findsOneWidget);
      expect(await SettingsRepository(db).webSearchFloats(), isFalse);
    });

    testWidgetsWithDatabase('it can go back beside the pages, on tablets', (
      tester,
      db,
    ) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await pumpEditor(tester, db, notebook.id, size: _tablet);
      await _search(tester, 'mitosis');
      final beside = tester.getSize(find.byKey(_webPage));
      await tap(tester, float);
      expect(window, findsOneWidget);
      expect(
        tester.getSize(find.byKey(_webPage)).height,
        lessThan(beside.height),
      );
      await tap(tester, find.byTooltip('Put it beside the page'));
      expect(window, findsNothing);
      expect(tester.getSize(find.byKey(_webPage)), beside);
      await tap(tester, find.byTooltip('Close web search').last);
      expect(find.byKey(_webPage), findsNothing);
    });

    testWidgetsWithDatabase('it stays where the user puts it', (
      tester,
      db,
    ) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await SettingsRepository(db).setWebSearchFloats(true);
      Rect shown() => tester.getRect(
        find.descendant(of: window, matching: find.byType(BrowserView)),
      );
      await pumpEditor(tester, db, notebook.id);
      await _search(tester, 'mitosis');
      final first = shown();
      await tester.drag(
        find.byTooltip('Drag to move the web search'),
        const Offset(-20, -150),
      );
      await tester.pumpAndSettle();
      final moved = shown();
      expect(moved, rectMoreOrLessEquals(first.shift(const Offset(-20, -150))));
      expect(await db.select(db.strokes).get(), isEmpty);

      // Also the next time the notebook is opened.
      await tester.pumpWidget(const SizedBox());
      await pumpEditor(tester, db, notebook.id);
      await tap(tester, find.byTooltip('Web search'));
      expect(shown(), rectMoreOrLessEquals(moved));
    });

    testWidgetsWithDatabase('Back goes back in it, then closes it, if it was '
        'touched last', (tester, db) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await SettingsRepository(db).setWebSearchFloats(true);
      await pumpEditor(tester, db, notebook.id);
      await _search(tester, 'cell');
      await _search(tester, 'example.com');
      Future<void> back() async {
        await tester.binding.handlePopRoute();
        await tester.pumpAndSettle();
      }

      await tester.tap(find.byKey(_webPage));
      await back();
      expect(find.text('cell'), findsOneWidget);
      await back();
      expect(window, findsNothing);
      expect(find.byType(PageCanvas), findsWidgets);
    });

    testWidgetsWithDatabase('a held picture goes on the page where it is '
        'dropped, but not on the page under the window', (tester, db) async {
      final notebook = await NotebookRepository(db).createNotebook('Biology');
      await SettingsRepository(db).setWebSearchFloats(true);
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

      Future<void> dragTo(Offset to) async {
        final finger = await tester.startGesture(
          tester.getCenter(find.byKey(_webPage)),
        );
        await tester.pump(const Duration(milliseconds: 400));
        pages.last.held = HeldPicture(_pictureAddress());
        await tester.pump(const Duration(milliseconds: 200));
        await readFiles(tester);
        await finger.moveBy(const Offset(-40, 0));
        await tester.pump();
        await finger.moveTo(to);
        await tester.pump();
        await finger.up();
        await readFiles(tester);
        await tester.pumpAndSettle();
      }

      final inside = tester.getRect(find.byType(BrowserView));
      await dragTo(inside.center.translate(60, 60));
      expect(await db.select(db.pageImages).get(), isEmpty);
      await dragTo(page + const Offset(200, 200));
      await readFilesUntil(
        tester,
        () async => (await db.select(db.pageImages).get()).isNotEmpty,
      );
      await tester.pumpAndSettle();
      expect(await db.select(db.pageImages).get(), hasLength(1));
    });
  });

  testWidgetsWithDatabase('puts selected text on the page', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final pages = FakeWebPages();
    await pumpEditor(tester, db, notebook.id, webPages: pages);
    await _search(tester, 'krebs cycle');

    expect(find.text('Add text to page'), findsNothing);

    // Holding the page selects.
    pages.last.selectedText = 'The Krebs cycle\nmakes ATP.';
    await tester.longPress(find.byKey(_webPage));
    await tester.pump(const Duration(milliseconds: 500));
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

    // A page can't offer pictures by itself, or with a tap.
    pages.last.held = HeldPicture(_pictureAddress());
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(_webPage));
    await tester.pumpAndSettle(const Duration(seconds: 1));

    expect(find.text('Add this picture to your page?'), findsNothing);
    expect(pages.last.held, isNotNull);
    pages.last.held = null;

    final finger = await tester.startGesture(
      tester.getCenter(find.byKey(_webPage)),
    );
    await tester.pump(const Duration(milliseconds: 400));
    pages.last.held = HeldPicture(_pictureAddress(), name: 'A cell');
    await tester.pump(const Duration(milliseconds: 200));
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
    pages.last.held = HeldPicture(_pictureAddress());
    await tester.pump(const Duration(milliseconds: 200));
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

  testWidgetsWithDatabase('a page that ended says so, and opens again', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final pages = FakeWebPages();
    await pumpEditor(tester, db, notebook.id, webPages: pages);
    await _search(tester, 'example.org');

    pages.last.end();
    await tester.pumpAndSettle();

    expect(find.text('This page stopped working'), findsOneWidget);
    expect(find.byKey(_webPage), findsNothing);

    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();

    expect(find.text('This page stopped working'), findsNothing);
    expect(find.byKey(_webPage), findsOneWidget);
    expect(pages.made, hasLength(2));

    // Ended while web search was closed, it's simply back.
    await tester.tap(find.byTooltip('Close web search'));
    await tester.pumpAndSettle();
    pages.last.end();
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Web search'));
    await tester.pumpAndSettle();

    expect(find.byKey(_webPage), findsOneWidget);
    expect(pages.made, hasLength(3));
    expect(pages.last.opened, [Uri.parse('https://example.org')]);
  });

  testWidgetsWithDatabase('the address shows its start, which says the '
      'website', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    const long = 'cell.org/wiki/Mitochondrion_and_the_other_organelles';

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

  testWidgetsWithDatabase("a website's long name shows its end, which says "
      'whose it is', (tester, db) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    await pumpEditor(tester, db, notebook.id);
    const name = 'www.google.com.accounts.log-in.secure-check.evil.example';

    await _search(tester, '$name/a/long/way/down/to/the/end/of/it');

    final box = tester.getRect(find.byType(EditableText));
    final field = tester.renderObject<RenderBox>(find.byType(EditableText));
    final editable = tester
        .state<EditableTextState>(find.byType(EditableText))
        .renderEditable;
    final end = editable
        .getLocalRectForCaret(const TextPosition(offset: name.length))
        .left;
    expect(field.size.width, box.width);
    expect(end, closeTo(box.width, 6));
  });

  testWidgetsWithDatabase("a page's messages say whose they are, and stop", (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final pages = FakeWebPages();
    await pumpEditor(tester, db, notebook.id, webPages: pages);
    await _search(tester, 'example.org');
    final site = Uri.parse('https://example.org/');
    Future<bool> ask(String message, {bool asks = false}) =>
        pages.last.listener.asked(site, message, asks: asks);

    var asked = ask('Your phone has a virus!');
    await tester.pumpAndSettle();
    expect(find.text('example.org says'), findsOneWidget);
    expect(find.text('Your phone has a virus!'), findsOneWidget);
    expect(find.text('Cancel'), findsNothing);
    expect(find.text('Stop its messages'), findsNothing);
    await tester.tap(find.text('OK'));
    await tester.pumpAndSettle();
    expect(await asked, isTrue);

    asked = ask('Call us?', asks: true);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(await asked, isFalse);

    asked = ask('Call us now!');
    await tester.pumpAndSettle();
    await tester.tap(find.text('Stop its messages'));
    await tester.pumpAndSettle();
    expect(await asked, isFalse);

    expect(await ask('Call us now!'), isFalse);
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  testWidgetsWithDatabase('a page that follows links by itself gets quiet', (
    tester,
    db,
  ) async {
    final notebook = await NotebookRepository(db).createNotebook('Biology');
    final pages = FakeWebPages();
    await pumpEditor(tester, db, notebook.id, webPages: pages);
    await _search(tester, 'example.org');
    final explained = find.textContaining('That link opens another app');
    Future<void> follow(int times) async {
      for (var i = 0; i < times; i++) {
        pages.last.listener.mayOpen(Uri.parse('intent://pay$i'));
        await tester.pump(const Duration(milliseconds: 100));
      }
      await tester.pumpAndSettle();
    }

    await follow(20);
    expect(explained, findsOneWidget);
    await tester.pump(const Duration(seconds: 7));
    await tester.pumpAndSettle();
    expect(explained, findsNothing);
    await follow(20);
    expect(explained, findsNothing);

    // The user follows one.
    await tester.tap(find.byKey(_webPage));
    await follow(1);
    expect(explained, findsOneWidget);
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
