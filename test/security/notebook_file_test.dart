// Trying this much takes a while, and longer beside other tests.
@Timeout(Duration(minutes: 5))
library;

import 'dart:convert';
import 'dart:ui';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/database/notebook_data.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/domain/models/outside_values.dart';
import 'package:lockin_z/domain/models/page_paper.dart';
import 'package:lockin_z/ui/editor/view_models/editor_view_model.dart';
import 'package:lockin_z/ui/editor/widgets/paper_painter.dart';

import '../helpers/database.dart';
import '../helpers/editor.dart';
import '../helpers/hostile_notebook.dart';

/// A notebook file can come from anyone, with anything in it.
void main() {
  Object? copyOf(Object? json) => jsonDecode(jsonEncode(json));

  test(
    'any value anywhere in a notebook file is refused, or made safe',
    () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final pages = PageRepository(db);
      final good = goodNotebook();
      void check(double value, double most, String where) {
        if (!(value.abs() <= most)) fail('$where: $value');
      }

      var taken = 0;
      for (final place in placesIn(good)) {
        for (final MapEntry(key: name, :value) in hostileValues.entries) {
          final where = '${place.join('.')} with $name';
          final json = copyOf(good)! as Map<String, Object?>;
          spoil(json, place, value);
          final NotebookData data;
          try {
            data = NotebookData.fromJson(jsonBytes(json), hostileId(1));
          } on FormatException {
            continue;
          }
          taken++;
          await db.delete(db.notebooks).go();
          await data.insert(db, withAudio: {hostileId(4)});
          for (final page in await pages.getPages(hostileId(1))) {
            check(page.width, longestPageSide, where);
            check(page.height, longestPageSide, where);
            expect(page.width > 0 && page.height > 0, isTrue, reason: where);
            for (final stroke in await pages.getStrokes(page.id)) {
              check(stroke.width, thickestInk, where);
              for (final point in stroke.points) {
                check(point.x, farthestPlace, where);
                check(point.y, farthestPlace, where);
              }
            }
            for (final image in await pages.getImages(page.id)) {
              check(image.x, farthestPlace, where);
              check(image.y, farthestPlace, where);
              check(image.width, farthestPlace, where);
              check(image.height, farthestPlace, where);
            }
            for (final text in await pages.getTexts(page.id)) {
              check(text.x, farthestPlace, where);
              check(text.fontSize, farthestPlace, where);
              // Half an emoji can't be written, nor shown.
              final written = utf8.decode(utf8.encode(text.content));
              expect(written, text.content, reason: where);
            }
          }
        }
      }
      // Or nothing would have been tried.
      expect(taken, greaterThan(500));
    },
  );

  group('the worst notebook that still opens can be shown, with', () {
    for (final MapEntry(key: name, :value) in hostileValues.entries) {
      testWidgetsWithDatabase('$name wherever it can be', (tester, db) async {
        var json = goodNotebook();
        for (final place in leavesIn(json).toList()) {
          final worse = copyOf(json)! as Map<String, Object?>;
          if (valueAt(worse, place) == null) continue;
          spoil(worse, place, value);
          try {
            NotebookData.fromJson(jsonBytes(worse), hostileId(1));
            json = worse;
          } on FormatException {
            // Refused there.
          }
        }
        await NotebookData.fromJson(
          jsonBytes(json),
          hostileId(1),
        ).insert(db, withAudio: {hostileId(4)});

        await pumpEditor(tester, db, hostileId(1));

        expect(find.text("Couldn't open this notebook."), findsNothing);
        await tester.pumpWidget(const SizedBox());
        await tester.pump(const Duration(seconds: 1));
      });
    }
  });

  test('planner pages show whatever their own description says', () {
    const size = Size(595, 842);
    var drawn = 0;
    for (final (index, kind) in PlannerPageKind.values.indexed) {
      final good = copyOf(
        PlannerTemplate(
          kind: kind,
          date: DateTime(2026, 12, 20),
          start: DateTime(2026, 8),
          hasDays: true,
          binder: true,
          rainbow: true,
          side: PlannerSide.left,
          clock24: true,
          section: 'thesis',
          day: const DayPageLayout(firstHour: 5, lastHour: 21),
          tabs: const [
            PlannerTab(id: 'thesis', name: 'Thesis', color: 0xFFD9597F),
          ],
        ).toJson(),
      );
      final places = placesIn(good).toList();
      for (final (at, place) in places.indexed) {
        for (final (n, value) in hostileValues.values.indexed) {
          // Each kind of page has a share of them, all in all every one.
          if ((at + n) % PlannerPageKind.values.length != index) continue;
          final json = copyOf(good)! as Map<String, Object?>;
          spoil(json, place, value);
          final template = PageRepository.templateFromSql(jsonEncode(json));
          if (template == null) continue;
          final recorder = PictureRecorder();
          final canvas = Canvas(recorder);
          PaperPainter(
            PagePaper(template: template),
            pageSize: size,
          ).paint(canvas, size);
          PlannerEntriesPainter(
            template,
            ValueNotifier(const PlannerFill()),
            pageSize: size,
          ).paint(canvas, size);
          recorder.endRecording().dispose();
          drawn++;
        }
      }
    }
    expect(drawn, greaterThan(100));
    expect(PageRepository.templateFromSql('not JSON'), isNull);
    expect(PageRepository.templateFromSql('[' * 100000), isNull);
  });
}
