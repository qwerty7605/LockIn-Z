import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';
import 'package:webview_flutter_android/webview_flutter_android.dart';

/// A web page in the app, shown by the device's own browser engine: Android's
/// WebView, or WKWebView on iOS.
abstract interface class WebPage {
  /// The page on screen. Show it in one place at a time; showing it again
  /// later, elsewhere, shows the same page where it was.
  Widget view();

  Future<void> open(Uri url);

  /// Ends what the page is doing, like its scripts and sound, once it isn't
  /// shown again.
  Future<void> close();

  /// Ends a page that no longer answers, which can't show another either.
  /// It then has [WebPageProblem.ended].
  Future<void> end();

  Future<void> goBack();
  Future<void> goForward();
  Future<void> reload();
  Future<bool> canGoBack();
  Future<bool> canGoForward();
  Future<String?> title();

  /// What [script] comes to in the page, as text; empty if it's nothing.
  /// The page may never answer.
  Future<String> ask(String script);

  /// What the browser calls itself to websites.
  Future<String?> userAgent();
}

/// Makes a web page that reports to [listener].
typedef NewWebPage = WebPage Function(WebPageListener listener);

/// Hears what a web page reports as it loads and is used.
abstract interface class WebPageListener {
  /// Whether the page may go to [url], where a link leads.
  bool mayOpen(Uri url);

  /// A new page started loading.
  void started(Uri url);

  /// How much of the page has loaded, from 0 to 100.
  void progressed(int percent);

  /// The page finished loading.
  void finished(Uri url);

  /// The page's address changed, also without loading a new page.
  void moved(Uri url);

  /// The page couldn't be shown.
  void failed(WebPageError error);

  /// The page, or one shown in it, at [from], says [message] and waits for
  /// the user. If it [asks], the answer is whether they agree.
  Future<bool> asked(Uri? from, String message, {required bool asks});
}

/// A message a web page shows by itself, and waits for the user to answer.
class PageDialog {
  PageDialog({
    required this.site,
    required this.message,
    required this.asks,
    required this.again,
  });

  /// The website it's from.
  final String site;

  final String message;

  /// Whether the page wants a yes or no.
  final bool asks;

  /// Whether pages said something before this too, so the user may want
  /// them to stop.
  final bool again;

  final _answer = Completer<bool>();

  Future<bool> get answered => _answer.future;

  void answer(bool agrees) {
    if (!_answer.isCompleted) _answer.complete(agrees);
  }
}

/// Why a page couldn't be shown.
enum WebPageProblem {
  /// The device has no internet.
  offline,

  /// No website has that name.
  noSuchSite,

  /// The website has no https, so others on the same Wi-Fi could read or
  /// change what it shows.
  notSecure,

  /// The website can't prove it's the real one.
  notProven,

  /// The page's own process ended: it crashed, hung or took too much
  /// memory, or the device needed that. The [WebPage] can't show anything
  /// again.
  ended,

  other,
}

class WebPageError {
  const WebPageError(this.problem, {this.url, this.description = ''});

  final WebPageProblem problem;

  /// The page that couldn't be shown, if known.
  final Uri? url;

  /// What the browser engine said, for reports.
  final String description;
}

/// Added to every page, once: notes which picture is held, for the app to
/// ask with [heldPictureScript], and keeps the browser's own menu and drag
/// away from pictures.
///
/// Pages can change or fake anything a script does in them. They can't send
/// the app anything by themselves, though: they only answer, and what they
/// answer is as untrusted as the page.
const pageScript = '''
(function () {
  if (window.__lockInZ) return;
  var noted = window.__lockInZ = {held: null};
  function pictureAt(event) {
    var found = document.elementsFromPoint
      ? document.elementsFromPoint(event.clientX, event.clientY)
      : [event.target];
    for (var i = 0; i < found.length; i++) {
      var element = found[i];
      if (element instanceof HTMLImageElement &&
          (element.currentSrc || element.src)) {
        return element;
      }
    }
    return null;
  }
  document.addEventListener('touchstart', function () {
    noted.held = null;
  }, {capture: true, passive: true});
  document.addEventListener('contextmenu', function (event) {
    var picture = pictureAt(event);
    if (!picture) return;
    event.preventDefault();
    var source = picture.currentSrc || picture.src;
    var name = picture.alt || '';
    if (source.indexOf('blob:') !== 0) {
      noted.held = {source: source, name: name};
      return;
    }
    // Only the page can read its own blob: pictures.
    fetch(source).then(function (response) {
      return response.blob();
    }).then(function (blob) {
      var reader = new FileReader();
      reader.onload = function () {
        noted.held = {source: String(reader.result), name: name};
      };
      reader.readAsDataURL(blob);
    }).catch(function () {});
  }, true);
  // The app drags held pictures. Android's own drag of one would take the
  // finger away from the app.
  document.addEventListener('dragstart', function (event) {
    if (pictureAt(event)) event.preventDefault();
  }, true);
})();
''';

