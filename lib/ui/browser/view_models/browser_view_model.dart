import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../data/repositories/image_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../domain/models/outside_text.dart';
import '../../../domain/models/search_engine.dart';
import '../../../domain/models/window_place.dart';
import '../../core/try_or_tell.dart';
import '../web_page.dart';

/// Why web search didn't follow a link.
enum LinkNotice {
  /// It opens another app, such as for a phone number or an app store.
  otherApp,

  /// It's a PDF file, which browser engines on Android can't show.
  pdf,

  /// It downloads a file.
  download,
}

/// Web search: a box to search or type a web address in, and the website it
/// leads to, beside the notes on tablets and over them on phones, or in a
/// window that floats on them. Pictures held on the website and text selected
/// there can go onto a page.
class BrowserViewModel extends ChangeNotifier {
  BrowserViewModel({
    required SettingsRepository settingsRepository,
    required ImageRepository imageRepository,
    NewWebPage? newPage,
  }) : _settings = settingsRepository,
       _images = imageRepository,
       _newPage = newPage ?? WebViewPage.new {
    _loadEngine();
    _loadWindow();
  }

  /// Where its window is until the user moves it.
  static const startWindow = WindowPlace(width: 340, height: 460);

  /// How long a page is given to answer.
  static const _answerWait = Duration(seconds: 3);

  /// How long one is given before it's in the way of the next.
  static const _stuckWait = Duration(seconds: 5);

  /// The most of a page's message that's shown, in characters.
  static const _longestDialog = 1000;

  /// How long after a link that seemed to download a file a page must have
  /// started for it to have been a double tap instead.
  static const _downloadWait = Duration(seconds: 1);

  final SettingsRepository _settings;
  final ImageRepository _images;
  final NewWebPage _newPage;
  late final _listener = _Listener(this);

  SearchEngine _engine = SearchEngine.google;
  bool _enginePicked = false;
  WindowPlace _window = startWindow;
  bool _floats = false;
  bool _windowPicked = false;
  WebPage? _page;
  Uri? _url;
  String _title = '';
  int _progress = 100;
  bool _canGoBack = false;
  bool _canGoForward = false;
  WebPageError? _error;

  /// The page that's there, which [url] isn't yet while another opens.
  Uri? _shown;

  /// The page still there behind [error], if the one after it never opened.
  Uri? _behind;

  /// Whether the browser engine's own error is what's there.
  bool _broken = false;
  bool _hasSelectedText = false;
  String? _userAgent;
  bool _disposed = false;

  /// A name typed without https://, like node.js, to search for instead if
  /// no website has it.
  ({String typed, Uri url})? _typed;

  /// Where the last link led, until a page starts loading there. Browser
  /// engines ask about downloads as links, so a link there again before
  /// then is a file to download.
  Uri? _opening;

  /// The last link not followed, which Android may still say finished.
  Uri? _refused;

  /// The last http:// address, opened as https:// instead, until that
  /// website shows a page.
  Uri? _upgraded;

  /// The address opened, until its page starts.
  Uri? _wanted;
  Timer? _downloadNotice;

  final _notices = StreamController<({LinkNotice notice, Uri url})>.broadcast();
  final _messages = StreamController<PageDialog>.broadcast();

  /// The page's message on screen, until the user answers.
  PageDialog? _dialog;

  /// How many messages pages have shown since the user last opened one, and
  /// whether they've had enough of them.
  var _messagesShown = 0;
  bool _silenced = false;

  /// Whether the page is being asked if text is selected.
  bool _checking = false;

  /// The website searches go to.
  SearchEngine get engine => _engine;

  /// Whether anything was searched for or opened yet. Until then there's
  /// nothing to show.
  bool get started => _url != null;

  /// The page, once [started]. Null while it has [WebPageProblem.ended].
  WebPage? get page => _page;

  /// The address of the page shown.
  Uri? get url => _url;

