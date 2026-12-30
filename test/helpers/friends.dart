import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lockin_z/data/services/friends_api.dart';

/// A pretend friends server, for one user, keeping what it's sent.
class FakeFriendsServer {
  /// Study times sent, by request or down a live connection.
  final statuses = <Map<String, Object?>>[];

  /// The paths of the requests made.
  final paths = <String>[];

  /// Live connections open now.
  final sockets = <FakeLiveSocket>[];

  /// Everything sent down live connections.
  final liveSent = <Map<String, Object?>>[];

  /// When true, it can't keep live connections, like servers from before
  /// they were added.
  bool noLive = false;

  /// When true, it can't be reached.
  bool offline = false;

  final requests = <Map<String, Object?>>[];
  final accepted = <String>[];
  final removed = <String>[];

  /// What GET /v1/friends answers, beside `me`.
  Map<String, Object?> overview = {
    'friends': <Object?>[],
    'incoming': <Object?>[],
    'outgoing': <Object?>[],
  };

  Map<String, Object?> me = {'id': 'me', 'name': '', 'tag': '4821'};

  /// Names and codes others have, such as `mia#K27`.
  final taken = <String>{};

  /// When true, it gives everyone a number, like servers from before codes
  /// could be picked.
  bool ignoresCodes = false;

  /// When true, every call says the user is unknown.
  bool forgetsUser = false;

  FriendsApi api() => FriendsApi(
    server: Uri.parse('https://friends.example.test'),
    newClient: () => MockClient(_handle),
    connectLive: _connectLive,
  );

  Map<String, Object?> get _overview => {
    'me': {...me, ...?statuses.lastOrNull},
    ...overview,
  };

  /// Sends [message] down every open live connection.
  void push(Map<String, Object?> message) {
    for (final socket in [...sockets]) {
      socket.receive(message);
    }
  }

  Future<LiveSocket> _connectLive(Uri uri, Map<String, String> headers) async {
    if (uri.toString() != 'wss://friends.example.test/v1/friends/live') {
      throw const WebSocketException('Not upgraded', 404);
    }
    if (offline) throw const SocketException('No internet.');
    if (noLive) throw const WebSocketException('Not upgraded', 404);
    if (forgetsUser || headers['Authorization'] != 'Bearer secret') {
      throw const WebSocketException('Not upgraded', 401);
    }
    final socket = FakeLiveSocket._(this);
    sockets.add(socket);
    return socket;
  }

  Future<http.Response> _handle(http.Request request) async {
    if (offline) throw const SocketException('No internet.');
    paths.add(request.url.path);
    final body = request.body.isEmpty
        ? const <String, Object?>{}
        : jsonDecode(request.body) as Map<String, Object?>;
    http.Response json(Object? value, [int status = 200]) =>
        http.Response(jsonEncode(value), status);
    final path = request.url.path;
    http.Response setName(Map<String, Object?> answer) {
      final name = '${body['name']}'.trim();
      final tag = ignoresCodes ? me['tag'] : body['tag'] ?? me['tag'];
      if (taken.contains('${name.toLowerCase()}#$tag')) {
        return json({
          'error': {'code': 'tag_taken'},
        }, 409);
      }
      me = {...me, 'name': name, 'tag': tag};
      return json({...me, ...answer});
    }

    if (path == '/v1/friends/join') return setName({'token': 'secret'});
    if (forgetsUser || request.headers['Authorization'] != 'Bearer secret') {
      return json({
        'error': {'code': 'signed_out'},
      }, 401);
    }
    switch (path) {
      case '/v1/friends':
        return json(_overview);
      case '/v1/friends/name':
        return setName(const {});
      case '/v1/friends/status':
        statuses.add(body);
        return json({'saved': true});
      case '/v1/friends/request':
        requests.add(body);
        if (body['tag'] == '0000') {
          return json({
            'error': {'code': 'no_one'},
          }, 404);
        }
        return json({'sent': true});
      case '/v1/friends/accept':
        accepted.add('${body['id']}');
        return json({'friends': true});
      case '/v1/friends/remove':
        removed.add('${body['id']}');
        return json({'removed': true});
      default:
        return json({'removed': true});
    }
  }
}

/// A pretend live connection to [FakeFriendsServer].
class FakeLiveSocket implements LiveSocket {
  FakeLiveSocket._(this._server);

  final FakeFriendsServer _server;
  final _messages = StreamController<String>();

  @override
  int? closeCode;

  bool get isOpen => !_messages.isClosed;

  @override
  Stream<String> get messages => _messages.stream;

  /// The server sends [message].
  void receive(Map<String, Object?> message) {
    if (isOpen) _messages.add(jsonEncode(message));
  }

  @override
  void send(String text) {
    if (!isOpen) throw StateError('Closed.');
    final message = jsonDecode(text) as Map<String, Object?>;
    _server.liveSent.add(message);
    switch (message['type']) {
      case 'status':
        final status = {...message}..remove('type');
        _server.statuses.add(status);
        _server.push({
          'type': 'study',
          'study': {..._server.me, ...status},
        });
      case 'overview':
        receive({'type': 'overview', ..._server._overview});
    }
  }

  /// The server closes the connection, with [code].
  void drop([int? code]) {
    closeCode = code;
    _server.sockets.remove(this);
    unawaited(_messages.close());
  }

  @override
  Future<void> close() async => drop(1000);
}
