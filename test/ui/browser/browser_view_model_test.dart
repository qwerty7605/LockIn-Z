import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/image_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/web_images.dart';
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

  test('passes held pictures on, with their page', () async {
    await browser.submit('example.com/cells');
    await pumpEventQueue();
    final held = <HeldPicture>[];
    browser.onPictureHeld.listen(held.add);

    pages.last.hold('https://example.com/cell.png', name: ' A cell ');
    pages.last.listener.messaged('{"type": "unknown"}');
    pages.last.listener.messaged('not JSON');
    await pumpEventQueue();

    expect(held, hasLength(1));
    expect(held.single.source, 'https://example.com/cell.png');
    expect(held.single.name, 'A cell');
    expect(held.single.page, Uri.parse('https://example.com/cells'));
  });

  test('takes selected text, tidied', () async {
    await browser.submit('cell');
    await pumpEventQueue();
    final page = pages.last
      ..select(true)
      ..selectedText = '  The Krebs\u00A0  cycle \r\n\n\n\n makes ATP.\u200B ';

    expect(browser.hasSelectedText, isTrue);

    final taken = await browser.takeSelectedText();

    expect(taken.text, 'The Krebs cycle\n\nmakes ATP.');
    expect(taken.cut, isFalse);
    expect(browser.hasSelectedText, isFalse);
    expect(page.scripts.last, contains('removeAllRanges'));
  });

  test('cuts long selected text', () async {
    await browser.submit('cell');
    await pumpEventQueue();
    pages.last.selectedText = List.filled(600, 'word').join(' ');

    final taken = await browser.takeSelectedText();

    expect(taken.cut, isTrue);
    expect(taken.text.length, lessThanOrEqualTo(BrowserViewModel.maxText + 1));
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
    pages.last.answersText = false;

    final taken = browser.takeSelectedText();
    await tester.pump(const Duration(seconds: 3));

    expect((await taken).text, isEmpty);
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
    });

    test('shortened', () {
      expect(shortened('one two', 10), (text: 'one two', cut: false));
      expect(shortened('one two three', 9), (text: 'one two…', cut: true));
      expect(shortened('abcdefghij', 4), (text: 'abcd…', cut: true));
    });
  });
}
