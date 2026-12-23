import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/pdf_readings.dart';

void main() {
  late Directory folder;

  setUp(() async {
    folder = await Directory.systemTemp.createTemp('pdf_readings_test');
    for (final id in ['a', 'b']) {
      File('${folder.path}/$id.pdf').createSync();
    }
  });

  tearDown(() => folder.delete(recursive: true));

  /// What the app has when it starts.
  PdfReadings start({Duration endless = const Duration(seconds: 20)}) =>
      PdfReadings(() async => folder, endless: endless);

  List<String> others() => [
    for (final file in folder.listSync())
      if (!file.path.endsWith('.pdf')) file.uri.pathSegments.last,
  ];

  /// Reads [fileId] until the app closes.
  Future<void> closeDuring(PdfReadings readings, String fileId) async {
    unawaited(readings.during(fileId, () => Completer<void>().future));
    await pumpEventQueue();
  }

  test('leaves out the PDF the app closed at', () async {
    await closeDuring(start(), 'a');

    final next = start();
    expect(await next.isLeftOut('a'), isTrue);
    expect(await next.isLeftOut('b'), isFalse);
    // And from then on.
    expect(await start().isLeftOut('a'), isTrue);
  });

  test('leaves out none that was read', () async {
    final readings = start();

    expect(await readings.during('a', () async => 5), 5);
    await expectLater(
      readings.during('b', () async => throw const FormatException()),
      throwsFormatException,
    );

    expect(others(), isEmpty);
    expect(await start().isLeftOut('a'), isFalse);
    expect(await start().isLeftOut('b'), isFalse);
  });

  test('reads it again once the user asks for it', () async {
    await closeDuring(start(), 'a');
    final next = start();

    await next.allow('a');

    expect(await next.isLeftOut('a'), isFalse);
    expect(await start().isLeftOut('a'), isFalse);
    expect(others(), isEmpty);
  });

  test('leaves out the one the others waited for', () async {
    final readings = start();
    final b = Completer<void>();
    unawaited(readings.during('b', () => b.future));
    await closeDuring(readings, 'a');
    await closeDuring(readings, 'b');
    b.complete();
    await pumpEventQueue();

    final next = start();
    expect(await next.isLeftOut('a'), isTrue);
    expect(await next.isLeftOut('b'), isFalse);
  });

  test('leaves out none when the user closes the app', () async {
    final readings = start();
    await closeDuring(readings, 'a');

    readings.inFront = false;

    expect(await start().isLeftOut('a'), isFalse);
  });

  test('knows what is read when the user comes back', () async {
    final readings = start()..inFront = false;
    await closeDuring(readings, 'a');
    expect(others(), isEmpty);

    readings.inFront = true;

    expect(await start().isLeftOut('a'), isTrue);
  });

  test('leaves out one that never ends when the user gives up', () async {
    final readings = start(endless: Duration.zero);
    await closeDuring(readings, 'a');

    readings.inFront = false;

    expect(await start().isLeftOut('a'), isTrue);
  });

  test('forgets PDFs that are gone', () async {
    // As when the app closed while it imported one.
    await closeDuring(start(), 'gone');

    expect(await start().isLeftOut('gone'), isFalse);
    expect(others(), isEmpty);
  });

  test('goes on when its files are damaged or in the way', () async {
    for (final said in ['', '../../settings', 'a\nb', 'x' * 5000]) {
      File('${folder.path}/reading').writeAsStringSync(said);
      final readings = start();
      expect(await readings.isLeftOut('a'), isFalse);
      expect(await readings.during('a', () async => 5), 5);
      expect(others(), isEmpty);
    }
    Directory('${folder.path}/reading').createSync();
    expect(await start().during('a', () async => 5), 5);
  });

  test('needs no folder yet, nor any', () async {
    final missing = PdfReadings(
      () async => Directory('${folder.path}/not made'),
    );
    expect(await missing.during('a', () async => 5), 5);
    expect(await missing.isLeftOut('a'), isFalse);

    final none = PdfReadings(null);
    expect(await none.during('a', () async => 5), 5);
    expect(await none.isLeftOut('a'), isFalse);
  });
}
