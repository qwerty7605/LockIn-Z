import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import 'open_ai.dart';

/// Why study with friends couldn't do something.
enum FriendsProblem {
  /// No server was built into the app.
  noServer,

  /// No internet, or the server didn't answer.
  offline,

  /// The name is empty, too long, or has a #.
  badName,

  /// Every number for that name is taken.
  nameFull,

  /// No one has that name and number.
  noOne,

  /// That's the user's own name and number.
  yourself,

  /// Too many friends, requests, or new names.
  tooMany,

  /// The server forgot the user, so they need to join again.
  signedOut,

  /// Anything else.
  failed,
}

class FriendsException implements Exception {
  const FriendsException(this.problem);

  final FriendsProblem problem;

  @override
  String toString() => 'FriendsException: ${problem.name}';
}

/// Talks to study with friends on the app's server (see `server/ai/`).
class FriendsApi {
  FriendsApi({Uri? server, http.Client Function()? newClient})
    : _server = server ?? OpenAi.configuredServer,
      _newClient = newClient ?? http.Client.new;

  final Uri? _server;
  final http.Client Function() _newClient;

  static const timeout = Duration(seconds: 20);

  bool get isSetUp => _server != null;

  /// Sends [body] to [path], or GETs it without one, with [token] if
  /// given, and returns the answer. Throws [FriendsException].
  Future<Map<String, Object?>> call(
    String path, {
    String? token,
    Map<String, Object?>? body,
  }) async {
    final server = _server;
    if (server == null) throw const FriendsException(FriendsProblem.noServer);
    final base = server.path.endsWith('/')
        ? server.path.substring(0, server.path.length - 1)
        : server.path;
    final uri = server.replace(path: '$base$path');
    final headers = {
      'Content-Type': 'application/json',
      'Authorization': ?(token == null ? null : 'Bearer $token'),
    };
    final client = _newClient();
    final http.Response response;
    try {
      response =
          await (body == null
                  ? client.get(uri, headers: headers)
                  : client.post(uri, headers: headers, body: jsonEncode(body)))
              .timeout(timeout);
    } on SocketException {
      throw const FriendsException(FriendsProblem.offline);
    } on TimeoutException {
      throw const FriendsException(FriendsProblem.offline);
    } on http.ClientException {
      throw const FriendsException(FriendsProblem.offline);
    } finally {
      client.close();
    }
    Object? json;
    try {
      json = jsonDecode(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const FriendsException(FriendsProblem.failed);
    }
    if (response.statusCode == 200 && json is Map<String, Object?>) {
      return json;
    }
    final code = switch (json) {
      {'error': {'code': final String code}} => code,
      _ => '',
    };
    throw FriendsException(switch (code) {
      'bad_name' => FriendsProblem.badName,
      'name_full' => FriendsProblem.nameFull,
      'no_one' => FriendsProblem.noOne,
      'yourself' => FriendsProblem.yourself,
      'too_many' => FriendsProblem.tooMany,
      'signed_out' => FriendsProblem.signedOut,
      _ => FriendsProblem.failed,
    });
  }
}
