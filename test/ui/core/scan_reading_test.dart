import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/repositories/search_repository.dart';
import 'package:lockin_z/ui/core/scan_reading.dart';

/// Reads [pages] scanned pages, each once [page] is done.
class _Search extends Fake implements SearchRepository {
  _Search(this.pages);

  final int pages;
  int read = 0;
  bool isReading = false;
  Object? error;
  var page = Completer<void>();

  @override
  Future<bool> readScannedPages({
    required bool Function(int done, int total) onProgress,
    String? notebookId,
  }) async {
    expect(isReading, isFalse, reason: 'one reading at a time');
    isReading = true;
    try {
      if (error case final error?) throw error;
      final left = pages - read;
      for (var done = 0; done < left; done++) {
        if (!onProgress(done, left)) return false;
        await page.future;
        read++;
      }
      if (left > 0) onProgress(left, left);
      return true;
    } finally {
      isReading = false;
    }
  }

  /// Finishes the page being read.
  Future<void> finishPage() async {
    final done = page;
    page = Completer();
    done.complete();
    await pumpEventQueue();
  }
}

void main() {
  late _Search search;
  late ScanReading reading;
  late int looks;
  late List<({int done, int total})?> shown;

  void read(int pages) {
    search = _Search(pages);
    looks = 0;
    shown = [];
    reading = ScanReading(search, onRead: () async => looks++);
    reading.addListener(() => shown.add(reading.progress));
  }

  test('says how far it is, and looks for more after each page', () async {
    read(2);
    unawaited(reading.start());
    await pumpEventQueue();
    expect(shown, [(done: 0, total: 2)]);
    expect(looks, 0);

    await search.finishPage();
    expect((reading.progress, looks), ((done: 1, total: 2), 1));

    await search.finishPage();
    expect((reading.progress, looks), (null, 2));
  });

  test('with nothing to read, it shows nothing', () async {
    read(0);
    await reading.start();
    expect(shown, isEmpty);
  });

  test('stops after the page being read, and goes on from there', () async {
    read(3);
    unawaited(reading.start());
    await pumpEventQueue();
    reading.stop();
    expect(reading.progress, isNull);
    await search.finishPage();
    expect((search.read, search.isReading), (1, false));

    unawaited(reading.start());
    await pumpEventQueue();
    expect(reading.progress, (done: 0, total: 2));
  });

  test('told to go on before it has stopped, it goes on', () async {
    read(3);
    unawaited(reading.start());
    await pumpEventQueue();
    reading.stop();
    unawaited(reading.start());
    await pumpEventQueue();
    for (var page = 0; page < 3; page++) {
      expect(search.isReading, isTrue);
      await search.finishPage();
    }
    expect((search.read, search.isReading), (3, false));
    expect(reading.progress, isNull);

    // Also when it had stopped just before.
    read(3);
    unawaited(reading.start());
    await pumpEventQueue();
    reading.stop();
    final done = search.page;
    search.page = Completer();
    done.complete();
    unawaited(reading.start());
    await pumpEventQueue();
    expect((search.read, search.isReading), (1, true));
  });

  test('what goes wrong ends it, and it can start again', () async {
    read(1);
    search.error = Exception('Broken');
    final reported = <Object>[];
    final report = FlutterError.onError;
    addTearDown(() => FlutterError.onError = report);
    FlutterError.onError = (details) => reported.add(details.exception);
    await reading.start();
    expect(reported, [search.error]);
    expect(reading.progress, isNull);

    search.error = null;
    unawaited(reading.start());
    await pumpEventQueue();
    await search.finishPage();
    expect(search.read, 1);
  });

  test('ends with its screen', () async {
    read(3);
    unawaited(reading.start());
    await pumpEventQueue();
    reading.dispose();
    await search.finishPage();
    expect((search.read, search.isReading, looks), (1, false, 0));
    await reading.start();
    expect(search.isReading, isFalse);
  });
}
