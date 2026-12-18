import 'dart:async';
import 'dart:convert';

import 'package:lockin_z/ui/browser/web_page.dart';
import 'package:material_ui/material_ui.dart';

/// A web page that loads nothing: it reports loading what it's asked to at
/// once, keeps a history, and answers for selected text with
/// [selectedText].
class FakeWebPage implements WebPage {
  FakeWebPage(this.listener);

  final WebPageListener listener;

  /// Every address opened, in order.
  final opened = <Uri>[];

  /// Every script run, in order.
  final scripts = <String>[];

  /// Whether pages finish loading by themselves; otherwise use [load].
  bool loads = true;

  /// The title pages get.
  String titles = 'A page';

  /// The text selected on the page, sent when asked for.
  String selectedText = '';

  /// Whether the page sends its selected text when asked.
  bool answersText = true;

  final _history = <Uri>[];
  var _at = -1;
  String? _title;

  @override
  Widget view() => const ColoredBox(
    key: ValueKey('web page'),
    color: Color(0xFFFFFFFF),
    child: SizedBox.expand(),
  );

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

  /// Sends what [pageScript] sends when [source] is held.
  void hold(String source, {String name = ''}) => listener.messaged(
    jsonEncode({'type': 'picture', 'source': source, 'name': name}),
  );

  /// Sends what [pageScript] sends when text is selected or unselected.
  void select(bool selected) => listener.messaged(
    jsonEncode({'type': 'selection', 'selected': selected}),
  );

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
  Future<void> run(String script) async {
    scripts.add(script);
    final asked = RegExp(r'id: (\d+)').firstMatch(script);
    if (asked == null || !answersText) return;
    final id = int.parse(asked.group(1)!);
    scheduleMicrotask(
      () => listener.messaged(
        jsonEncode({'type': 'text', 'id': id, 'text': selectedText}),
      ),
    );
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