/// The longest answer a page may give, in characters: a picture of some
/// 8 MB, written out. Android copies answers a few times over, and closes
/// the app when it runs out of room for one.
const _longestAnswer = 12 * 1000 * 1000;

/// A script that answers with [parts], pieces of script that come to text,
/// if [when] holds, and with nothing otherwise, or if that's too long. Each
/// part is written as in addresses, without halves of emoji, which that
/// can't write, and with spaces in between.
///
/// Nothing a page changes gets around the length: joining with '' always
/// makes a plain text, whose length can't be faked.
String _answerScript({required String when, required List<String> parts}) =>
    '''
(function () {
  try {
    if (!($when)) return '';
    var write = function (text) {
      return encodeURIComponent(('' + text).replace(/[\\ud800-\\udfff]/gu, ''));
    };
    var answer = '' + ${parts.map((part) => 'write($part)').join(" + ' ' + ")};
    return answer.length > $_longestAnswer ? '' : answer;
  } catch (error) {
    return '';
  }
})()
''';

/// Asks which picture is held, once for each hold. See [HeldPicture.read].
final heldPictureScript = _answerScript(
  when:
      'window.__lockInZ && window.__lockInZ.held && '
      '(window.__lockInZ.last = window.__lockInZ.held) && '
      '!(window.__lockInZ.held = null)',
  parts: [
    'window.__lockInZ.last.source',
    "('' + window.__lockInZ.last.name).substring(0, 300)",
  ],
);

/// Asks whether text is selected: the answer is empty if not.
final textSelectedScript = _answerScript(
  when:
      '!window.getSelection().isCollapsed && '
      "('' + window.getSelection()).trim()",
  parts: ["'yes'"],
);

/// Asks for the text selected, or the first [most] characters of it, and
/// unselects it. See [readText].
String selectedTextScript(int most) => _answerScript(
  when:
      "(window.__lockInZText = '' + window.getSelection()) && "
      '!window.getSelection().removeAllRanges()',
  parts: ['window.__lockInZText.substring(0, $most)'],
);

/// The text in a page's [answer]; empty if there's none.
String readText(String? answer) {
  try {
    return Uri.decodeComponent(answer ?? '');
  } on ArgumentError {
    return '';
  } on FormatException {
    return '';
  }
}

/// A picture held on a page.
class HeldPicture {
  const HeldPicture(this.source, {this.name = '', this.page});

  /// The one in [answer], what the page at [page] answered to
  /// [heldPictureScript]; null if there's none.
  static HeldPicture? read(String? answer, {Uri? page}) {
    final parts = (answer ?? '').split(' ');
    final source = readText(parts.first);
    if (source.isEmpty) return null;
    return HeldPicture(
      source,
      name: parts.length == 2 ? readText(parts.last).trim() : '',
      page: page,
    );
  }

  /// Its web address, or the picture itself in a data: address.
  final String source;

  /// What the page calls it, if anything.
  final String name;

  /// The page it's on.
  final Uri? page;
}

/// A web page from webview_flutter.
class WebViewPage implements WebPage {
  WebViewPage(this._listener) {
    _ready = _setUp();
  }

  /// For WebPageGuard.kt.
  static const _guardChannel = MethodChannel('lockin_z/web_page');

  final WebPageListener _listener;
  final _controller = WebViewController();

  /// When a page can be opened.
  late final Future<void> _ready;

  Future<void> _setUp() async {
    final android = switch (_controller.platform) {
      final AndroidWebViewController android => android,
      _ => null,
    };
    await Future.wait([
      // Web pages get nothing of the device's: not its files, the app's own
      // included, and not where it is. Its camera and microphone, and
      // picking files, are refused unless an app sets them up.
      ?android?.setAllowFileAccess(false),
      ?android?.setAllowContentAccess(false),
      ?android?.setGeolocationEnabled(false),
      _controller.setJavaScriptMode(JavaScriptMode.unrestricted),
      _controller.setOnJavaScriptAlertDialog(
        (request) => _asked(request.url, request.message, asks: false),
      ),
      _controller.setOnJavaScriptConfirmDialog(
        (request) => _asked(request.url, request.message, asks: true),
      ),
      // Boxes that ask for something to be typed are for passwords, mostly
      // by pages that want to steal them. They get no answer.
      _controller.setOnJavaScriptTextInputDialog((_) async => ''),
      _controller.setNavigationDelegate(_navigation()),
    ]);
    if (android != null) {
      // Before the first page opens, as Android takes messages in order.
      unawaited(_guard(WeakReference(this), android.webViewIdentifier));
    }
  }

