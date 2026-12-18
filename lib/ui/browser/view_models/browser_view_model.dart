import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../../../data/repositories/image_repository.dart';
import '../../../data/repositories/settings_repository.dart';
import '../../../domain/models/search_engine.dart';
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
/// leads to, beside the notes on tablets and over them on phones. Pictures
/// held on the website and text selected there can go onto a page.
class BrowserViewModel extends ChangeNotifier {
  BrowserViewModel({
    required SettingsRepository settingsRepository,
    required ImageRepository imageRepository,
    NewWebPage? newPage,
  }) : _settings = settingsRepository,
       _images = imageRepository,
       _newPage = newPage ?? WebViewPage.new {
    _loadEngine();
  }

  /// The most text that goes onto a page at once, in characters: about a
  /// page of it.
  static const maxText = 2000;

  /// How long after the page was asked for its selected text it's given
  /// up on.
  static const _textWait = Duration(seconds: 3);

  /// How long after a link that seemed to download a file a page must have
  /// started for it to have been a double tap instead.
  static const _downloadWait = Duration(seconds: 1);

  final SettingsRepository _settings;
  final ImageRepository _images;
  final NewWebPage _newPage;
  late final _listener = _Listener(this);

  SearchEngine _engine = SearchEngine.google;
  bool _enginePicked = false;
  WebPage? _page;
  Uri? _url;
  String _title = '';
  int _progress = 100;
  bool _canGoBack = false;
  bool _canGoForward = false;
  WebPageError? _error;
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
  Timer? _downloadNotice;

  final _held = StreamController<HeldPicture>.broadcast();
  final _notices = StreamController<({LinkNotice notice, Uri url})>.broadcast();
  final _textReplies = <int, Completer<String>>{};
  var _nextReply = 0;

  /// The website searches go to.
  SearchEngine get engine => _engine;

  /// Whether anything was searched for or opened yet. Until then there's no
  /// page to show.
  bool get started => _page != null;

  /// The page, once [started].
  WebPage? get page => _page;

  /// The address of the page shown.
  Uri? get url => _url;

  /// The title of the page shown, once it's loaded.
  String get title => _title;

  bool get isLoading => _progress < 100;

  /// How much of the page has loaded, from 0 to 1.
  double get progress => _progress / 100;

  bool get canGoBack => _canGoBack;
  bool get canGoForward => _canGoForward;

  /// Why the page couldn't be shown, until another is.
  WebPageError? get error => _error;

  /// Whether text is selected on the page, to put on a page of notes.
  bool get hasSelectedText => _hasSelectedText;

  /// What the address box shows: what was searched for on a page of
  /// results, or else the page's address without https://.
  String get address {
    final url = _url;
    if (url == null) return '';
    return _queryIn(url) ?? shortAddress(url);
  }

  /// Pictures held on the page, to offer to put on a page of notes.
  Stream<HeldPicture> get onPictureHeld => _held.stream;

  /// Links that weren't followed, to say why.
  Stream<({LinkNotice notice, Uri url})> get onLinkNotice => _notices.stream;

  /// Opens what was typed in the address box: the web address it is, or
  /// else a search for it.
  Future<void> submit(String typed) {
    final url = webAddressFor(typed, _engine);
    if (url == null) return Future.value();
    final text = typed.trim();
    final hasScheme = RegExp('^https?://', caseSensitive: false).hasMatch(text);
    _typed = hasScheme || _queryIn(url) != null
        ? null
        : (typed: text, url: url);
    return _open(url);
  }

  Future<void> goBack() async => _page?.goBack();

  Future<void> goForward() async => _page?.goForward();

  Future<void> reload() async {
    if (_page == null) return;
    _error = null;
    notifyListeners();
    await _page!.reload();
  }

