import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:http/http.dart' as http;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../domain/models/outside_text.dart';
import 'picture_files.dart';

/// Thrown when a picture on a web page can't be brought in: it can't be
/// downloaded, or isn't a picture, or is too big.
class WebImageException implements Exception {
  const WebImageException(this.message);

  final String message;

  @override
  String toString() => 'WebImageException: $message';
}

/// Downloads pictures from web pages into files, for notebooks to keep.
class WebImages {
  /// Keeps the files in [directory], by default a folder the system may
  /// clear.
  WebImages({
    http.Client Function()? newClient,
    Future<Directory> Function()? directory,
  }) : _newClient = newClient ?? http.Client.new,
       _findDirectory =
           directory ??
           (() async =>
               Directory(p.join((await getTemporaryDirectory()).path, 'web')));

  /// The biggest picture taken, in bytes, as for files.
  static const maxBytes = PictureFiles.maxFileSize;

  static const _timeout = Duration(seconds: 30);

  final http.Client Function() _newClient;
  final Future<Directory> Function() _findDirectory;

  /// Emptied the first time, as what's left from before was kept already.
  late final Future<Directory> _directory = () async {
    final directory = await _findDirectory();
    if (await directory.exists()) await directory.delete(recursive: true);
    return directory.create(recursive: true);
  }();
  var _downloads = 0;

  /// Saves the picture at [source] into a file, and returns its path and a
  /// name for it. [source] is a web address, or the picture itself in a
  /// data: address, as a web page at [page] shows it. [userAgent] is the
  /// browser's, as some websites only answer browsers.
  ///
  /// Throws [WebImageException] if it can't.
  Future<({String path, String name})> download(
    String source, {
    Uri? page,
    String? userAgent,
  }) async {
    final url = Uri.tryParse(source.trim());
    if (url == null) throw const WebImageException('Not a web address');
    final ({Uint8List bytes, String? type}) picture;
    if (url.isScheme('data')) {
      picture = _decode(url);
    } else if (url.isScheme('https')) {
      // Not http, which anyone on the same Wi-Fi can read and change.
      // Android shows no pages from there either.
      picture = await _fetch(url, page: page, userAgent: userAgent);
    } else {
      throw WebImageException("Can't download ${url.scheme} addresses");
    }
    final name = nameFor(url, picture.type);
    // Each in its own folder, as two may have the same name.
    final folder = Directory(
      p.join((await _directory).path, '${_downloads++}'),
    );
    await folder.create();
    final file = File(p.join(folder.path, name));
    await file.writeAsBytes(picture.bytes, flush: true);
    return (path: file.path, name: name);
  }

  ({Uint8List bytes, String? type}) _decode(Uri url) {
    try {
      final data = UriData.fromUri(url);
      if (!data.mimeType.startsWith('image/')) {
        throw WebImageException('Not a picture: ${data.mimeType}');
      }
      final bytes = data.contentAsBytes();
      if (bytes.length > maxBytes) throw const WebImageException('Too big');
      return (bytes: bytes, type: data.mimeType);
    } on FormatException {
      throw const WebImageException('Not a picture');
    }
  }

  Future<({Uint8List bytes, String? type})> _fetch(
    Uri url, {
    Uri? page,
    String? userAgent,
  }) async {
    final client = _newClient();
    try {
      final request = http.Request('GET', url)
        ..headers.addAll({
          'Accept': 'image/avif,image/webp,image/apng,image/*,*/*;q=0.8',
          'User-Agent': ?userAgent,
          // As browsers do, so websites that only show their pictures on
          // their own pages answer.
          if (page != null && (page.isScheme('https') || page.isScheme('http')))
            'Referer': '${page.origin}/',
        });
      final response = await client.send(request).timeout(_timeout);
      if (response.statusCode != 200) {
        throw WebImageException('The website answered ${response.statusCode}');
      }
      final length = response.contentLength;
      if (length != null && length > maxBytes) {
        throw const WebImageException('Too big');
      }
      final type = response.headers['content-type']?.toLowerCase();
      // Some websites don't say what their pictures are.
      if (type != null &&
          !type.startsWith('image/') &&
          !type.startsWith('application/octet-stream') &&
          !type.startsWith('binary/')) {
        throw WebImageException('Not a picture: $type');
      }
      final bytes = BytesBuilder(copy: false);
      await for (final chunk in response.stream.timeout(_timeout)) {
        bytes.add(chunk);
        if (bytes.length > maxBytes) throw const WebImageException('Too big');
      }
      return (bytes: bytes.takeBytes(), type: type);
    } on TimeoutException {
      throw const WebImageException('The website took too long');
    } on http.ClientException catch (error) {
      throw WebImageException(error.message);
    } on IOException catch (error) {
      // Also what a Wi-Fi's sign-in page does to a safe connection.
      throw WebImageException('$error');
    } finally {
      client.close();
    }
  }

  /// A file name for the picture at [url] of [type]: its own if it has a
  /// picture's, or else "Web picture" with the type's extension.
  static String nameFor(Uri url, String? type) {
    final own = _ownName(url)
        .replaceAll(hiddenCharacters, '')
        .replaceAll(RegExp(r'[\\/:*?"<>|]'), '-')
        .trim();
    if (_extensions.contains(p.extension(own).toLowerCase()) &&
        own.length <= 100 &&
        !own.startsWith('.')) {
      return own;
    }
    final subtype = type?.split(';').first.trim().split('/').last;
    final extension = switch (subtype) {
      'jpeg' || 'jpg' || 'pjpeg' => '.jpg',
      'png' => '.png',
      'gif' => '.gif',
      'webp' => '.webp',
      'bmp' => '.bmp',
      'avif' => '.avif',
      'svg+xml' => '.svg',
      _ => '',
    };
    return 'Web picture$extension';
  }

  /// What the end of [url] calls the picture; empty if it doesn't.
  static String _ownName(Uri url) {
    try {
      return url.isScheme('data') ? '' : url.pathSegments.lastOrNull ?? '';
    } on FormatException {
      // In letters of another kind than addresses have.
      return '';
    } on ArgumentError {
      return '';
    }
  }

  static const _extensions = {
    '.jpg',
    '.jpeg',
    '.png',
    '.gif',
    '.webp',
    '.bmp',
    '.avif',
    '.svg',
  };
}
