import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/class_schedule.dart';
import 'package:lockin_z/domain/models/picture_place.dart';
import 'package:lockin_z/domain/models/schedule_designs.dart';
import 'package:lockin_z/domain/models/schedule_font.dart';

import '../../helpers/hostile_notebook.dart';

/// [look] saved and read again.
ScheduleLook again(ScheduleLook look) =>
    ScheduleLook.fromJson(jsonDecode(jsonEncode(look.toJson())));

void main() {
  test('every design is read as it was saved', () {
    for (final template in scheduleTemplates) {
      final look = ScheduleLook(design: template.design);
      expect(again(look), look, reason: template.name);
    }
  });

  test('nothing the user can change is forgotten', () {
    const look = ScheduleLook();
    final design = look.design;
    final colors = design.colors;
    final changed = [
      look.copyWith(size: ScheduleSize.paper),
      look.copyWith(names: ScheduleNames.codeAndName),
      look.copyWith(showRoom: false),
      look.copyWith(showTeacher: true),
      look.copyWith(twentyFourHour: true),
      look.copyWith(clockSpace: false),
      look.copyWith(buttonSpace: true),
      look.copyWith(showCredit: false),
      look.copyWith(heading: 'My week'),
      look.copyWith(subtitle: ''),
      look.copyWith(note: 'You can do this!'),
      look.copyWith(freeDay: 'Rest'),
      look.copyWith(
        photo: SchedulePhoto(
          hostileId(1),
          place: const PicturePlace(x: -1, y: 0.25, zoom: 2),
        ),
      ),
      for (final design in [
        for (final colors in [
          colors.copyWith(paper: 0xFF102030),
          colors.copyWith(paper2: 0xFF102030),
          colors.copyWith(ink: 0xFF102030),
          colors.copyWith(accent: 0xFF102030),
          colors.copyWith(card: 0xFF102030),
          colors.copyWith(card2: 0xFF102030),
          colors.copyWith(classes: [0xFF102030]),
        ])
          design.copyWith(colors: colors),
        design.copyWith(layout: ScheduleLayout.tiles),
        design.copyWith(classColors: ScheduleClassColors.one),
        design.copyWith(colorDays: true),
        design.copyWith(backdrop: ScheduleBackdrop.clouds),
        design.copyWith(dim: 0.7),
        design.copyWith(blur: 0.7),
        design.copyWith(panel: SchedulePanel.receipt),
        design.copyWith(tilt: -2.5),
        design.copyWith(header: ScheduleHeader.badge),
        design.copyWith(heading: 'Classes'),
        design.copyWith(note: 'Hello'),
        design.copyWith(freeDay: 'Free'),
        design.copyWith(titleFont: ScheduleFont.script),
        design.copyWith(titleSize: 1.3),
        design.copyWith(textFont: ScheduleFont.neat),
        design.copyWith(textSize: 1.3),
        design.copyWith(capitals: true),
        design.copyWith(titleDays: false),
        design.copyWith(dayCapitals: false),
        design.copyWith(dayNames: ScheduleDayNames.letter),
        design.copyWith(dayStyle: ScheduleDayStyle.pill),
        design.copyWith(fill: ScheduleFill.glass),
        design.copyWith(alternate: true),
        design.copyWith(corners: 0.9),
        design.copyWith(border: ScheduleBorder.thick),
        design.copyWith(shadow: ScheduleShadow.hard),
        design.copyWith(lines: ScheduleLines.columns),
        design.copyWith(centered: true),
        design.copyWith(freePeriods: true),
        design.copyWith(freeDays: true),
        design.copyWith(doodles: ScheduleDoodles.cats),
        design.copyWith(doodleAmount: 0.9),
        design.copyWith(doodleLines: true),
      ])
        look.copyWith(design: design),
    ];
    // Everything there is in one was changed.
    expect(design.toJson(), hasLength(35));
    expect(look.toJson(), hasLength(9));
    for (final (i, each) in changed.indexed) {
      expect(each, isNot(look), reason: 'change $i');
      expect(again(each), each, reason: 'change $i');
    }
  });

  test('looks from before the designs keep their style', () {
    for (final style in ['clean', 'soft', 'bold', 'notebook', 'night']) {
      final look = ScheduleLook.fromJson({'style': style, 'layout': 'week'});
      expect(look.design.id, style);
      expect(look.design.layout, ScheduleLayout.grid);
      expect(look.names, ScheduleNames.name);
    }
    final list = ScheduleLook.fromJson({
      'style': 'night',
      'layout': 'list',
      'size': 'square',
      'code': true,
      'room': false,
      'teacher': true,
    });
    expect(list.design.layout, ScheduleLayout.list);
    expect(list.size, ScheduleSize.square);
    expect(list.names, ScheduleNames.nameAndCode);
    expect((list.showRoom, list.showTeacher), (false, true));
  });

  test('the words of a design give way to the user\'s, also none', () {
    const design = ScheduleDesign(
      id: 'clean',
      colors: ScheduleColors(
        paper: 0xFFFFFFFF,
        paper2: 0xFFFFFFFF,
        ink: 0xFF000000,
        accent: 0xFF000000,
        card: 0xFFFFFFFF,
      ),
      heading: 'Class Schedule',
      note: 'Bloom',
    );
    const look = ScheduleLook(design: design, heading: '', freeDay: 'Rest');
    final kept = look.designWithWords;
    expect((kept.heading, kept.note, kept.freeDay), ('', 'Bloom', 'Rest'));
    expect(look.copyWith(heading: null).designWithWords.heading, isNotEmpty);
  });

  test('a saved photo fills the picture, wherever it says it is', () {
    expect(SchedulePhoto.fromJson({'id': '../../databases/lockin_z'}), isNull);
    expect(
      SchedulePhoto.fromJson({
        'id': hostileId(1),
        'x': 1e300,
        'y': 'up',
        'zoom': -4,
        'whole': true,
      }),
      SchedulePhoto(hostileId(1), place: const PicturePlace(x: 1)),
    );
    // From before photos could be brought closer.
    expect(
      SchedulePhoto.fromJson({'id': hostileId(1), 'x': -0.5, 'y': 0.25}),
      SchedulePhoto(hostileId(1), place: const PicturePlace(x: -0.5, y: 0.25)),
    );
  });

  test('whatever is in a saved look, it can be drawn', () {
    final good = ScheduleLook(
      design: scheduleDesignOf('blossom')!.copyWith(note: 'Hello'),
      heading: 'My week',
      subtitle: 'BSIT 2A',
      note: 'You can do this!',
      freeDay: 'Rest',
      photo: SchedulePhoto(
        hostileId(1),
        place: const PicturePlace(x: 0.5, y: 0.5, zoom: 2),
      ),
    ).toJson();

    void check(ScheduleLook look, String what) {
      final design = look.design;
      for (final words in [
        ...[design.heading, design.note, design.freeDay],
        ...[look.heading, look.subtitle, look.note, look.freeDay],
      ]) {
        expect(
          words?.length ?? 0,
          // Letters can be made of a few characters, such as emoji.
          lessThanOrEqualTo(ScheduleDesign.maxWordsLength * 12),
          reason: what,
        );
        expect(words ?? '', isNot(contains('\n')), reason: what);
      }
      for (final share in [
        ...[design.dim, design.blur, design.corners, design.doodleAmount],
      ]) {
        expect(share, inInclusiveRange(0, 1), reason: what);
      }
      for (final size in [design.titleSize, design.textSize]) {
        expect(size, inInclusiveRange(0.7, 1.4), reason: what);
      }
      expect(design.tilt.abs(), lessThanOrEqualTo(6), reason: what);
      expect(ScheduleFont.isKey(design.titleFont), isTrue, reason: what);
      expect(ScheduleFont.isKey(design.textFont), isTrue, reason: what);
      expect(
        design.colors.classes.length,
        lessThanOrEqualTo(ScheduleColors.maxClasses),
        reason: what,
      );
      for (final color in [design.colors.paper, ...design.colors.classes]) {
        // Never see-through.
        expect(color >>> 24, 0xFF, reason: what);
      }
      expect(again(look), look, reason: what);
    }

    check(ScheduleLook.fromJson(good), 'a good look');
    for (final MapEntry(key: name, :value) in hostileValues.entries) {
      check(ScheduleLook.fromJson(value), name);
      for (final place in placesIn(good).toList()) {
        final json = jsonDecode(jsonEncode(good)) as Map<String, Object?>;
        spoil(json, place, value);
        check(ScheduleLook.fromJson(json), '${place.join('.')} with $name');
      }
    }
  });
}
