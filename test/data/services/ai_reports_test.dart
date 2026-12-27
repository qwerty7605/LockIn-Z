import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lockin_z/data/services/ai_reports.dart';
import 'package:lockin_z/domain/models/ai_report.dart';

void main() {
  final report = AiReport(
    work: AiWork.summary,
    fault: AiFault.wrong,
    text: ' Plants eat rocks. ',
    words: "They don't",
  );

  Future<AiReportResult> sendTo(
    Future<http.Response> Function(http.Request request) answer,
  ) => AiReports(
    server: Uri.parse('https://ai.example.test/study/'),
    newClient: () => MockClient(answer),
  ).send(report);

  test('sends only the report', () async {
    late http.Request sent;
    final result = await sendTo((request) async {
      sent = request;
      return http.Response('{}', 200);
    });
    expect(result, AiReportResult.sent);
    expect(
      '${sent.method} ${sent.url}',
      'POST https://ai.example.test/study/v1/reports',
    );
    expect(sent.headers.keys, isNot(contains('Authorization')));
    expect(jsonDecode(sent.body), {
      'what': 'summary',
      'why': 'wrong',
      'text': 'Plants eat rocks.',
      'words': "They don't",
    });
  });

  test('says what went wrong', () async {
    for (final (status, result) in [
      (404, AiReportResult.refused),
      (429, AiReportResult.refused),
      (503, AiReportResult.offline),
    ]) {
      expect(
        await sendTo((_) async => http.Response('<html>', status)),
        result,
      );
    }
    for (final error in [
      const SocketException('No route'),
      const HandshakeException(),
      http.ClientException('Closed'),
    ]) {
      expect(await sendTo((_) => throw error), AiReportResult.offline);
    }
  });

  test('is never longer than the server takes', () {
    final long = AiReport(
      work: AiWork.question,
      fault: AiFault.other,
      text: '${'a' * 3999}😀${'b' * 90000}',
      words: 'c' * 9000,
    );
    expect(long.text, 'a' * 3999);
    expect(long.words, hasLength(500));
  });
}
