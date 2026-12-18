import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:webview_flutter/webview_flutter.dart';

/// A web page in the app, shown by the device's own browser engine: Android's
/// WebView, or WKWebView on iOS.
abstract interface class WebPage {
  /// The page on screen. Show it in one place at a time; showing it again
  /// later, elsewhere, shows the same page where it was.
  Widget view();

  Future<void> open(Uri url);
  Future<void> goBack();
  Future<void> goForward();
  Future<void> reload();
  Future<bool> canGoBack();
  Future<bool> canGoForward();
  Future<String?> title();

  /// Runs [script] in the page.
  Future<void> run(String script);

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

  /// The page's script for the app, [pageScript], sent [message].
  void messaged(String message);
}

/// Why a page couldn't be shown.
enum WebPageProblem {
  /// The device has no internet.
  offline,

  /// No website has that name.
  noSuchSite,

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

/// The name pages reach the app by, as `LockInZ.postMessage(text)`.
const pageChannel = 'LockInZ';

/// Added to every page, once: tells the app when a picture is held, so it
/// can offer to add it to a page instead of the browser's own menu, and
/// whether text is selected. Messages are JSON:
/// `{"type": "picture", "source": "...", "name": "..."}` and
/// `{"type": "selection", "selected": true}`.
const pageScript =
    '''
(function () {
  if (window.__lockInZ || !window.$pageChannel) return;
  window.__lockInZ = true;
  var channel = window.$pageChannel;
  function post(message) {
    try { channel.postMessage(JSON.stringify(message)); } catch (error) {}
  }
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
  document.addEventListener('contextmenu', function (event) {
    var picture = pictureAt(event);
    if (!picture) return;
    event.preventDefault();
    var source = picture.currentSrc || picture.src;
    var name = picture.alt || '';
    if (source.indexOf('blob:') !== 0) {
      post({type: 'picture', source: source, name: name});
      return;
    }
    // Only the page can read its own blob: pictures.
    fetch(source).then(function (response) {
      return response.blob();
    }).then(function (blob) {
      var reader = new FileReader();
      reader.onload = function () {
        post({type: 'picture', source: String(reader.result), name: name});
      };
      reader.readAsDataURL(blob);
    }).catch(function () {});
  }, true);
  // The app drags held pictures. Android's own drag of one would take the
  // finger away from the app.
  document.addEventListener('dragstart', function (event) {
    if (pictureAt(event)) event.preventDefault();
  }, true);
  var waiting;
  document.addEventListener('selectionchange', function () {
    clearTimeout(waiting);
    waiting = setTimeout(function () {
      var text = String(window.getSelection() || '');
      post({type: 'selection', selected: text.trim().length > 0});
    }, 100);
  });
})();
''';

/// Makes the page send the text selected in it as
/// `{"type": "text", "id": id, "text": "..."}`, and unselects it.
String selectedTextScript(int id) =>
    '''
(function () {
  var selection = window.getSelection();
  var text = String(selection || '');
  if (selection) selection.removeAllRanges();
  window.$pageChannel.postMessage(
    JSON.stringify({type: 'text', id: $id, text: text}));
})();
''';

/// What a page's script sent.
sealed class PageMessage {
  const PageMessage();

  /// Reads [message], or null if it isn't one of [pageScript]'s.
  static PageMessage? parse(String message) {
    final Object? json;
    try {
      json = jsonDecode(message);
    } on FormatException {
      return null;
    }
    return switch (json) {
      {'type': 'picture', 'source': final String source} => HeldPicture(
        source,
        name: switch (json['name']) {
          final String name => name.trim(),
          _ => '',
        },
      ),
      {'type': 'selection', 'selected': final bool selected} =>
        SelectionChanged(selected),
      {'type': 'text', 'id': final int id, 'text': final String text} =>
        SelectedText(id, text),
      _ => null,
    };
  }
}

/// A picture on the page was held.
class HeldPicture extends PageMessage {
  const HeldPicture(this.source, {this.name = '', this.page});

  /// Its web address, or the picture itself in a data: address.
  final String source;

  /// What the page calls it, if anything.
  final String name;

  /// The page it's on.
  final Uri? page;

  HeldPicture on(Uri? page) => HeldPicture(source, name: name, page: page);
}

/// Text was selected on the page, or unselected.
class SelectionChanged extends PageMessage {
  const SelectionChanged(this.selected);

  final bool selected;
}

/// The text selected on the page, asked for with [selectedTextScript].
class SelectedText extends PageMessage {
  const SelectedText(this.id, this.text);

  final int id;
  final String text;
}

/// A web page from webview_flutter.
class WebViewPage implements WebPage {
  WebViewPage(this._listener) {
    _controller
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..addJavaScriptChannel(
        pageChannel,
        onMessageReceived: (message) => _listener.messaged(message.message),
      )
      ..setNavigationDelegate(
        NavigationDelegate(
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
        ),
      );
  }

  final WebPageListener _listener;
  final _controller = WebViewController();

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
  Future<void> open(Uri url) => _controller.loadRequest(url);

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
  Future<void> run(String script) => _controller.runJavaScript(script);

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
    return error.errorType == WebResourceErrorType.hostLookup
        ? WebPageProblem.noSuchSite
        : WebPageProblem.other;
  }
}
