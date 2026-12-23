import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/image_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/web_images.dart';
import 'package:lockin_z/domain/models/outside_text.dart';
import 'package:lockin_z/domain/models/search_engine.dart';
import 'package:lockin_z/ui/browser/view_models/browser_view_model.dart';
import 'package:lockin_z/ui/browser/web_page.dart';

import '../../helpers/database.dart';
import '../../helpers/images.dart';
import '../../helpers/web.dart';

void main() {
  late AppDatabase db;
  late FakeWebPages pages;
  late BrowserViewModel browser;

  BrowserViewModel newBrowser(AppDatabase db, {WebImages? webImages}) =>
      BrowserViewModel(
        settingsRepository: SettingsRepository(db),
        imageRepository: ImageRepository(
          db,
          MemoryImageStore(),
          decoder: FakePictureDecoder(),
          webImages: webImages,
        ),
        newPage: pages.call,
      );

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    pages = FakeWebPages();
    browser = newBrowser(db);
    await pumpEventQueue();
  });

  tearDown(() async {
    browser.dispose();
    await db.close();
  });

  test('shows no page until something is searched for', () async {
    expect(browser.started, isFalse);
    expect(pages.made, isEmpty);

    await browser.submit('krebs cycle');
    await pumpEventQueue();

    expect(browser.started, isTrue);
    expect(pages.last.opened, [SearchEngine.google.results('krebs cycle')]);
    expect(browser.address, 'krebs cycle');
    expect(browser.title, 'A page');
    expect(browser.isLoading, isFalse);
  });

  test('searches with the website picked before', () async {
    await SettingsRepository(db).setSearchEngine(SearchEngine.duckDuckGo);
    final other = newBrowser(db);
    addTearDown(other.dispose);
    await pumpEventQueue();

    await other.submit('mitosis');

    expect(other.engine, SearchEngine.duckDuckGo);
    expect(pages.last.opened, [SearchEngine.duckDuckGo.results('mitosis')]);
  });

  test('opens web addresses, and shows them short', () async {
    await browser.submit('en.wikipedia.org/wiki/Krebs_cycle');
    await pumpEventQueue();

    expect(pages.last.opened, [
      Uri.parse('https://en.wikipedia.org/wiki/Krebs_cycle'),
    ]);
    expect(browser.address, 'en.wikipedia.org/wiki/Krebs_cycle');
  });

  test('searches for a typed name no website has', () async {
    pages.loads = false;
    await browser.submit('node.js');
    final page = pages.last;
    page.fail(Uri.parse('https://node.js'), WebPageProblem.noSuchSite);
    await pumpEventQueue();

    expect(page.opened.last, SearchEngine.google.results('node.js'));
    expect(browser.error, isNull);
  });

  test('says why a page could not be shown, and tries again', () async {
    await browser.submit('khanacademy.org');
    await pumpEventQueue();
    final page = pages.last..loads = false;
    final url = Uri.parse('https://khanacademy.org/science');
    page.fail(url, WebPageProblem.offline);

    expect(browser.error?.problem, WebPageProblem.offline);

    page.loads = true;
    await browser.retry();
    await pumpEventQueue();

    expect(page.opened.last, url);
    expect(browser.error, isNull);
  });

  test('goes back and forward', () async {
    await browser.submit('cell');
    await pumpEventQueue();
    await browser.submit('example.com');
    await pumpEventQueue();

    expect(browser.canGoBack, isTrue);
    expect(browser.canGoForward, isFalse);

    await browser.goBack();
    await pumpEventQueue();

    expect(browser.address, 'cell');
    expect(browser.canGoForward, isTrue);

    await browser.goForward();
    await pumpEventQueue();

    expect(browser.address, 'example.com');
  });

  test('keeps to web pages', () async {
    await browser.submit('cell');
    await pumpEventQueue();
    final notices = <LinkNotice>[];
    browser.onLinkNotice.listen((told) => notices.add(told.notice));
    final listener = pages.last.listener;

    expect(listener.mayOpen(Uri.parse('tel:123')), isFalse);
    expect(listener.mayOpen(Uri.parse('intent://scan#Intent;end')), isFalse);
    expect(
      listener.mayOpen(Uri.parse('https://example.org/notes/Cells.PDF')),
      isFalse,
    );
    expect(listener.mayOpen(Uri.parse('https://example.org/')), isTrue);
    expect(listener.mayOpen(Uri.parse('about:blank')), isTrue);
    await pumpEventQueue();

    expect(notices, [LinkNotice.otherApp, LinkNotice.otherApp, LinkNotice.pdf]);
  });

  testWidgetsWithDatabase("a link refused on the way, or that's a file, "
      'leaves the page as it was', (tester, db) async {
    pages = FakeWebPages();
    final browser = newBrowser(db);
    addTearDown(browser.dispose);
    await browser.submit('cell');
    await tester.pump();
    final results = browser.url;
    final notices = <LinkNotice>[];
    browser.onLinkNotice.listen((told) => notices.add(told.notice));
    final listener = pages.last.listener;
    // Google sends its links on, and Android says the page sent on to
    // finished, whether it's refused or asked about again.
    final result = Uri.parse('https://www.google.com/goto?url=1');
    final pdf = Uri.parse('https://example.org/cells.pdf');
    final file = Uri.parse('https://example.org/worksheet.docx');

    for (var tap = 0; tap < 2; tap++) {
      expect(listener.mayOpen(result), isTrue);
      listener.progressed(10);
      expect(listener.mayOpen(pdf), isFalse);
      listener.finished(pdf);
    }

    expect(browser.url, results);
    expect(browser.address, 'cell');
    expect(browser.isLoading, isFalse);

    expect(listener.mayOpen(result), isTrue);
    listener.progressed(10);
    expect(listener.mayOpen(file), isTrue);
    listener.finished(file);
    // Android asks about the download.
    expect(listener.mayOpen(file), isFalse);
    await tester.pump(const Duration(seconds: 1));

    expect(browser.url, results);
    expect(browser.isLoading, isFalse);
    expect(notices, [LinkNotice.pdf, LinkNotice.pdf, LinkNotice.download]);

    // Pages that open still show.
    pages.last.load(Uri.parse('https://example.org/'));

    expect(browser.address, 'example.org');
  });

  testWidgetsWithDatabase('says when a link downloads a file', (
    tester,
    db,
  ) async {
    pages = FakeWebPages();
    final browser = newBrowser(db);
    addTearDown(browser.dispose);
    await browser.submit('cell');
    await tester.pump();
    final notices = <({LinkNotice notice, Uri url})>[];
    browser.onLinkNotice.listen(notices.add);
    final listener = pages.last.listener;
    final file = Uri.parse('https://example.org/download?id=7');

    // Android asks about a download as about a link, after the link.
    expect(listener.mayOpen(file), isTrue);
    expect(listener.mayOpen(file), isFalse);
    await tester.pump(const Duration(seconds: 1));

    expect(notices, [(notice: LinkNotice.download, url: file)]);

    // A link tapped twice loads a page.
    final page = Uri.parse('https://example.org/cells');
    expect(listener.mayOpen(page), isTrue);
    expect(listener.mayOpen(page), isFalse);
    listener.started(page);
    await tester.pump(const Duration(seconds: 1));

    expect(notices, hasLength(1));
  });

  test('searches again with a newly picked website', () async {
    await browser.submit('atp');
    await pumpEventQueue();

    await browser.setEngine(SearchEngine.bing);
    await pumpEventQueue();

    expect(pages.last.opened.last, SearchEngine.bing.results('atp'));
    expect(await SettingsRepository(db).searchEngine(), SearchEngine.bing);
  });

  test('passes held pictures on once, with their page', () async {
    expect(await browser.heldPicture(), isNull);
    await browser.submit('example.com/cells');
    await pumpEventQueue();
    expect(await browser.heldPicture(), isNull);
    pages.last.held = const HeldPicture(
      'https://example.com/cell.png',
      name: ' A cell \u{1F9EB} ',
    );

    final held = (await browser.heldPicture())!;

    expect(held.source, 'https://example.com/cell.png');
    expect(held.name, 'A cell \u{1F9EB}');
    expect(held.page, Uri.parse('https://example.com/cells'));
    expect(await browser.heldPicture(), isNull);
  });

  test('takes selected text, tidied', () async {
    await browser.submit('cell');
    await pumpEventQueue();
    pages.last.selectedText =
        '  The Krebs\u00A0  cycle \r\n\n\n\n makes ATP.\u200B ';
    expect(browser.hasSelectedText, isFalse);

    await browser.checkSelection();

    expect(browser.hasSelectedText, isTrue);

    final taken = await browser.takeSelectedText();

    expect(taken.text, 'The Krebs cycle\n\nmakes ATP.');
    expect(taken.cut, isFalse);
    expect(browser.hasSelectedText, isFalse);
    expect(pages.last.selectedText, isEmpty);
  });

  test('cuts long selected text', () async {
    await browser.submit('cell');
    await pumpEventQueue();
    pages.last.selectedText = List.filled(
      maxOutsideText ~/ 4,
      'word',
    ).join(' ');

    final taken = await browser.takeSelectedText();

    expect(taken.cut, isTrue);
    expect(taken.text.length, lessThanOrEqualTo(maxOutsideText + 1));
    expect(taken.text, endsWith('word…'));
  });

  testWidgetsWithDatabase("gives up on text the page doesn't send", (
    tester,
    db,
  ) async {
    pages = FakeWebPages();
    final browser = newBrowser(db);
    addTearDown(browser.dispose);
    await browser.submit('cell');
    await tester.pump();
    pages.last.answers = false;

    final taken = browser.takeSelectedText();
    await tester.pump(const Duration(seconds: 3));

    expect((await taken).text, isEmpty);
  });

  group("a page's own messages", () {
    late List<PageDialog> shown;
    final site = Uri.parse('https://user@example.org/a');

    setUp(() async {
      await browser.submit('example.org');
      shown = [];
      final showing = browser.onPageDialog.listen(shown.add);
      addTearDown(showing.cancel);
    });

    test('say whose they are, and wait for an answer', () async {
      final asked = pages.last.listener.asked(site, 'Leave?', asks: true);
      await pumpEventQueue();

      expect(shown.single.site, 'example.org');
      expect(shown.single.message, 'Leave?');
      expect(shown.single.asks, isTrue);
      expect(shown.single.again, isFalse);
      shown.single
        ..answer(true)
        ..answer(false);
      expect(await asked, isTrue);
    });

    test('stop once the user has had enough, until another page', () async {
      for (var i = 0; i < 3; i++) {
        final asked = pages.last.listener.asked(site, 'Virus!', asks: false);
        await pumpEventQueue();
        shown.last.answer(true);
        await asked;
      }
      expect([for (final one in shown) one.again], [false, true, true]);

      browser.silence();
      // Also when the page opens itself again.
      pages.last.load(Uri.parse('https://example.org/again'));
      expect(
        await pages.last.listener.asked(site, 'Virus!', asks: true),
        isFalse,
      );
      expect(shown, hasLength(3));

      await browser.submit('example.com');
      final asked = pages.last.listener.asked(site, 'Welcome', asks: false);
      await pumpEventQueue();
      expect(shown.last.message, 'Welcome');
      expect(shown.last.again, isFalse);
      shown.last.answer(false);
      await asked;
    });

    test('are cut, and get no answer once web search is gone', () async {
      final other = newBrowser(db);
      await other.submit('example.org');
      final long = <PageDialog>[];
      final showing = other.onPageDialog.listen(long.add);
      final asked = pages.last.listener.asked(site, 'a ' * 1000000, asks: true);
      await pumpEventQueue();
      expect(long.single.message.length, lessThan(1100));

      await showing.cancel();
      other.dispose();
      expect(await asked, isFalse);
      expect(await pages.last.listener.asked(site, 'a', asks: true), isFalse);
    });
  });

  test("takes what a page answers for what it is", () async {
    await browser.submit('example.org');
    await pumpEventQueue();
    for (final answer in [
      ' ',
      '%',
      '% %',
      '%FF',
      '%ED%A0%BD',
      ' name',
      'null',
      '{"source": "https://example.org/a.png"}',
      'a b c d',
      'x' * 1000000,
    ]) {
      pages.last.answer = answer;
      // Not a picture's address, or nothing at all: downloading says so.
      final held = await browser.heldPicture();
      if (held != null) {
        await expectLater(
          browser.download(held),
          throwsA(isA<WebImageException>()),
          reason: answer.substring(0, 1),
        );
      }
      await browser.checkSelection();
      expect((await browser.takeSelectedText()).text, isNot(contains('%')));
      expect(browser.hasSelectedText, isFalse);
    }
  });

  group('a page that ended', () {
    setUp(() async {
      await browser.submit('example.org/a');
      await pumpEventQueue();
      await browser.submit('example.org/b');
      await pumpEventQueue();
      pages.last.selectedText = 'cell';
      await browser.checkSelection();
      expect(browser.canGoBack, isTrue);
      pages.last.end();
      await pumpEventQueue();
    });

    test('leaves nothing of itself, and says so', () {
      expect(browser.started, isTrue);
      expect(browser.page, isNull);
      expect(browser.error?.problem, WebPageProblem.ended);
      expect(browser.canGoBack, isFalse);
      expect(browser.hasSelectedText, isFalse);
      expect(browser.isLoading, isFalse);
      expect(browser.address, 'example.org/b');
    });

    test('is opened again, as a new one', () async {
      await browser.retry();
      await pumpEventQueue();

      expect(pages.made, hasLength(2));
      expect(pages.last.opened, [Uri.parse('https://example.org/b')]);
      expect(browser.page, pages.last);
      expect(browser.error, isNull);

      // As does Reload, and showing web search again.
      pages.last.end();
      await browser.reload();
      await pumpEventQueue();
      expect(pages.made, hasLength(3));
      pages.last.end();
      await browser.show();
      await pumpEventQueue();
      expect(pages.made, hasLength(4));
      expect(browser.error, isNull);

      // Nothing to do for the others.
      pages.last.fail(pages.last.opened.last, WebPageProblem.offline);
      await browser.show();
      await pumpEventQueue();
      expect(pages.made, hasLength(4));
      expect(pages.last.opened, hasLength(1));
      expect(browser.error?.problem, WebPageProblem.offline);
    });
  });

  test('opens what was asked for once a page that hung has ended', () async {
    await browser.submit('example.org/hangs');
    await pumpEventQueue();
    pages
      ..loads = false
      ..last.loads = false;
    final wanted = Uri.parse('https://example.com');
    await browser.submit('example.com');

    pages.last.end();
    await pumpEventQueue();

    expect(pages.made, hasLength(2));
    expect(pages.last.opened, [wanted]);
    expect(browser.error, isNull);
    expect(browser.isLoading, isTrue);

    // Not over and over: then it's this one.
    pages.last.end();
    await pumpEventQueue();

    expect(pages.made, hasLength(2));
    expect(browser.error?.problem, WebPageProblem.ended);
    expect(browser.url, wanted);

    // Nor one that ends as it opens.
    await browser.retry();
    pages.last.listener.started(wanted);
    pages.last.end();
    await pumpEventQueue();

    expect(pages.made, hasLength(3));
    expect(browser.error?.problem, WebPageProblem.ended);
  });

  testWidgetsWithDatabase("a page that doesn't answer makes way for the next", (
    tester,
    db,
  ) async {
    pages = FakeWebPages();
    final browser = newBrowser(db);
    addTearDown(browser.dispose);
    final wanted = Uri.parse('https://example.com');
    await browser.submit('example.org');
    await tester.pump();

    // One that does answer is left alone, however slow the next is.
    pages.last.loads = false;
    await browser.submit('example.com');
    await tester.pump(const Duration(minutes: 1));
    expect(pages.made, hasLength(1));
    pages.last.load(wanted);

    // Whatever it's asked to do.
    for (final (index, ask) in <Future<void> Function()>[
      () => browser.submit('example.com'),
      browser.reload,
      browser.goBack,
    ].indexed) {
      pages.last
        ..loads = false
        ..answers = false;
      await ask();
      await tester.pump(const Duration(seconds: 4));
      expect(browser.page, isNotNull);
      expect(pages.made, hasLength(index + 1));
      pages.loads = true;
      await tester.pump(const Duration(seconds: 1));
      await tester.pump();
      if (browser.page == null) await browser.retry();
      await tester.pump();

      expect(pages.made, hasLength(index + 2));
      expect(pages.last.opened, [wanted]);
      expect(browser.error, isNull);
    }
  });

  group("a website that can't prove it's the real one", () {
    final real = Uri.parse('https://example.com/');
    final fake = Uri.parse('https://bank.example/');

    test("isn't opened, and the page before stays", () async {
      await browser.submit('$real');
      await pumpEventQueue();
      for (final ask in <Future<void> Function()>[
        () => browser.submit('$fake'),
        () async => expect(pages.last.listener.mayOpen(fake), isTrue),
      ]) {
        pages.last.loads = false;
        await ask();
        pages.last.listener.progressed(10);
        pages.last.refuse(fake);

        expect(browser.error?.problem, WebPageProblem.notProven);
        expect(browser.address, 'bank.example');
        expect(browser.isLoading, isFalse);
        // Its page is never seen under the other's address.
        expect(browser.canGoBack, isTrue);
        await browser.goBack();
        await pumpEventQueue();

        expect(browser.error, isNull);
        expect(browser.url, real);
        expect(browser.title, 'A page');
        expect(browser.isBlank, isFalse);
      }
    });

    test('can be tried again', () async {
      pages.loads = false;
      await browser.submit('$fake');
      pages.last.refuse(fake);
      expect(browser.canGoBack, isFalse);
      pages.last.loads = true;
      await browser.retry();
      await pumpEventQueue();

      expect(pages.last.opened, [fake, fake]);
      expect(browser.error, isNull);
      expect(browser.url, fake);
      expect(browser.canGoBack, isFalse);
    });

    test("isn't opened however its address was typed", () async {
      pages.loads = false;
      for (final (typed, opened) in [
        ('bank.example', '$fake'),
        ('https://b\u00e4nk.example/', 'https://xn--bnk-qla.example/'),
      ]) {
        await browser.submit(typed);
        pages.last.refuse(Uri.parse(opened));

        expect(browser.error?.problem, WebPageProblem.notProven);
        expect(browser.url, Uri.parse(opened));
      }
    });
  });

  test("the browser engine's own error isn't shown", () async {
    await browser.submit('example.com');
    await pumpEventQueue();
    expect(browser.isBlank, isFalse);
    pages.last.loads = false;
    await browser.submit('example.org');
    // The page before stays until the next starts.
    expect(browser.isBlank, isFalse);
    pages.last.fail(Uri.parse('https://example.org'), WebPageProblem.offline);
    expect(browser.isBlank, isFalse);
    await browser.retry();
    expect(browser.isBlank, isTrue);
    pages.last.load(Uri.parse('https://example.org'));
    expect(browser.isBlank, isFalse);
  });

  test('is closed for good with its notebook', () async {
    final other = newBrowser(db);
    await other.submit('example.org');
    await pumpEventQueue();
    final page = pages.last;
    expect(page.closed, isFalse);

    other.dispose();

    expect(page.closed, isTrue);
    // It may still say something before it's gone.
    expect(page.listener.mayOpen(Uri.parse('market://details')), isFalse);
    page
      ..end()
      ..load(Uri.parse('https://example.org/b'));
  });

  group('opens nothing without https', () {
    final plain = Uri.parse('http://example.org/a?b=c#d');
    final secure = Uri.parse('https://example.org/a?b=c#d');

    test('and so what was typed and links with it instead', () async {
      await browser.submit('$plain');
      await pumpEventQueue();
      expect(pages.last.opened, [secure]);
      expect(browser.url, secure);

      await browser.submit('example.com');
      await pumpEventQueue();
      for (var i = 0; i < 2; i++) {
        expect(pages.last.listener.mayOpen(plain), isFalse);
        await pumpEventQueue();
        expect(pages.last.opened.last, secure);
        expect(browser.error, isNull);
      }
      expect(pages.last.opened, hasLength(4));
      // Another door of the website stays that one.
      pages.last.listener.mayOpen(Uri.parse('http://example.org:8080/'));
      expect(pages.last.opened.last, Uri.parse('https://example.org:8080/'));
    });

    test('and says when a website has none', () async {
      pages.loads = false;
      await browser.submit('$plain');
      pages.last.fail(secure, WebPageProblem.other);
      expect(browser.error?.problem, WebPageProblem.notSecure);
      // Or somebody else's website answers there.
      await browser.submit('$plain');
      pages.last.refuse(secure);
      expect(browser.error?.problem, WebPageProblem.notSecure);

      // Being offline has nothing to do with it.
      await browser.submit('$plain');
      pages.last.fail(secure, WebPageProblem.offline);
      expect(browser.error?.problem, WebPageProblem.offline);

      // Nor does it have with a website asked for with https.
      await browser.submit('$secure');
      pages.last.refuse(secure);
      expect(browser.error?.problem, WebPageProblem.notProven);
    });

    test('and gives up on websites whose https leads back', () async {
      pages.loads = false;
      await browser.submit('example.com');
      expect(pages.last.listener.mayOpen(plain), isFalse);
      expect(pages.last.opened.last, secure);

      expect(pages.last.listener.mayOpen(plain), isFalse);

      expect(pages.last.opened, hasLength(2));
      expect(browser.error?.problem, WebPageProblem.notSecure);
      expect(browser.isLoading, isFalse);
    });
  });

  test('downloads held pictures as the browser', () async {
    final folder = Directory.systemTemp.createTempSync('browser');
    addTearDown(() => folder.deleteSync(recursive: true));
    late http.BaseRequest asked;
    final other = newBrowser(
      db,
      webImages: WebImages(
        newClient: () => MockClient((request) async {
          asked = request;
          return http.Response.bytes([1, 2], 200);
        }),
        directory: () async => folder,
      ),
    );
    addTearDown(other.dispose);
    await other.submit('example.com/cells');
    await pumpEventQueue();

    final file = await other.download(
      HeldPicture(
        'https://cdn.example.com/cell.png',
        page: Uri.parse('https://example.com/cells'),
      ),
    );

    expect(file.name, 'cell.png');
    expect(File(file.path).readAsBytesSync(), [1, 2]);
    expect(asked.headers['User-Agent'], 'FakeBrowser/1');
    expect(asked.headers['Referer'], 'https://example.com/');
  });

  group('helpers', () {
    test('shortAddress', () {
      expect(shortAddress(Uri.parse('https://example.com/')), 'example.com');
      expect(
        shortAddress(Uri.parse('https://example.com/a%20b?c=1')),
        'example.com/a b?c=1',
      );
      expect(
        shortAddress(Uri.parse('http://example.com/x/')),
        'example.com/x/',
      );
      expect(
        shortAddress(Uri.parse('https://example.com:8443/a//b?c=//d')),
        'example.com:8443/a//b?c=//d',
      );
    });

    test('shortAddress shows whose page it is, whatever the address does', () {
      expect(
        {
          for (final address in [
            // What's before the @ is a user's name, not the website's.
            'https://www.google.com@evil.example/log-in',
            'https://www.google.com%2Flog-in%3F@evil.example/',
            'https://www.google.com%2F.evil.example/',
            // Turned around, what follows reads "bank.com".
            'https://evil.example/%E2%80%AEmoc.knab',
            'https://evil.example/a%E2%80%8Bb%0Ac',
            'https://evil.example/caf%C3%A9%20%FF%20x',
          ])
            shortAddress(Uri.parse(address)),
        },
        {
          'evil.example/log-in',
          'evil.example',
          'www.google.com%2F.evil.example',
          'evil.example/%E2%80%AEmoc.knab',
          'evil.example/a%E2%80%8Bb%0Ac',
          'evil.example/caf%C3%A9%20%FF%20x',
        },
      );
    });
  });
}