  /// The title of the page shown, once it's loaded.
  String get title => _title;

  bool get isLoading => _progress < 100;

  /// How much of the page has loaded, from 0 to 1.
  double get progress => _progress / 100;

  bool get canGoBack => _behind != null || _canGoBack;
  bool get canGoForward => _canGoForward;

  /// Why the page couldn't be shown, until another is.
  WebPageError? get error => _error;

  /// Whether there's no page to show until the one that's opening starts.
  bool get isBlank => _broken && _error == null;

  /// Whether text is selected on the page, to put on a page of notes.
  bool get hasSelectedText => _hasSelectedText;

  /// What the address box shows: what was searched for on a page of
  /// results, or else the page's address without https://.
  String get address {
    final url = _url;
    if (url == null) return '';
    return _queryIn(url) ?? shortAddress(url);
  }

  /// The website's name, which [address] starts with; null while that's
  /// what was searched for.
  String? get site {
    final url = _url;
    return url == null || _queryIn(url) != null ? null : siteOf(url);
  }

  /// The picture held on the page, to offer to put on a page of notes: once
  /// for each hold, and null if none is. Pages can't say so by themselves,
  /// so ask while one is held.
  Future<HeldPicture?> heldPicture() async =>
      HeldPicture.read(await _ask(heldPictureScript), page: _url);

  /// Looks whether text is selected on the page now; see [hasSelectedText].
  /// Ask while the page is used, as it can't say so by itself.
  Future<void> checkSelection() async {
    if (_checking) return;
    _checking = true;
    final page = _page;
    final url = _url;
    final answer = await _ask(textSelectedScript);
    _checking = false;
    // Another page came meanwhile, with nothing selected.
    if (_disposed || page != _page || url != _url) return;
    _setSelected(answer != null && answer.isNotEmpty);
  }

  void _setSelected(bool selected) {
    if (selected == _hasSelectedText) return;
    _hasSelectedText = selected;
    notifyListeners();
  }

  /// What the page answers to [script]; null if it doesn't.
  Future<String?> _ask(String script) async {
    try {
      return await _page?.ask(script).timeout(_answerWait);
    } catch (_) {
      // Its scripts are stuck, or it's gone.
      return null;
    }
  }

  /// Links that weren't followed, to say why.
  Stream<({LinkNotice notice, Uri url})> get onLinkNotice => _notices.stream;

  /// What pages say in a message of their own, to show the user. The page
  /// waits for its answer.
  Stream<PageDialog> get onPageDialog => _messages.stream;

  /// Shows no more messages of pages until the user opens another. Some
  /// pages say one after the other, so they can't be left.
  void silence() => _silenced = true;

  /// Opens what was typed in the address box: the web address it is, or
  /// else a search for it.
  Future<void> submit(String typed) {
    final url = webAddressFor(typed, _engine);
    if (url == null) return Future.value();
    _messagesShown = 0;
    _silenced = false;
    final text = typed.trim();
    final hasScheme = RegExp('^https?://', caseSensitive: false).hasMatch(text);
    _typed = hasScheme || _queryIn(url) != null
        ? null
        : (typed: text, url: url);
    return _open(url);
  }

  Future<void> goBack() async {
    if (_behind case final behind?) {
      _behind = _error = null;
      _url = behind;
      notifyListeners();
      return _readTitle();
    }
    unawaited(_endIfStuck());
    await _page?.goBack();
  }

  Future<void> goForward() async {
    unawaited(_endIfStuck());
    await _page?.goForward();
  }

  Future<void> reload() async {
    final page = _page;
    if (page == null) return retry();
    _error = null;
    _wanted = _url;
    notifyListeners();
    unawaited(_endIfStuck());
    await page.reload();
  }

  /// Opens the page again if it ended while it wasn't shown.
  Future<void> show() async {
    if (_error?.problem == WebPageProblem.ended) await retry();
  }

