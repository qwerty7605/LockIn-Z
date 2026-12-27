import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Where a safe website should be, but something else answers: what a Wi-Fi
/// that wants a sign-in first does with every address. For one test.
Future<Uri> signInPage() async {
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  addTearDown(() => server.close(force: true));
  server.listen((request) {
    request.response.write('<h1>Welcome to our free Wi-Fi</h1>');
    request.response.close();
  });
  return Uri.parse('https://127.0.0.1:${server.port}');
}
