import 'dart:typed_data';

import 'package:http/http.dart' as http;

/// Thrown when Google Fonts has no font of that name.
class NoSuchFontException implements Exception {
  const NoSuchFontException(this.name);

  final String name;

  @override
  String toString() => 'NoSuchFontException: $name';
}

/// Downloads fonts from Google Fonts, which needs no account or key. It's
/// asked only for the font's name.
class GoogleFonts {
  GoogleFonts({http.Client Function()? newClient})
    : _newClient = newClient ?? http.Client.new;

  final http.Client Function() _newClient;

  static const _timeout = Duration(seconds: 30);

  /// The font file of [name]'s regular style. With [onlyFor], it has only
  /// that text's characters, which makes it tiny.
  Future<Uint8List> download(String name, {String? onlyFor}) async {
    final client = _newClient();
    try {
      final styles = await client
          .get(
            Uri.https('fonts.googleapis.com', '/css2', {
              'family': name,
              'text': ?onlyFor,
            }),
            // Browsers get a format of their own; others get .ttf files.
            headers: const {'User-Agent': 'LockInZ'},
          )
          .timeout(_timeout);
      if (styles.statusCode == 400) throw NoSuchFontException(name);
      _check(styles);
      final url = RegExp(r'url\((https://fonts\.gstatic\.com/[^)]+)\)')
          .firstMatch(styles.body)
          ?.group(1);
      if (url == null) throw NoSuchFontException(name);
      final file = await client.get(Uri.parse(url)).timeout(_timeout);
      _check(file);
      return file.bodyBytes;
    } finally {
      client.close();
    }
  }

  static void _check(http.Response response) {
    if (response.statusCode != 200) {
      throw http.ClientException(
        'Google Fonts answered ${response.statusCode}',
        response.request?.url,
      );
    }
  }
}