  /// Has WebPageGuard.kt keep the page known as [identifier] from harming
  /// the app, and says so once it has ended. Holds on to [page] only
  /// weakly, as that may never come.
  static Future<void> _guard(
    WeakReference<WebViewPage> page,
    int identifier,
  ) async {
    try {
      await _guardChannel.invokeMethod<void>('guard', identifier);
      page.target?._listener.failed(const WebPageError(WebPageProblem.ended));
    } on PlatformException catch (error, stackTrace) {
      // Pages open all the same.
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stackTrace,
          library: 'web search',
        ),
      );
    }
  }

  Future<bool> _asked(String from, String message, {required bool asks}) =>
      _listener.asked(Uri.tryParse(from), message, asks: asks);

  NavigationDelegate _navigation() => NavigationDelegate(
    onNavigationRequest: (request) {
      // Frames in the page load what it shows.
      if (!request.isMainFrame) return NavigationDecision.navigate;
      final url = Uri.tryParse(request.url);
      return url != null && _listener.mayOpen(url)
          ? NavigationDecision.navigate
          : NavigationDecision.prevent;
    },
    onPageStarted: (url) {
      _addScript();
      _report(url, _listener.started);
    },
    onProgress: (percent) {
      // As early as the page can take it.
      _addScript();
      _listener.progressed(percent);
    },
    onPageFinished: (url) {
      _addScript();
      _report(url, _listener.finished);
    },
    onUrlChange: (change) {
      final url = change.url;
      if (url != null) _report(url, _listener.moved);
    },
    // Elsewhere it's an error like the others.
    onSslAuthError: _controller.platform is AndroidWebViewController
        ? (error) {
            unawaited(error.cancel());
            _listener.failed(
              WebPageError(
                WebPageProblem.notProven,
                url: switch (error.platform) {
                  final AndroidSslAuthError android => Uri.tryParse(
                    android.url,
                  ),
                  _ => null,
                },
                description: error.platform.description,
              ),
            );
          }
        : null,
    onWebResourceError: (error) {
      // A picture or such that's missing from the page.
      if (error.isForMainFrame == false) return;
      _listener.failed(
        WebPageError(
          _problemOf(error),
          url: Uri.tryParse(error.url ?? ''),
          description: error.description,
        ),
      );
    },
  );

  @override
  Widget view() => WebViewWidget(
    controller: _controller,
    // The page gets every touch at once, so holding and selecting feel as
    // in a browser.
    gestureRecognizers: {
      Factory<OneSequenceGestureRecognizer>(EagerGestureRecognizer.new),
    },
  );

  @override
  Future<void> open(Uri url) async {
    await _ready;
    await _controller.loadRequest(url);
  }

  @override
  Future<void> close() => _controller.loadRequest(Uri.parse('about:blank'));

  @override
  Future<void> end() async {
    // WebKit gives the next page a process of its own.
    if (_controller.platform case final AndroidWebViewController android) {
      await _guardChannel.invokeMethod<void>('end', android.webViewIdentifier);
    }
  }

  @override
  Future<void> goBack() => _controller.goBack();

  @override
  Future<void> goForward() => _controller.goForward();

  @override
  Future<void> reload() => _controller.reload();

  @override
  Future<bool> canGoBack() => _controller.canGoBack();

  @override
  Future<bool> canGoForward() => _controller.canGoForward();

  @override
  Future<String?> title() => _controller.getTitle();

  @override
  Future<String> ask(String script) async {
    final answer = await _controller.runJavaScriptReturningResult(script);
    if (answer is! String) return '';
    // Android gives texts in quotes, which answers have none of.
    return answer.length > 1 && answer.startsWith('"') && answer.endsWith('"')
        ? answer.substring(1, answer.length - 1)
        : answer;
  }

  @override
  Future<String?> userAgent() => _controller.getUserAgent();

  /// Adds [pageScript] to the page, which takes it once. Pages between
  /// documents, or blank, may refuse.
  void _addScript() => unawaited(
    _controller.runJavaScript(pageScript).catchError((Object _) {}),
  );

  static void _report(String url, void Function(Uri url) report) {
    final parsed = Uri.tryParse(url);
    if (parsed != null) report(parsed);
  }

  static WebPageProblem _problemOf(WebResourceError error) {
    final said = error.description.toUpperCase();
    if (said.contains('INTERNET_DISCONNECTED') ||
        said.contains('NETWORK_CHANGED') ||
        said.contains('NOT CONNECTED TO THE INTERNET')) {
      return WebPageProblem.offline;
    }
    if (said.contains('CLEARTEXT') || said.contains('TRANSPORT SECURITY')) {
      return WebPageProblem.notSecure;
    }
    if (said.contains('CERT')) return WebPageProblem.notProven;
    return switch (error.errorType) {
      WebResourceErrorType.hostLookup => WebPageProblem.noSuchSite,
      WebResourceErrorType.webContentProcessTerminated => WebPageProblem.ended,
      _ => WebPageProblem.other,
    };
  }
}
