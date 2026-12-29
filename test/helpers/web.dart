import 'dart:async';

import 'package:lockin_z/ui/browser/web_page.dart';
import 'package:material_ui/material_ui.dart';

/// A web page that loads nothing: it reports loading what it's asked to at
/// once, keeps a history, and answers for [held] pictures and
/// [selectedText].
class FakeWebPage implements WebPage {
  FakeWebPage(this.listener);

  final WebPageListener listener;

  /// Every address opened, in order.
  final opened = <Uri>[];

  /// Whether pages finish loading by themselves; otherwise use [load].
  bool loads = true;

  /// The title pages get.
  String titles = 'A page';

  /// The picture held on the page, until asked for.
  HeldPicture? held;

  /// The text selected on the page, until it's taken.
  String selectedText = '';

  /// Whether the page answers when asked something: it doesn't while its
  /// scripts are stuck.
  bool answers = true;

  /// What it answers to everything instead, if anything.
  String? answer;

  /// Whether it was closed for good.
  bool closed = false;

  final _history = <Uri>[];
  var _at = -1;
  String? _title;

  /// Whether it's on the screen.
  bool _isShown = false;

  @override
  Widget view() => _FakeWebView(this, key: const ValueKey('web page'));

  @override
  Future<void> open(Uri url) async {
    opened.add(url);
    _history
      ..removeRange(_at + 1, _history.length)
      ..add(url);
    _at = _history.length - 1;
    if (loads) scheduleMicrotask(() => load(url));
  }

  /// Reports loading [url] from start to finish.
  void load(Uri url) {
    listener.started(url);
    listener.progressed(100);
    _title = titles;
    listener.finished(url);
  }

  /// Reports that [url] couldn't be shown.
  void fail(Uri url, WebPageProblem problem) {
    listener.started(url);
    listener.failed(WebPageError(problem, url: url));
    listener.finished(url);
  }

  /// Reports that [url] wasn't opened, as it couldn't prove it's the real
  /// website: the page before stays.
  void refuse(Uri url) {
    if (_at >= 0 && _history[_at] == url) _history.removeAt(_at--);
    listener.failed(WebPageError(WebPageProblem.notProven, url: url));
  }

  /// Also for a process that ends by itself, as when it takes too much
  /// memory.
  @override
  Future<void> end() async =>
      listener.failed(const WebPageError(WebPageProblem.ended));

  @override
  Future<void> close() async => closed = true;

  @override
  Future<void> goBack() async {
    if (_at <= 0) return;
    _at--;
    scheduleMicrotask(() => load(_history[_at]));
  }

  @override
  Future<void> goForward() async {
    if (_at >= _history.length - 1) return;
    _at++;
    scheduleMicrotask(() => load(_history[_at]));
  }

  var reloads = 0;

  @override
  Future<void> reload() async {
    reloads++;
    if (_at >= 0) scheduleMicrotask(() => load(_history[_at]));
  }

  @override
  Future<bool> canGoBack() async => _at > 0;

  @override
  Future<bool> canGoForward() async => _at < _history.length - 1;

  @override
  Future<String?> title() async => _title;

  @override
  Future<String> ask(String script) async {
    if (!answers) return Completer<String>().future;
    if (answer case final answer?) return answer;
    if (script == heldPictureScript) {
      final picture = held;
      held = null;
      if (picture == null) return '';
      return [picture.source, picture.name].map(Uri.encodeComponent).join(' ');
    }
    if (script == textSelectedScript) return selectedText.isEmpty ? '' : 'yes';
    final text = selectedText;
    selectedText = '';
    return Uri.encodeComponent(text);
  }

  @override
  Future<String?> userAgent() async => 'FakeBrowser/1';
}

/// Makes [FakeWebPage]s, keeping them for tests to drive.
class FakeWebPages {
  final made = <FakeWebPage>[];

  /// Whether pages made from now on finish loading by themselves.
  bool loads = true;

  FakeWebPage get last => made.last;

  WebPage call(WebPageListener listener) {
    final page = FakeWebPage(listener)..loads = loads;
    made.add(page);
    return page;
  }
}

/// As strict as a phone: a website that's shown somewhere can't be shown
/// elsewhere too, not even for a moment.
class _FakeWebView extends StatefulWidget {
  const _FakeWebView(this.page, {super.key});

  final FakeWebPage page;

  @override
  State<_FakeWebView> createState() => _FakeWebViewState();
}

class _FakeWebViewState extends State<_FakeWebView> {
  @override
  void initState() {
    super.initState();
    if (widget.page._isShown) {
      throw StateError('This website is still shown somewhere else.');
    }
    widget.page._isShown = true;
  }

  @override
  void dispose() {
    widget.page._isShown = false;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      const ColoredBox(color: Color(0xFFFFFFFF), child: SizedBox.expand());
}
