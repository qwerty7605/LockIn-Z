import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lockin_z/data/services/plan_server.dart';
import 'package:lockin_z/domain/models/study_plan.dart';

import '../../helpers/sign_in_page.dart';

void main() {
  final pass = 'ab' * 32;
  final requests = <http.Request>[];
  setUp(requests.clear);

  HttpPlanServer server(FutureOr<http.Response> Function() answer) =>
      HttpPlanServer(
        server: Uri.parse('https://ai.example.test/study/'),
        newClient: () => MockClient((request) async {
          requests.add(request);
          return answer();
        }),
      );
  HttpPlanServer saying(Object? json, [int status = 200]) =>
      server(() => http.Response(jsonEncode(json), status));

  const trial = {'plan': 'trial', 'pdfs': 5, 'left': 5};
  final throwsProblem = {
    for (final problem in PlanProblem.values)
      problem: throwsA(
        isA<PlanException>().having((e) => e.problem, 'problem', problem),
      ),
  };

  test('asks what there is, and shows the pass if there is one', () async {
    final plans = saying({
      'on': true,
      'plans': [
        {'plan': 'basic', 'pdfs': 15},
      ],
      'yours': trial,
    });
    final overview = await plans.overview();
    expect(overview.isOn, isTrue);
    expect(overview.yours!.isTrial, isTrue);
    expect(requests.single.method, 'GET');
    expect(
      requests.single.url.toString(),
      'https://ai.example.test/study/v1/plans',
    );
    expect(requests.single.headers.containsKey('Authorization'), isFalse);

    await plans.overview(pass: pass);
    expect(requests.last.headers['Authorization'], 'Bearer $pass');
  });

  test('a Wi-Fi that wants a sign-in first counts as no internet', () async {
    final plans = HttpPlanServer(server: await signInPage());
    await expectLater(plans.overview(), throwsProblem[PlanProblem.offline]);
    await expectLater(
      plans.claim(shop: 'google', proof: 'paid'),
      throwsProblem[PlanProblem.offline],
    );
  });

  test('plans are off on servers that know nothing of them', () async {
    expect((await saying({'on': false}).overview()).isOn, isFalse);
    final old = saying({
      'error': {'message': 'Nothing here.', 'code': 'not_found'},
    }, 404);
    expect((await old.overview()).isOn, isFalse);
  });

  test('starts the free try with nothing but the fingerprint', () async {
    final given = await saying({'yours': trial, 'pass': pass})
        .startTrial('cd' * 32);
    expect((given.plan!.plan, given.pass), (StudyPlan.trial, pass));
    expect(requests.single.url.path, '/study/v1/plans/try');
    expect(jsonDecode(requests.single.body), {'device': 'cd' * 32});
  });

  test('shows a purchase, for the plan it refills', () async {
    final plans = saying({'yours': trial});
    final given = await plans.claim(shop: 'play', proof: 'token', pass: pass);
    expect((given!.plan!.plan, given.pass), (StudyPlan.trial, null));
    expect(requests.single.url.path, '/study/v1/plans/claim');
    expect(requests.single.headers['Authorization'], 'Bearer $pass');
    expect(jsonDecode(requests.single.body), {
      'shop': 'play',
      'proof': 'token',
    });
    expect(
      await saying({'wait': true}).claim(shop: 'play', proof: 'token'),
      isNull,
    );
  });

  test('takes nothing for a pass that is none', () async {
    for (final odd in [
      'short',
      '${'ab' * 32}\r\nX-Other: 1',
      'AB' * 32,
      7,
      null,
    ]) {
      final given = await saying({'yours': trial, 'pass': odd})
          .startTrial('cd' * 32);
      expect(given.pass, isNull, reason: '$odd');
    }
  });

  test("tells what's wrong", () async {
    Future<GivenPlan?> claim(PlanServer server) =>
        server.claim(shop: 'play', proof: 'token');
    for (final (code, status, problem) in [
      ('shop_silent', 503, PlanProblem.shopSilent),
      ('not_bought', 402, PlanProblem.notBought),
      ('plan_ended', 402, PlanProblem.notBought),
      ('no_plan', 402, PlanProblem.noPlan),
      ('too_often', 429, PlanProblem.tooOften),
      ('bad_request', 400, PlanProblem.failed),
      ('not_found', 404, PlanProblem.failed),
      ('no_limits', 500, PlanProblem.offline),
    ]) {
      await expectLater(
        claim(
          saying({
            'error': {'message': 'No', 'code': code},
          }, status),
        ),
        throwsProblem[problem]!,
        reason: code,
      );
    }
    // Cloudflare's own page, for instance.
    await expectLater(
      claim(server(() => http.Response('<html>', 502))),
      throwsProblem[PlanProblem.offline]!,
    );
    await expectLater(
      claim(server(() => http.Response('<html>', 200))),
      throwsProblem[PlanProblem.failed]!,
    );
    await expectLater(
      claim(saying(const [1, 2])),
      throwsProblem[PlanProblem.failed]!,
    );
    await expectLater(
      claim(server(() => throw const SocketException('No internet'))),
      throwsProblem[PlanProblem.offline]!,
    );
    await expectLater(
      server(() => throw http.ClientException('Closed')).overview(),
      throwsProblem[PlanProblem.offline]!,
    );
  });
}