  /// Opens the page that couldn't be shown again.
  Future<void> retry() async {
    final failed = _error?.url ?? _url;
    if (failed == null) return;
    await _open(failed);
  }

  /// Whether it floats over the pages in a small window, wherever it's
  /// opened from now on.
  bool get floats => _floats;

  void setFloats(bool value) {
    _windowPicked = true;
    if (value == _floats) return;
    _floats = value;
    notifyListeners();
    unawaited(_settings.setWebSearchFloats(value).catchError(reportError));
  }

  /// Where that window is.
  WindowPlace get window => _window;

  void setWindow(WindowPlace value) {
    _windowPicked = true;
    if (value == _window) return;
    _window = value;
    notifyListeners();
    unawaited(_settings.setWebSearchWindow(value).catchError(reportError));
  }

  /// Searches with [engine] from now on, and searches the page of results
  /// shown again with it.
  Future<void> setEngine(SearchEngine engine) async {
    _enginePicked = true;
    if (engine == _engine) return;
    final url = _url;
    final query = url == null ? null : _queryIn(url);
    _engine = engine;
    notifyListeners();
    await _settings.setSearchEngine(engine);
    if (query != null && !_disposed) await _open(engine.results(query));
  }

  /// The text selected on the page, tidied for a note and unselected there:
  /// empty if there's none. Cut after [maxOutsideText] characters, with [cut]
  /// true.
  Future<({String text, bool cut})> takeSelectedText() async {
    // More than is taken, as tidying makes it shorter.
    final answer = await _ask(selectedTextScript(4 * maxOutsideText));
    if (answer == null) return (text: '', cut: false);
    if (!_disposed) _setSelected(false);
    return shortened(tidyText(readText(answer)), maxOutsideText);
  }

  /// A copy of [picture], to put on a page. Throws [WebImageException] if
  /// it can't be downloaded or isn't a picture.
  Future<({String path, String name})> download(HeldPicture picture) async {
    try {
      _userAgent ??= await _page?.userAgent();
    } catch (_) {
      // Downloaded as the app instead.
    }
    return _images.webImage(
      picture.source,
      page: picture.page,
      userAgent: _userAgent,
    );
  }

  @override
  void dispose() {
    _disposed = true;
    _downloadNotice?.cancel();
    _dialog?.answer(false);
    _notices.close();
    _messages.close();
    // Or it would go on by itself, like a video's sound.
    _page?.close().ignore();
    super.dispose();
  }

  Future<void> _loadEngine() async {
    final saved = await _settings.searchEngine();
    // Picked meanwhile.
    if (_disposed || _enginePicked) return;
    _engine = saved;
    notifyListeners();
  }

  Future<void> _loadWindow() async {
    final floats = await _settings.webSearchFloats();
    final window = await _settings.webSearchWindow(startWindow);
    // Picked meanwhile.
    if (_disposed || _windowPicked) return;
    _floats = floats;
    _window = window;
    notifyListeners();
  }

  Future<void> _open(Uri wanted, {bool again = false}) async {
    final isNew = _page == null;
    final page = _page ??= _newPage(_listener);
    final url = _secured(wanted);
    _upgraded = url == wanted ? null : wanted;
    _wanted = again ? null : wanted;
    _error = _behind = null;
    _url = url;
    _title = '';
    _progress = 0;
    // Not a link. iOS asks about it as one, and Android about a download
    // it leads to, which a link there is then taken for.
    _opening = null;
    notifyListeners();
    if (!isNew) unawaited(_endIfStuck());
    await page.open(url);
  }

  /// Ends the page if its scripts never let go: nothing else would open.
  Future<void> _endIfStuck() async {
    final page = _page;
    if (page == null) return;
    try {
      // Any answer will do.
      await page.ask("''").timeout(_stuckWait);
    } on TimeoutException {
      if (!_disposed && page == _page) await page.end();
    } catch (_) {
      // It ended.
    }
  }

