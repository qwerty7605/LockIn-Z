import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../domain/models/outside_values.dart';
import '../../domain/models/study_plan.dart';
import 'open_ai.dart';

/// Why something about plans couldn't be done.
enum PlanProblem {
  /// No internet, or the server didn't answer.
  offline,

  /// The server couldn't ask the shop about a purchase. Trying later helps.
  shopSilent,

  /// The shop doesn't know the purchase, gave its money back, or it's over.
  notBought,

  /// A refill was bought without a plan it could be for.
  noPlan,

  /// Too many tries from this network today.
  tooOften,

  /// Anything else.
  failed,
}

class PlanException implements Exception {
  const PlanException(this.problem);

  final PlanProblem problem;

  @override
  String toString() => 'PlanException: ${problem.name}';
}

/// What the server gives for a free try or a purchase: the plan, and the pass
/// to use it with if the app needs a new one.
typedef GivenPlan = ({MyPlan? plan, String? pass});

/// Where the app asks about plans.
///
/// A pass is a long random word that stands for a plan. It's all there is to
/// show who paid, so it's kept like a password.
abstract interface class PlanServer {
  bool get isSetUp;

  /// Whether plans count, what there is, and what's behind [pass]. Throws
  /// [PlanException].
  Future<PlansOverview> overview({String? pass});

  /// Starts the free try of the device with this [fingerprint], or goes on
  /// with it. Throws [PlanException].
  Future<GivenPlan> startTrial(String fingerprint);

  /// Shows the [proof] of a purchase in [shop], for the plan behind [pass] if
  /// it's a refill. Returns null while it isn't paid yet. Throws
  /// [PlanException].
  Future<GivenPlan?> claim({
    required String shop,
    required String proof,
    String? pass,
  });
}

/// Whether [text] can be a pass, or a device's fingerprint.
bool isSecretWord(String text) => _secretWord.hasMatch(text);
final _secretWord = RegExp(r'^[0-9a-f]{64}$');

/// Plans on the app's server (see `server/ai/src/plan_requests.js`).
class HttpPlanServer implements PlanServer {
  HttpPlanServer({Uri? server, http.Client Function()? newClient})
    : _server = server ?? OpenAi.configuredServer,
      _newClient = newClient ?? http.Client.new;

  final Uri? _server;
  final http.Client Function() _newClient;

  static const timeout = Duration(seconds: 20);

  @override
  bool get isSetUp => _server != null;

  @override
  Future<PlansOverview> overview({String? pass}) async =>
      PlansOverview.fromJson(await _call('', pass: pass));

  @override
  Future<GivenPlan> startTrial(String fingerprint) async =>
      _given(await _call('/try', body: {'device': fingerprint}));

  @override
  Future<GivenPlan?> claim({
    required String shop,
    required String proof,
    String? pass,
  }) async {
    final answer = await _call(
      '/claim',
      pass: pass,
      body: {'shop': shop, 'proof': proof},
    );
    return answer['wait'] == true ? null : _given(answer);
  }

  static GivenPlan _given(Map<String, Object?> json) => (
    plan: MyPlan.fromJson(json['yours']),
    pass: switch (json['pass']) {
      final String pass when isSecretWord(pass) => pass,
      _ => null,
    },
  );

  /// Sends [body] to [path] of the plans, or GETs it without one. Throws
  /// [PlanException].
  Future<Map<String, Object?>> _call(
    String path, {
    String? pass,
    Map<String, Object?>? body,
  }) async {
    final server = _server;
    if (server == null) throw const PlanException(PlanProblem.failed);
    final folder = server.path.endsWith('/')
        ? server.path.substring(0, server.path.length - 1)
        : server.path;
    final uri = server.replace(path: '$folder/v1/plans$path');
    final headers = {
      'Content-Type': 'application/json',
      'Authorization': ?(pass == null ? null : 'Bearer $pass'),
    };
    final client = _newClient();
    final http.Response response;
    try {
      response =
          await (body == null
                  ? client.get(uri, headers: headers)
                  : client.post(uri, headers: headers, body: jsonEncode(body)))
              .timeout(timeout);
    } on IOException {
      // Also what a Wi-Fi's sign-in page does to a safe connection.
      throw const PlanException(PlanProblem.offline);
    } on TimeoutException {
      throw const PlanException(PlanProblem.offline);
    } on http.ClientException {
      throw const PlanException(PlanProblem.offline);
    } finally {
      client.close();
    }
    Object? json;
    try {
      json = safeJson(jsonDecode(utf8.decode(response.bodyBytes)));
    } on FormatException {
      json = null;
    }
    if (response.statusCode == 200 && json is Map<String, Object?>) {
      return json;
    }
    // Servers from before there were plans know nothing of them.
    if (response.statusCode == 404 && body == null) return const {};
    throw PlanException(switch (json) {
      {'error': {'code': 'shop_silent'}} => PlanProblem.shopSilent,
      {'error': {'code': 'not_bought' || 'plan_ended'}} =>
        PlanProblem.notBought,
      {'error': {'code': 'no_plan'}} => PlanProblem.noPlan,
      {'error': {'code': 'too_often'}} => PlanProblem.tooOften,
      // Busy or being worked on, most likely.
      _ when response.statusCode >= 500 => PlanProblem.offline,
      _ => PlanProblem.failed,
    });
  }
}
