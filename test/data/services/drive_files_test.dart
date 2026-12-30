import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/testing.dart';
import 'package:lockin_z/data/services/drive_files.dart';
import 'package:lockin_z/domain/models/drive_backup.dart';

void main() {
  test('a Wi-Fi that wants a sign-in first counts as no internet', () async {
    // What a safe connection to anything but Google ends in.
    final files = DriveFiles(
      MockClient((_) async => throw const HandshakeException('Not Google')),
    );

    await expectLater(files.liveIds(), throwsA(isA<DriveBackupException>()));
  });
}
