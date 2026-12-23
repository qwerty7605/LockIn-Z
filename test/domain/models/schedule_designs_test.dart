import 'dart:io';
import 'dart:math';

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/class_schedule.dart';
import 'package:lockin_z/domain/models/own_schedule_design.dart';
import 'package:lockin_z/domain/models/schedule_designs.dart';
import 'package:lockin_z/domain/models/schedule_font.dart';

void main() {
  test('there are many designs of each kind, all with their own name', () {
    expect(scheduleTemplates.length, greaterThanOrEqualTo(50));
    Set<String> each(String Function(ScheduleTemplate each) of) =>
        scheduleTemplates.map(of).toSet();
    expect(each((it) => it.name), hasLength(scheduleTemplates.length));
    expect(each((it) => it.design.id), hasLength(scheduleTemplates.length));
    for (final group in ScheduleDesignGroup.values) {
      final designs = [
        for (final each in scheduleTemplates)
          if (each.group == group) each.design,
      ];
      expect(designs.length, greaterThanOrEqualTo(6), reason: group.label);
      // Those that go with a photo, and only those, ask for one.
      expect(
        designs.every((each) => each.backdrop == ScheduleBackdrop.photo),
        group == ScheduleDesignGroup.photo,
      );
    }
    // Every layout, sheet and kind of drawing is in one.
    final designs = scheduleTemplates.map((each) => each.design);
    expect(
      designs.map((it) => it.layout).toSet(),
      hasLength(ScheduleLayout.values.length),
    );
    expect(
      designs.map((it) => it.panel).toSet(),
      hasLength(SchedulePanel.values.length),
    );
    expect(
      designs.map((it) => it.doodles).toSet(),
      hasLength(ScheduleDoodles.values.length),
    );
  });

  test('designs only have letters the app comes with', () {
    final app = ScheduleFont.all.map((font) => font.key);
    for (final ScheduleTemplate(:name, :design) in scheduleTemplates) {
      expect(app, contains(design.titleFont), reason: name);
      expect(app, contains(design.textFont), reason: name);
    }
  });

  test('every font is in the app, with its license', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    final licenses = [
      for (final name in ['OFL', 'Apache-2.0'])
        File('assets/fonts/$name.txt').readAsStringSync(),
    ].join();
    for (final font in ScheduleFont.all) {
      final family = font.family;
      if (family == null) continue;
      final declared = RegExp(
        '- family: $family\n      fonts:\n((?: {8,}.*\n)+)',
      ).firstMatch(pubspec);
      expect(declared, isNotNull, reason: family);
      final files = RegExp('asset: (.*)').allMatches(declared![1]!);
      expect(files, isNotEmpty, reason: family);
      for (final file in files) {
        expect(File(file[1]!).lengthSync(), greaterThan(10000));
      }
      // Slanted letters are part of their family.
      final name = family.replaceAll(' Italic', '');
      expect(licenses, contains(name), reason: family);
    }
  });

  test('a surprise is another design, and only has a photo if there is '
      'one', () {
    final random = Random(1);
    bool isDark(ScheduleDesign design) =>
        Color(design.colors.paper).computeLuminance() < 0.2;
    var design = classicDesign;
    final seen = <String>{};
    var recolored = 0;
    for (var i = 0; i < 1000; i++) {
      final next = surpriseDesign(random, not: design, withPhoto: false);
      expect(next.id, isNot(design.id));
      expect(next.backdrop, isNot(ScheduleBackdrop.photo));
      final template = scheduleDesignOf(next.id)!;
      expect(isDark(next), isDark(template));
      expect(next.copyWith(colors: template.colors), template);
      if (next.colors != template.colors) recolored++;
      seen.add(next.id);
      design = next;
    }
    final photos = scheduleTemplates.where(
      (each) => each.group == ScheduleDesignGroup.photo,
    );
    expect(seen, hasLength(scheduleTemplates.length - photos.length));
    expect(recolored, inInclusiveRange(350, 650));

    expect({
      for (var i = 0; i < 1000; i++)
        surpriseDesign(random, not: design, withPhoto: true).id,
    }, containsAll(photos.map((each) => each.design.id)));
  });

  test("the user's own designs have a short name on one line", () {
    expect(OwnScheduleDesign.cleanName('  My \n week '), 'My week');
    expect(OwnScheduleDesign.cleanName(' \n '), 'My design');
    expect(OwnScheduleDesign.cleanName('x' * 500), hasLength(40));
  });
}
