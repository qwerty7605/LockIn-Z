import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/data/services/phone_voice.dart';
import 'package:lockin_z/domain/models/reading_preferences.dart';
import 'package:lockin_z/ui/reading/view_models/reading_view_model.dart';

import '../../helpers/voice.dart';

void main() {
  late AppDatabase db;
  late SettingsRepository settings;
  late FakeVoice voice;
  late List<ReadingEnd?> ends;
  late List<int> parts;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    settings = SettingsRepository(db);
    voice = FakeVoice();
    ends = [];
    parts = [];
  });
  tearDown(() => db.close());

  Future<ReadingViewModel> read(List<String> texts, {int from = 0}) async {
    final reading = ReadingViewModel(
      voice: voice,
      settings: settings,
      source: ReadyTexts(texts),
      from: from,
      onPart: parts.add,
      onEnd: ends.add,
    );
    await pumpEventQueue();
    return reading;
  }

  Future<void> tell(VoiceEvent event) async {
    voice.tell(event);
    await pumpEventQueue();
  }

  List<String> said() => [for (final one in voice.said) one.text];

  test(
    'reads sentence by sentence, over parts without words, to the end',
    () async {
      final reading = await read(['One. Two.', ' ', 'Three.']);
      expect(said(), ['One.']);
      expect(voice.kept, [true]);
      await tell(VoiceEvent.done);
      await tell(VoiceEvent.done);
      expect(said(), ['One.', 'Two.', 'Three.']);
      expect(parts, [0, 2]);
      expect(ends, isEmpty);
      await tell(VoiceEvent.done);
      expect(ends, [ReadingEnd.finished]);
      reading.dispose();
      expect(voice.isTaken, isFalse);
      expect(voice.kept.last, isNull);
    },
  );

  test('pauses for a call and by the notification, and goes on from the '
      'sentence', () async {
    final reading = await read(['One. Two.']);
    await tell(VoiceEvent.pause);
    expect(reading.isPlaying, isFalse);
    expect(voice.stops, 1);
    expect(voice.kept, [true, false]);
    // A second call doesn't start it.
    await tell(VoiceEvent.pause);
    expect(reading.isPlaying, isFalse);
    await tell(VoiceEvent.toggle);
    expect(said(), ['One.', 'One.']);
    expect(voice.kept, [true, false, true]);
    await tell(VoiceEvent.stop);
    expect(ends, [null]);
    reading.dispose();
  });

  test('goes back and on, also while paused', () async {
    final reading = await read(['One. Two.', 'Three.'], from: 1);
    await reading.previous();
    expect(reading.sentence, 'Two.');
    await reading.previous();
    await reading.previous();
    expect(reading.sentence, 'One.');
    reading.toggle();
    final before = said().length;
    await reading.next();
    await reading.next();
    expect(reading.sentence, 'Three.');
    expect(said(), hasLength(before));
    reading.toggle();
    await pumpEventQueue();
    expect(said().last, 'Three.');
    reading.dispose();
  });

  test('the speed and voice are heard at once and remembered', () async {
    final first = await read(['One.']);
    await first.setSpeed(1.5);
    await first.setLanguage('fil-PH');
    expect(voice.said.last, (text: 'One.', speed: 1.5, language: 'fil-PH'));
    first.dispose();
    final second = await read(['Two.']);
    expect(voice.said.last, (text: 'Two.', speed: 1.5, language: 'fil-PH'));
    second.dispose();
    // The cards' own choice stays as it was.
    expect((await settings.readingPreferences()).readsCards, isFalse);
    await settings.setReadingPreferences(
      const ReadingPreferences(readsCards: true),
    );
    final third = await read(['Three.']);
    await third.setSpeed(2);
    expect((await settings.readingPreferences()).readsCards, isTrue);
    third.dispose();
  });

  test('says why it ends when it can’t read', () async {
    final empty = await read(['', '…']);
    expect(ends, [ReadingEnd.nothingToRead]);
    expect(voice.said, isEmpty);
    empty.dispose();
    voice.hasVoice = false;
    final silent = await read(['One.']);
    expect(ends.last, ReadingEnd.noVoice);
    silent.dispose();
  });

  test('the sleep timer pauses after the sentence, once', () async {
    final texts = ['One. Two. Three. Four.'];
    var now = DateTime(2026, 12, 28, 22);
    final reading = ReadingViewModel(
      voice: voice,
      settings: settings,
      source: ReadyTexts(texts),
      onEnd: ends.add,
      now: () => now,
    );
    await pumpEventQueue();
    // Off until it's asked for.
    expect(reading.sleepsAfter, isNull);
    expect(reading.sleepsIn, isNull);
    reading.setSleep(const Duration(minutes: 15));
    expect(reading.sleepsIn, 15);
    now = now.add(const Duration(minutes: 14, seconds: 30));
    await tell(VoiceEvent.done);
    expect(reading.isPlaying, isTrue);
    expect(reading.sleepsIn, 1);

    now = now.add(const Duration(minutes: 1));
    expect(reading.isPlaying, isTrue);
    await tell(VoiceEvent.done);
    expect(reading.isPlaying, isFalse);
    // Not even the start of the next one is heard.
    expect(said(), ['One.', 'Two.']);
    expect(ends, isEmpty);
    expect(voice.kept.last, isFalse);
    expect(reading.sleepsAfter, isNull);

    // Going on goes on, from the next sentence.
    reading.toggle();
    await pumpEventQueue();
    expect(said().last, 'Three.');
    await tell(VoiceEvent.done);
    expect(reading.isPlaying, isTrue);
    expect(said().last, 'Four.');

    // Time that ran out while it was paused doesn't cut it short later.
    reading
      ..setSleep(const Duration(minutes: 5))
      ..toggle();
    now = now.add(const Duration(hours: 1));
    reading.toggle();
    await pumpEventQueue();
    expect(reading.sleepsIn, isNull);
    expect(reading.isPlaying, isTrue);

    reading
      ..setSleep(const Duration(minutes: 5))
      ..setSleep(null);
    now = now.add(const Duration(hours: 1));
    await tell(VoiceEvent.done);
    expect(ends, [ReadingEnd.finished]);
    reading.dispose();
  });

  test('the sleep timer pauses between pages too', () async {
    var now = DateTime(2026, 12, 28, 22);
    final reading = ReadingViewModel(
      voice: voice,
      settings: settings,
      source: ReadyTexts(['One.', 'Two.']),
      onEnd: ends.add,
      now: () => now,
    );
    await pumpEventQueue();
    reading.setSleep(const Duration(minutes: 5));
    now = now.add(const Duration(minutes: 5));
    await tell(VoiceEvent.done);
    expect(reading.isPlaying, isFalse);
    expect(reading.sentence, 'Two.');
    expect(said(), ['One.']);
    reading.toggle();
    await pumpEventQueue();
    expect(said(), ['One.', 'Two.']);
    reading.dispose();
  });

  test('only one thing is read at a time', () async {
    final first = await read(['One.']);
    final second = await read(['Two.']);
    expect(ends, [null]);
    first.dispose();
    // The first one's end doesn't silence the second.
    expect(voice.isTaken, isTrue);
    second.dispose();
    expect(voice.isTaken, isFalse);
  });
}