  /// Opens the page that couldn't be shown again.
  Future<void> retry() async {
    final failed = _error?.url ?? _url;
    if (failed == null) return;
    await _open(failed);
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
  /// empty if there's none. Cut after [maxText] characters, with [cut] true.
  Future<({String text, bool cut})> takeSelectedText() async {
    final page = _page;
    if (page == null) return (text: '', cut: false);
    final id = _nextReply++;
    final reply = _textReplies[id] = Completer<String>();
    try {
      await page.run(selectedTextScript(id));
      final text = tidyText(await reply.future.timeout(_textWait));
      if (_hasSelectedText && !_disposed) {
        _hasSelectedText = false;
        notifyListeners();
      }
      return shortened(text, maxText);
    } on TimeoutException {
      return (text: '', cut: false);
    } finally {
      _textReplies.remove(id);
    }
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
    _held.close();
    _notices.close();
    super.dispose();
  }

  Future<void> _loadEngine() async {
    final saved = await _settings.searchEngine();
    // Picked meanwhile.
    if (_disposed || _enginePicked) return;
    _engine = saved;
    notifyListeners();
  }

  Future<void> _open(Uri url) async {
    final page = _page ??= _newPage(_listener);
    _error = null;
    _url = url;
    _title = '';
    _progress = 0;
    // Not a link. iOS asks about it as one, and Android about a download
    // it leads to, which a link there is then taken for.
    _opening = null;
    notifyListeners();
    await page.open(url);
  }

  /// What was searched for, if [url] is a page of results.
  String? _queryIn(Uri url) {
    for (final engine in [_engine, ...SearchEngine.values]) {
      final query = engine.queryIn(url);
      if (query != null) return query;
    }
    return null;
  }

  bool _mayOpen(Uri url) {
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
    _downloadNotice?.cancel();
    _url = url;
    _error = null;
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
    _url = url;
    _progress = 100;
    if (_error == null) _typed = null;
    notifyListeners();
    _readHistory();
    _readTitle();
  }

  void _moved(Uri url) {
    if (_disposed || url == _url) return;
    _url = url;
    notifyListeners();
    _readHistory();
    _readTitle();
  }

  void _failed(WebPageError error) {
    if (_disposed) return;
    final typed = _typed;
    if (typed != null &&
        error.problem == WebPageProblem.noSuchSite &&
        (error.url == null || error.url!.host == typed.url.host)) {
      _typed = null;
      unawaited(_open(_engine.results(typed.typed)));
      return;
    }
    _error = error;
    _progress = 100;
    notifyListeners();
  }

  void _messaged(String message) {
    if (_disposed) return;
    switch (PageMessage.parse(message)) {
      case final HeldPicture picture:
        _held.add(picture.on(_url));
      case SelectionChanged(:final selected):
        if (selected == _hasSelectedText) return;
        _hasSelectedText = selected;
        notifyListeners();
      case SelectedText(:final id, :final text):
        final reply = _textReplies[id];
        if (reply != null && !reply.isCompleted) reply.complete(text);
      case null:
        break;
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
  void messaged(String message) => _browser._messaged(message);
}

/// [url] as the address box shows it: without https:// or a lone / at the
/// end, and with letters that addresses spell out in codes, like %20, as
/// letters.
String shortAddress(Uri url) {
  var text = url.toString().replaceFirst(
    RegExp('^https?://', caseSensitive: false),
    '',
  );
  if (url.path == '/' && !url.hasQuery && !url.hasFragment) {
    text = text.substring(0, text.length - 1);
  }
  try {
    return Uri.decodeFull(text);
  } on ArgumentError {
    return text;
  } on FormatException {
    return text;
  }
}

/// [text] from a web page, tidied for a note: its lines as they were, without
/// runs of blank lines or spaces, or spaces at their ends.
String tidyText(String text) => text
    .replaceAll('\r\n', '\n')
    .replaceAll('\r', '\n')
    .replaceAll(RegExp('[\u200B\u200C\u200D\uFEFF]'), '')
    .replaceAll(RegExp('[\t\u00A0\u2007\u202F]'), ' ')
    .split('\n')
    .map((line) => line.replaceAll(RegExp(' {2,}'), ' ').trim())
    .join('\n')
    .replaceAll(RegExp('\n{3,}'), '\n\n')
    .trim();

/// [text], cut at the last space before [max] characters with … after it
/// if it's longer, and whether it was cut.
({String text, bool cut}) shortened(String text, int max) {
  if (text.length <= max) return (text: text, cut: false);
  final space = text.lastIndexOf(RegExp(r'\s'), max);
  final end = space > max ~/ 2 ? space : max;
  return (
    text: '${text.substring(0, math.min(end, max)).trimRight()}…',
    cut: true,
  );
}