  /// [url], with https:// for http://. Web search opens nothing that others
  /// on the same Wi-Fi could read or change, and nearly every website has
  /// both.
  static Uri _secured(Uri url) =>
      url.isScheme('http') ? url.replace(scheme: 'https') : url;

  /// What was searched for, if [url] is a page of results.
  String? _queryIn(Uri url) {
    for (final engine in [_engine, ...SearchEngine.values]) {
      final query = engine.queryIn(url);
      if (query != null) return query;
    }
    return null;
  }

  bool _mayOpen(Uri url) {
    if (_disposed) return false;
    final scheme = url.scheme.toLowerCase();
    if (scheme != 'https' && scheme != 'http') {
      // The page's own: what it shows, or nothing.
      if (const {'about', 'data', 'blob', 'javascript'}.contains(scheme)) {
        return true;
      }
      _notices.add((notice: LinkNotice.otherApp, url: url));
      return _refuse(url);
    }
    if (url.path.toLowerCase().endsWith('.pdf')) {
      _notices.add((notice: LinkNotice.pdf, url: url));
      return _refuse(url);
    }
    if (scheme == 'http') {
      if (url == _upgraded) {
        // Its https:// only leads back here.
        _failed(WebPageError(WebPageProblem.notSecure, url: url));
      } else {
        _open(url).ignore();
      }
      return false;
    }
    if (url == _opening) {
      // Said once it's clear no page started, as a double tap also asks
      // twice.
      _downloadNotice?.cancel();
      _downloadNotice = Timer(_downloadWait, () {
        if (!_disposed) _notices.add((notice: LinkNotice.download, url: url));
      });
      return _refuse(url);
    }
    _opening = url;
    return true;
  }

  /// Keeps the page as it is, and ends the link that led to [url], as
  /// when a search result is sent on to a PDF.
  bool _refuse(Uri url) {
    _refused = url;
    // Still the download, to know it if asked about again.
    if (url != _opening) _opening = null;
    if (_progress < 100) {
      _progress = 100;
      notifyListeners();
    }
    return false;
  }

  void _started(Uri url) {
    if (_disposed) return;
    _opening = null;
    _refused = null;
    _wanted = null;
    _downloadNotice?.cancel();
    _url = _shown = url;
    _error = _behind = null;
    _broken = false;
    _hasSelectedText = false;
    if (_progress == 100) _progress = 0;
    if (_typed != null && url.host != _typed!.url.host) _typed = null;
    notifyListeners();
    _readHistory();
  }

  void _progressed(int percent) {
    if (_disposed) return;
    // Finished pages report 100 again as they change.
    if (_progress == 100 && percent == 100) return;
    _progress = percent.clamp(0, 100);
    notifyListeners();
  }

  void _finished(Uri url) {
    // Android says so of where a link was sent on to, though it's then
    // asked about, or refused, and the page stays as it was.
    if (_disposed || url == _opening || url == _refused) return;
    _url = _shown = url;
    _progress = 100;
    if (_error == null) _typed = _upgraded = null;
    notifyListeners();
    _readHistory();
    _readTitle();
  }

  void _moved(Uri url) {
    if (_disposed || url == _url) return;
    _url = _shown = url;
    notifyListeners();
    _readHistory();
    _readTitle();
  }

