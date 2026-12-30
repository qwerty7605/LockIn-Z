import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../../domain/models/ai_report.dart';
import 'open_ai.dart';

/// How sending a report went.
enum AiReportResult {
  sent,

  /// No internet, or the server didn't answer.
  offline,

  /// The server takes no more from here today, or none at all.
  refused,
}

/// Sends reports of what the AI wrote to the app's own server, when the user
/// taps Send (see `server/ai/src/ai_reports.js`).
class AiReports {
  AiReports({Uri? server, http.Client Function()? newClient})
    : _server = server ?? OpenAi.configuredServer,
      _newClient = newClient ?? http.Client.new;

  final Uri? _server;
  final http.Client Function() _newClient;

  static const _timeout = Duration(seconds: 20);

  Future<AiReportResult> send(AiReport report) async {
    final server = _server;
    if (server == null) return AiReportResult.refused;
    final folder = server.path.endsWith('/')
        ? server.path.substring(0, server.path.length - 1)
        : server.path;
    final client = _newClient();
    try {
      final response = await client
          .post(
            server.replace(path: '$folder/v1/reports'),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode(report.toJson()),
          )
          .timeout(_timeout);
      return switch (response.statusCode) {
        200 => AiReportResult.sent,
        >= 500 => AiReportResult.offline,
        _ => AiReportResult.refused,
      };
    } on IOException {
      return AiReportResult.offline;
    } on TimeoutException {
      return AiReportResult.offline;
    } on http.ClientException {
      return AiReportResult.offline;
    } finally {
      client.close();
    }
  }
}
