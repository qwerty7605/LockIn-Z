/// The websites web search can search with. Each shows its own page of
/// results, so no search service or key is needed. Stored by name, so
/// values can be added but never renamed.
enum SearchEngine {
  google('Google', 'www.google.com', '/search', 'q'),
  duckDuckGo('DuckDuckGo', 'duckduckgo.com', '/', 'q'),
  bing('Bing', 'www.bing.com', '/search', 'q'),
  wikipedia('Wikipedia', 'en.wikipedia.org', '/w/index.php', 'search');

  const SearchEngine(this.label, this.host, this.path, this.parameter);

  /// The name the user sees.
  final String label;

  final String host;
  final String path;

  /// Which part of the address holds what was searched for.
  final String parameter;

  /// The page of this website's results for [query].
  Uri results(String query) => Uri.https(host, path, {parameter: query});

  /// What was searched for, if [url] is a page of this website's results.
  String? queryIn(Uri url) {
    if (!url.isScheme('https') && !url.isScheme('http')) return null;
    if (_bare(url.host) != _bare(host) || url.path != path) return null;
    final query = url.queryParameters[parameter]?.trim();
    return query == null || query.isEmpty ? null : query;
  }

  /// [name]'s engine, or Google for anything else.
  static SearchEngine named(Object? name) => values.asNameMap()[name] ?? google;

  /// A website's name without www. or m. in front, which lead to the same
  /// place.
  static String _bare(String host) =>
      host.toLowerCase().replaceFirst(RegExp(r'^(www|m)\.'), '');
}

/// Where typing [typed] in the address box goes: the web address it is, or
/// else [engine]'s results for it. Null when it's blank.
Uri? webAddressFor(String typed, SearchEngine engine) {
  final text = typed.trim();
  if (text.isEmpty) return null;
  return webAddressIn(text) ?? engine.results(text);
}

/// The web address [text] is, with https:// added if it has none, or null
/// when it doesn't look like one. Without http:// or https://, only names
/// like example.com count, whose last part is letters. Some such names are
/// words, like node.js, so a name that leads nowhere is searched for
/// instead.
Uri? webAddressIn(String text) {
  if (text.isEmpty || text.contains(RegExp(r'\s'))) return null;
  final hasScheme = RegExp(r'^https?://', caseSensitive: false).hasMatch(text);
  final url = Uri.tryParse(hasScheme ? text : 'https://$text');
  if (url == null || url.host.isEmpty) return null;
  if (hasScheme) return url;
  if (url.userInfo.isNotEmpty) return null;
  final labels = url.host.split('.');
  if (labels.length < 2 || labels.any((label) => label.isEmpty)) return null;
  return RegExp(r'^[a-z]{2,}$').hasMatch(labels.last) ? url : null;
}