  void _failed(WebPageError error) {
    if (_disposed) return;
    final isKept = error.problem == WebPageProblem.notProven;
    final typed = _typed;
    if (typed != null &&
        error.problem == WebPageProblem.noSuchSite &&
        (error.url == null || error.url!.host == typed.url.host)) {
      _typed = null;
      unawaited(_open(_engine.results(typed.typed)));
      return;
    }
    final upgraded = _upgraded;
    if (error.problem == WebPageProblem.ended) {
      _page = _shown = null;
      _canGoBack = _canGoForward = false;
      _hasSelectedText = false;
      if (_wanted case final wanted?) {
        // It was the page before, which hung and kept this one from opening.
        unawaited(_open(wanted, again: true));
        return;
      }
    } else if (upgraded != null &&
        const {
          WebPageProblem.other,
          WebPageProblem.notProven,
        }.contains(error.problem) &&
        (error.url == null || error.url!.host == upgraded.host)) {
      // There's nothing at its https://, or somebody else's website.
      error = WebPageError(
        WebPageProblem.notSecure,
        url: error.url,
        description: error.description,
      );
    }
    _error = error;
    // The page before is still there if this one wasn't let in.
    _behind = isKept ? _shown : null;
    _broken = !isKept;
    if (isKept) _url = error.url ?? _url;
    _opening = null;
    _progress = 100;
    notifyListeners();
  }

  Future<bool> _asked(Uri? from, String message, {required bool asks}) async {
    // While web search is closed, there's nobody to answer.
    if (_disposed || _silenced || !_messages.hasListener) return false;
    final dialog = _dialog = PageDialog(
      site: from == null ? '' : siteOf(from),
      message: shortened(tidyText(message), _longestDialog).text,
      asks: asks,
      again: _messagesShown++ > 0,
    );
    _messages.add(dialog);
    try {
      return await dialog.answered;
    } finally {
      _dialog = null;
    }
  }

  Future<void> _readHistory() async {
    final page = _page;
    if (page == null) return;
    try {
      final back = await page.canGoBack();
      final forward = await page.canGoForward();
      if (_disposed || (back == _canGoBack && forward == _canGoForward)) {
        return;
      }
      _canGoBack = back;
      _canGoForward = forward;
      notifyListeners();
    } catch (_) {
      // Asked as the page closed.
    }
  }

  Future<void> _readTitle() async {
    try {
      final title = (await _page?.title())?.trim() ?? '';
      if (_disposed || title == _title) return;
      _title = title;
      notifyListeners();
    } catch (_) {
      // Asked as the page closed.
    }
  }
}

class _Listener implements WebPageListener {
  _Listener(this._browser);

  final BrowserViewModel _browser;

  @override
  bool mayOpen(Uri url) => _browser._mayOpen(url);

  @override
  void started(Uri url) => _browser._started(url);

  @override
  void progressed(int percent) => _browser._progressed(percent);

  @override
  void finished(Uri url) => _browser._finished(url);

  @override
  void moved(Uri url) => _browser._moved(url);

  @override
  void failed(WebPageError error) => _browser._failed(error);

  @override
  Future<bool> asked(Uri? from, String message, {required bool asks}) =>
      _browser._asked(from, message, asks: asks);
}

/// [url] as the address box shows it: without https:// or a lone / at the
/// end, and with letters that addresses spell out in codes, like %20, as
/// letters.
///
/// It starts with the website's own name, so a page can't pass for
/// another's: what an address can have before it, as in
/// `bank.com@other.site`, isn't shown. Codes for what can't be seen, or
/// turns letters around, stay codes.
String shortAddress(Uri url) {
  if (!url.isScheme('https') && !url.isScheme('http')) return url.toString();
  final site = siteOf(url);
  final rest = url.toString().replaceFirst(RegExp('^[^/]*//[^/?#]*'), '');
  if (rest == '/') return site;
  return site +
      rest.replaceAllMapped(RegExp('(?:%[0-9A-Fa-f]{2})+'), (codes) {
        final String letters;
        try {
          letters = Uri.decodeFull(codes[0]!);
        } on ArgumentError {
          return codes[0]!;
        } on FormatException {
          return codes[0]!;
        }
        return letters.contains(hiddenCharacters) ? codes[0]! : letters;
      });
}

/// The name of the website [url] is on, as it is: codes in it stay codes.
String siteOf(Uri url) => url.hasPort ? '${url.host}:${url.port}' : url.host;
