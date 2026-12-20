import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lockin_z/data/services/friends_api.dart';

/// A pretend friends server, for one user, keeping what it's sent.
class FakeFriendsServer {
  final statuses = <Map<String, Object?>>[];
  final requests = <Map<String, Object?>>[];
  final accepted = <String>[];

  /// What GET /v1/friends answers, beside `me`.
  Map<String, Object?> overview = {
    'friends': <Object?>[],
    'incoming': <Object?>[],
    'outgoing': <Object?>[],
  };

  Map<String, Object?> me = {'id': 'me', 'name': '', 'tag': '4821'};

  /// When true, every call says the user is unknown.
  bool forgetsUser = false;

  FriendsApi api() => FriendsApi(
    server: Uri.parse('https://friends.example.test'),
    newClient: () => MockClient(_handle),
  );

  Future<http.Response> _handle(http.Request request) async {
    final body = request.body.isEmpty
        ? const <String, Object?>{}
        : jsonDecode(request.body) as Map<String, Object?>;
    http.Response json(Object? value, [int status = 200]) =>
        http.Response(jsonEncode(value), status);
    final path = request.url.path;
    if (path == '/v1/friends/join') {
      me = {...me, 'name': body['name']};
      return json({...me, 'token': 'secret'});
    }
    if (forgetsUser || request.headers['Authorization'] != 'Bearer secret') {
      return json({
        'error': {'code': 'signed_out'},
      }, 401);
    }
    switch (path) {
      case '/v1/friends':
        return json({
          'me': {...me, ...?statuses.lastOrNull},
          ...overview,
        });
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
      default:
        return json({'removed': true});
    }
  }
}
