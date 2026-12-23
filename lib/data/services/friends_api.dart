import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../domain/models/outside_values.dart';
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

  /// The code isn't 3 to 5 letters or digits.
  badCode,

  /// Someone else has that name and code.
  codeTaken,

  /// No one has that name and code.
  noOne,

  /// That's the user's own name and code.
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

/// A live connection to study with friends, down which the server sends
/// changes as they happen (see `server/ai/src/friends.js`).
abstract interface class LiveSocket {
  /// What the server sends; done once the connection closes.
  Stream<String> get messages;

  /// Why the connection closed, once [messages] is done.
  int? get closeCode;

  void send(String text);

  Future<void> close();
}

/// Opens a WebSocket to [uri] with [headers].
typedef LiveConnect =
    Future<LiveSocket> Function(Uri uri, Map<String, String> headers);

/// Talks to study with friends on the app's server (see `server/ai/`).
class FriendsApi {
  FriendsApi({
    Uri? server,
    http.Client Function()? newClient,
    LiveConnect? connectLive,
  }) : _server = server ?? OpenAi.configuredServer,
       _newClient = newClient ?? http.Client.new,
       _connectLive = connectLive ?? _IoLiveSocket.connect;

  final Uri? _server;
  final http.Client Function() _newClient;
  final LiveConnect _connectLive;

  static const timeout = Duration(seconds: 20);

  /// How often a live connection checks the server's still there.
  static const keepAliveEvery = Duration(seconds: 25);

  /// How the server closes a live connection when it doesn't know the user.
  static const signedOutCode = 4001;

  bool get isSetUp => _server != null;

  /// [path] on the server. Throws [FriendsException] if there's none.
  Uri _uri(String path) {
    final server = _server;
    if (server == null) throw const FriendsException(FriendsProblem.noServer);
    final base = server.path.endsWith('/')
        ? server.path.substring(0, server.path.length - 1)
        : server.path;
    return server.replace(path: '$base$path');
  }

  /// Opens a live connection with [token], or returns null if the server
  /// can't keep one, as servers from before they were added can't. Throws
  /// [FriendsException].
  Future<LiveSocket?> openLive(String token) async {
    final uri = _uri('/v1/friends/live');
    try {
      return await _connectLive(
        uri.replace(scheme: uri.scheme == 'http' ? 'ws' : 'wss'),
        {'Authorization': 'Bearer $token'},
      );
    } on WebSocketException catch (error) {
      if (error.httpStatusCode == 401) {
        throw const FriendsException(FriendsProblem.signedOut);
      }
      return null;
    } on SocketException {
      throw const FriendsException(FriendsProblem.offline);
    } on HttpException {
      throw const FriendsException(FriendsProblem.offline);
    } on TimeoutException {
      throw const FriendsException(FriendsProblem.offline);
    }
  }

  /// Sends [body] to [path], or GETs it without one, with [token] if
  /// given, and returns the answer. Throws [FriendsException].
  Future<Map<String, Object?>> call(
    String path, {
    String? token,
    Map<String, Object?>? body,
  }) async {
    final uri = _uri(path);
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
      json = safeJson(jsonDecode(utf8.decode(response.bodyBytes)));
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
      'bad_tag' => FriendsProblem.badCode,
      'tag_taken' => FriendsProblem.codeTaken,
      'no_one' => FriendsProblem.noOne,
      'yourself' => FriendsProblem.yourself,
      'too_many' => FriendsProblem.tooMany,
      'signed_out' => FriendsProblem.signedOut,
      _ => FriendsProblem.failed,
    });
  }
}

/// A [LiveSocket] on `dart:io`'s WebSocket, which Android and iOS both have.
class _IoLiveSocket implements LiveSocket {
  _IoLiveSocket(this._socket);

  static Future<LiveSocket> connect(
    Uri uri,
    Map<String, String> headers,
  ) async {
    final opening = WebSocket.connect(uri.toString(), headers: headers);
    final WebSocket socket;
    try {
      socket = await opening.timeout(FriendsApi.timeout);
    } on TimeoutException {
      // Close it if it opens after all.
      unawaited(opening.then((late) => late.close(), onError: (Object _) {}));
      rethrow;
    }
    // Pings find a dropped connection, and closing it then lets the app
    // open a new one.
    socket.pingInterval = FriendsApi.keepAliveEvery;
    return _IoLiveSocket(socket);
  }

  final WebSocket _socket;

  @override
  late final Stream<String> messages = _socket.where(
    (message) => message is String,
  ).cast<String>();

  @override
  int? get closeCode => _socket.closeCode;

  @override
  void send(String text) => _socket.add(text);

  @override
  Future<void> close() => _socket.close(WebSocketStatus.normalClosure);
}
