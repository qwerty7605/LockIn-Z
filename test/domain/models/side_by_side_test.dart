import 'dart:convert';
import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/side_by_side.dart';

void main() {
  const tablet = Size(1280, 800);
  const upright = Size(800, 1280);
  const phone = Size(412, 915);
  const usual = SideBySideSettings();

  SideBySidePlaces places(Size room, [SideBySideSettings settings = usual]) =>
      SideBySidePlaces.on(room, settings)!;

  test('as Android splits a screen until the user picks', () {
    expect(places(tablet).isStacked, isFalse);
    expect(places(upright).isStacked, isTrue);
    expect(places(tablet).first, places(tablet).second);
    expect(places(tablet).length, 1280 - SideBySidePlaces.line);
    expect(places(upright).length, 1280 - SideBySidePlaces.line);
    expect(places(tablet).canTurn, isTrue);
  });

  test('each way of holding the device keeps its own choice', () {
    final beside = usual.withStacked(false, room: upright);
    expect(places(upright, beside).isStacked, isFalse);
    expect(places(tablet, beside).isStacked, isFalse);
    final turned = beside.withStacked(true, room: tablet);
    expect(places(upright, turned).isStacked, isFalse);
    expect(places(tablet, turned).isStacked, isTrue);
  });

  test('on a phone they go the way that fits, or not at all', () {
    expect(places(phone).isStacked, isTrue);
    expect(places(phone).canTurn, isFalse);
    // Even if that's not what the user picked for the tablet it came from.
    final beside = usual.withStacked(false, room: phone);
    expect(places(phone, beside).isStacked, isTrue);
    final stacked = usual.withStacked(true, room: phone.flipped);
    expect(places(phone.flipped, stacked).isStacked, isFalse);

    // Small phones have room as well, without the bars at the top and the
    // bottom, but not above a keyboard.
    expect(places(const Size(360, 568)).isStacked, isTrue);
    expect(places(const Size(616, 336)).isStacked, isFalse);
    expect(SideBySidePlaces.on(const Size(360, 340), usual), isNull);
    const typing = Size(412, 595);
    expect(SideBySidePlaces.on(typing, usual, typing: true), isNull);
    expect(SideBySidePlaces.on(typing, usual), isNotNull);
    expect(
      SideBySidePlaces.on(const Size(800, 880), usual, typing: true),
      isNotNull,
    );
    expect(SideBySidePlaces.on(Size.zero, usual), isNull);
  });

  test('neither gets too small to use', () {
    for (final share in [0.2, 0.35, 0.5, 0.65, 0.8]) {
      for (final room in [tablet, upright, phone, const Size(612, 600)]) {
        for (final stacked in [true, false]) {
          final found = places(
            room,
            SideBySideSettings(
              share: share,
              stackedUpright: stacked,
              stackedSideways: stacked,
            ),
          );
          final least = found.isStacked
              ? SideBySidePlaces.leastHeight
              : SideBySidePlaces.leastWidth;
          expect(found.first, greaterThanOrEqualTo(least));
          expect(found.second, greaterThanOrEqualTo(least));
        }
      }
    }
    expect(places(tablet, usual.copyWith(share: 0.7)).first, 1260 * 0.7);
  });

  test('one closes when the line is pushed to its end', () {
    for (final room in [tablet, upright, phone]) {
      final found = places(room);
      expect(found.pushedOut(0.5), isNull);
      expect(found.pushedOut(0.05), NotebookSide.first);
      expect(found.pushedOut(-3), NotebookSide.first);
      expect(found.pushedOut(0.95), NotebookSide.second);
      expect(found.pushedOut(3), NotebookSide.second);
    }
    // Not when it's only as small as it gets.
    final small = places(tablet, usual.copyWith(share: 0));
    expect(small.first, SideBySidePlaces.leastWidth);
    expect(small.pushedOut(small.first / small.length), isNull);
  });

  test('settings are kept, and damaged ones fall back to the default', () {
    final settings = usual
        .copyWith(share: 0.62)
        .withStacked(true, room: tablet)
        .withStacked(false, room: upright);
    final read = SideBySideSettings.fromJson(
      jsonDecode(jsonEncode(settings.toJson())),
    );
    expect(read.share, 0.62);
    expect((read.stackedUpright, read.stackedSideways), (false, true));

    for (final json in [
      null,
      7,
      'half',
      const <Object?>[],
      const {'share': 'half', 'stackedUpright': 1, 'stackedSideways': 'no'},
      const {'share': double.nan},
      const {'share': double.infinity},
    ]) {
      final read = SideBySideSettings.fromJson(json);
      expect(read.share, 0.5);
      expect((read.stackedUpright, read.stackedSideways), (true, false));
    }
    for (final (share, kept) in [(-1e300, 0.2), (0, 0.2), (1e300, 0.8)]) {
      expect(SideBySideSettings.fromJson({'share': share}).share, kept);
    }
  });
}
