import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/sound_file_player.dart';

/// Stands in for the phone's player, and notes what it's told, as words in
/// [calls].
class _PhonePlayer {
  _PhonePlayer() {
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    const name = 'com.ryanheise.just_audio';
    messenger.setMockMethodCallHandler(const MethodChannel('$name.methods'), (
      call,
    ) async {
      if (call.method != 'init') {
        if (call.method == 'disposePlayer') calls.add('let go');
        return <Object?, Object?>{};
      }
      final id = (call.arguments as Map<Object?, Object?>)['id'];
      messenger
        ..setMockStreamHandler(
          EventChannel('$name.data.$id'),
          MockStreamHandler.inline(onListen: (_, _) {}),
        )
        ..setMockStreamHandler(
          EventChannel('$name.events.$id'),
          MockStreamHandler.inline(
            onListen: (_, events) {
              _events = events;
            },
          ),
        )
        ..setMockMethodCallHandler(
          MethodChannel('$name.methods.$id'),
          (call) => _do(call.method, call.arguments as Map<Object?, Object?>),
        );
      return null;
    });
    addTearDown(
      () => messenger.setMockMethodCallHandler(
        const MethodChannel('$name.methods'),
        null,
      ),
    );
  }

  final calls = <String>[];
  MockStreamHandlerEventSink? _events;

  /// What it says to a file: nothing is wrong, or what is.
  Object? problem;

  /// Whether it never gets a file ready.
  bool isStuck = false;

  List<double> get volumes => [
    for (final call in calls)
      if (call.startsWith('volume ')) double.parse(call.split(' ').last),
  ];

  Future<Object?> _do(String method, Map<Object?, Object?> asked) async {
    switch (method) {
      case 'load':
        final from = (asked['initialPosition'] as int?) ?? 0;
        calls.add('load from ${from ~/ 1000000} s');
        if (problem case final problem?) throw problem;
        if (isStuck) await Completer<void>().future;
        isAt(Duration(microseconds: from));
        return <Object?, Object?>{'duration': 180000000};
      case 'setVolume':
        calls.add('volume ${asked['volume']}');
      case 'setLoopMode':
        calls.add('loop ${asked['loopMode']}');
      case 'play':
        calls.add('play');
    }
    return <Object?, Object?>{};
  }

  /// Tells the app that it's at [position] of a file of three minutes.
  void isAt(Duration position) => _events!.success({
    'processingState': 3,
    'updateTime': DateTime.now().millisecondsSinceEpoch,
    'updatePosition': position.inMicroseconds,
    'bufferedPosition': 180000000,
    'duration': 180000000,
    'currentIndex': 0,
  });
}

/// Waits until [isSo], in real time: the player's own streams need that. For
/// up to 10 seconds, as other tests may keep the computer busy.
Future<void> _until(bool Function() isSo) async {
  final time = Stopwatch()..start();
  while (!isSo() && time.elapsed < const Duration(seconds: 10)) {
    await Future<void>.delayed(const Duration(milliseconds: 5));
  }
  expect(isSo(), isTrue);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('plays a file over and over, fading in and out', () async {
    final phone = _PhonePlayer();
    final sound = await SoundFilePlayer().loop('/sounds/cafe.mp3');
    await _until(() => phone.calls.contains('play'));
    expect(phone.calls, containsAllInOrder(['load from 0 s', 'play']));
    expect(phone.calls, contains('loop 1'));
    expect(phone.volumes, [0]);

    sound.fade(0.6, const Duration(milliseconds: 200));
    await _until(() => phone.volumes.last == 0.6);
    expect(phone.volumes, hasLength(5));
    expect(phone.volumes[2], moreOrLessEquals(0.3));

    // The finger on the slider moves on before a step would be over.
    sound.fade(0.8, const Duration(milliseconds: 60));
    await _until(() => phone.volumes.length == 6);
    expect(phone.volumes.last, 0.8);

    sound.end(const Duration(milliseconds: 200));
    // Nothing brings it back.
    sound.fade(1, const Duration(milliseconds: 60));
    await _until(() => phone.calls.last == 'let go');
    expect(phone.volumes.sublist(6), hasLength(4));
    expect(phone.volumes[7], moreOrLessEquals(0.4));
    expect(phone.volumes.last, 0);
  });

  test('goes on where a file stopped', () async {
    final phone = _PhonePlayer();
    final files = SoundFilePlayer();
    final cafe = await files.loop('/sounds/cafe.mp3');
    phone.isAt(const Duration(seconds: 90));
    await Future<void>.delayed(const Duration(milliseconds: 20));
    cafe.end(Duration.zero);
    await _until(() => phone.calls.last == 'let go');

    phone.calls.clear();
    await files.loop('/sounds/train.mp3');
    await files.loop('/sounds/cafe.mp3');
    expect(phone.calls.where((call) => call.startsWith('load')), [
      'load from 0 s',
      'load from 90 s',
    ]);

    // Both at once, as when the app closes.
    phone.calls.clear();
    await files.close();
    expect(phone.calls.where((call) => call == 'let go'), hasLength(2));
  });

  test('says whether the phone can play a file', () async {
    final phone = _PhonePlayer();
    final files = SoundFilePlayer(
      longestWait: const Duration(milliseconds: 300),
    );
    expect(await files.canPlay('/sounds/cafe.mp3'), isTrue);
    expect(phone.calls, isNot(contains('play')));
    await _until(() => phone.calls.last == 'let go');

    phone
      ..calls.clear()
      ..problem = PlatformException(code: '0', message: 'Source error');
    expect(await files.canPlay('/sounds/broken.mp3'), isFalse);
    await _until(() => phone.calls.last == 'let go');

    phone
      ..problem = null
      ..isStuck = true;
    expect(await files.canPlay('/sounds/endless.mp3'), isFalse);
  });
}
