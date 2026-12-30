import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/reminder_repository.dart';
import 'package:lockin_z/data/repositories/schedule_photo_repository.dart';
import 'package:lockin_z/data/repositories/schedule_repository.dart';
import 'package:lockin_z/data/services/picture_decoder.dart';
import 'package:lockin_z/data/services/picture_gallery.dart';
import 'package:lockin_z/data/services/wallpapers.dart';
import 'package:lockin_z/domain/models/class_schedule.dart';
import 'package:lockin_z/domain/models/own_schedule_design.dart';
import 'package:lockin_z/domain/models/schedule_designs.dart';
import 'package:lockin_z/ui/schedule/drawing/schedule_pen.dart';
import 'package:lockin_z/ui/schedule/view_models/schedule_view_model.dart';

import '../../helpers/alarms.dart';
import '../../helpers/images.dart';
import '../../helpers/photos.dart';
import '../../helpers/reminders.dart';
import '../../helpers/wallpapers.dart';

class _FakeGallery implements PictureGallery {
  final names = <String>[];

  @override
  Future<void> savePng(Uint8List bytes, {required String name}) async {
    names.add(name);
  }
}

/// Can't open any picture, as with a damaged one.
class _NoDecoder extends FakePictureDecoder {
  @override
  Never decode(String path, {required int maxPixels}) =>
      throw StateError('Not a picture');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late ScheduleRepository schedules;
  late _FakeGallery gallery;
  late FakeReminders reminders;
  late FakeAlarms alarms;
  late MemoryImageStore photoStore;
  late FakePhotoPicker picker;
  late FakeWallpapers wallpapers;
  late ScheduleViewModel viewModel;

  /// The screen's view model as it opens, with everything loaded.
  Future<ScheduleViewModel> open({PictureDecoder? decoder}) async {
    final opened = ScheduleViewModel(
      scheduleRepository: schedules,
      plannerRepository: PlannerRepository(db),
      reminderRepository: ReminderRepository(
        reminders,
        alarms: alarms,
        clock: () => DateTime(2026, 8, 10, 9).toUtc(),
      ),
      photoRepository: SchedulePhotoRepository(photoStore),
      photoPicker: picker,
      pictureDecoder: decoder ?? FakePictureDecoder(),
      gallery: gallery,
      wallpapers: wallpapers,
      clock: () => DateTime(2026, 8, 10, 9, 5, 3),
      random: Random(1),
    );
    while (opened.isLoading) {
      await pumpEventQueue();
    }
    return opened;
  }

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    schedules = ScheduleRepository(db);
    gallery = _FakeGallery();
    reminders = FakeReminders();
    alarms = FakeAlarms();
    photoStore = MemoryImageStore();
    picker = FakePhotoPicker();
    wallpapers = FakeWallpapers((1220, 2712));
    viewModel = await open();
  });

  tearDown(() async {
    viewModel.dispose();
    await db.close();
  });

  test('reading the same classes again adds only new ones', () async {
    const load =
        'IT 101\tIntro to Computing\tMTh 7:30-9 am\tCON101A\n'
        'GEC 5\tPurposive Communication\tW 1-3 pm\tACAD201A\n';
    expect(await viewModel.readText(load), (found: 2, added: 2));
    expect(await viewModel.readText(load), (found: 2, added: 0));
    expect(
      await viewModel.readText(
        'GEC 5\tPurposive Communication\tW 1-3 pm\tACAD201A\n'
        'PE 1\tMovement\tS 8-10 am\tGYM\n',
      ),
      (found: 2, added: 1),
    );
    final classes = (await schedules.schedules()).single.classes;
    expect(
      [for (final each in classes) each.code],
      ['IT 101', 'GEC 5', 'PE 1'],
    );
  });

  test('a new schedule is named after its month, as terms differ by '
      'country', () async {
    await viewModel.create();
    expect(viewModel.schedule!.title, 'August 2026');
  });

  test('reads classes as schools elsewhere write them', () async {
    expect(
      await viewModel.readText(
        // As the box to paste in says.
        'BIO 101  Biology  Mon Wed 9:00-10:30 am  Room 12\n'
        'HIS 2  World History  Tuesday 13:00-14:30  B-204\n',
      ),
      (found: 2, added: 2),
    );
    final [biology, history] = viewModel.schedule!.classes;
    expect((biology.code, biology.name), ('BIO 101', 'Biology'));
    expect((history.code, history.name), ('HIS 2', 'World History'));
    final (first, second) = (biology.meetings.single, history.meetings.single);
    expect(first.days, [DateTime.monday, DateTime.wednesday]);
    expect((first.start, first.end), (9 * 60, 10 * 60 + 30));
    expect(first.roomInWords, 'Room 12');
    expect(second.days, [DateTime.tuesday]);
    expect((second.start, second.end), (13 * 60, 14 * 60 + 30));
    expect(second.room, 'B-204');
  });

  test('a saved picture is named after its schedule and the time', () async {
    await viewModel.readText('IT 101\tIntro to Computing\tMTh 7:30-9 am\n');
    viewModel.setTitle('First semester 2026–2027');
    final drawn = <ClassSchedule>[];
    await viewModel.savePicture((schedule, {photo, pixels, zoom = 1}) async {
      drawn.add(schedule);
      return Uint8List(0);
    });
    expect(drawn.single, viewModel.schedule);
    expect(gallery.names, ['First semester 2026-2027 2026-08-10 09.05.03']);
  });

  group('as the wallpaper, the picture', () {
    late (ScheduleSize, (int, int)?) drawn;
    late double drawnFor;

    Future<WallpaperAnswer> set(WallpaperPlace place, {bool phone = true}) =>
        viewModel.setWallpaper(phone: phone, (
          schedule, {
          photo,
          pixels,
          zoom = 1,
        }) async {
          drawn = (schedule.look.size, pixels);
          drawnFor = zoom;
          expect(viewModel.isBusy, isTrue);
          return Uint8List(3);
        }, place);

    test('has the shape of the screen, whatever its own size', () async {
      await viewModel.readText('IT 101\tIntro to Computing\tMTh 7:30-9 am\n');
      await pumpEventQueue();
      expect(viewModel.canSetWallpaper, isTrue);
      expect(await set(WallpaperPlace.lock), WallpaperAnswer.set);
      expect(drawn, (ScheduleSize.phone, (1220, 2712)));
      expect(wallpapers.taken.single.$2, WallpaperPlace.lock);

      final look = viewModel.schedule!.look.copyWith(size: ScheduleSize.paper);
      viewModel.setLook(look);
      await set(WallpaperPlace.both);
      expect(drawn, (ScheduleSize.phone, (1220, 2712)));
      // What was picked for it stays.
      expect(viewModel.schedule!.look.size, ScheduleSize.paper);
    });

    test('is drawn for a phone that cuts its edges off', () async {
      await viewModel.readText('IT 101\tIntro to Computing\tMTh 7:30-9 am\n');
      await set(WallpaperPlace.both);
      expect(drawnFor, 1);
      wallpapers.zoom = 1.1;
      await set(WallpaperPlace.both);
      expect((drawn.$2, drawnFor), ((1220, 2712), 1.1));
    });

    test('is upright on a phone held on its side, not on a tablet', () async {
      await viewModel.readText('IT 101\tIntro to Computing\tMTh 7:30-9 am\n');
      wallpapers.size = (2712, 1220);
      await set(WallpaperPlace.home);
      expect(drawn, (ScheduleSize.phone, (1220, 2712)));

      wallpapers.size = (1920, 1200);
      await set(WallpaperPlace.home, phone: false);
      expect(drawn, (ScheduleSize.tablet, (1920, 1200)));
      wallpapers.size = (1200, 1920);
      await set(WallpaperPlace.home, phone: false);
      expect(drawn, (ScheduleSize.phone, (1200, 1920)));
    });

    test("isn't offered where it can't be one", () async {
      wallpapers = FakeWallpapers();
      viewModel.dispose();
      viewModel = await open();
      await viewModel.readText('IT 101\tIntro to Computing\tMTh 7:30-9 am\n');
      await pumpEventQueue();
      expect(viewModel.canSetWallpaper, isFalse);
      expect(await set(WallpaperPlace.lock), WallpaperAnswer.refused);
      expect(wallpapers.taken, isEmpty);
    });
  });

  test('offers exact times when class reminders could come late', () async {
    reminders.exact = false;
    await viewModel.readText('IT 101\tIntro to Computing\tMTh 7:30-9 am\n');
    expect(viewModel.remindersLate, isFalse);
    await viewModel.addToPlanner(
      firstDay: DateTime(2026, 8, 10),
      lastDay: DateTime(2026, 12, 4),
      remindBefore: const Duration(hours: 1),
    );
    expect(viewModel.remindersLate, isTrue);
    await viewModel.allowExactReminders();
    expect(viewModel.remindersLate, isFalse);
  });

  test('an alarm before each class is one switch, and stays through '
      'changes', () async {
    await viewModel.readText('IT 101\tIntro to Computing\tMTh 7:30-9 am\n');
    await viewModel.addToPlanner(
      firstDay: DateTime(2026, 8, 10),
      lastDay: DateTime(2026, 12, 4),
    );
    expect(alarms.ringing, isEmpty);
    expect(reminders.scheduled, isEmpty);

    // There was no reminder, so half an hour before.
    await viewModel.setAlarm(true);
    expect(viewModel.schedule!.alarm, isTrue);
    expect(alarms.ringing.first.at.toLocal(), DateTime(2026, 8, 13, 7));
    expect(alarms.ringing.first.title, 'Class: Intro to Computing');
    expect(reminders.scheduled, isEmpty);

    // It rings at the class's new time, also when the class came along
    // later, and not for one that's gone.
    final computing = viewModel.schedule!.classes.single;
    await viewModel.saveClass(
      computing.copyWith(
        meetings: [
          const ClassMeeting(weekdays: {2}, start: 600, end: 660),
        ],
      ),
    );
    expect(viewModel.schedule!.alarm, isTrue);
    expect(alarms.ringing.first.at.toLocal(), DateTime(2026, 8, 11, 9, 30));
    await viewModel.readText('PE 1\tDance\tF 1:00-2:00 pm\n');
    expect(alarms.ringing.map((alarm) => alarm.title).toSet(), {
      'Class: Intro to Computing',
      'Class: Dance',
    });
    await viewModel.deleteClass(computing.id);
    await pumpEventQueue();
    expect(alarms.ringing.map((alarm) => alarm.title).toSet(), {
      'Class: Dance',
    });

    await viewModel.setAlarm(false);
    expect(alarms.ringing, isEmpty);
    expect(reminders.scheduled, isNotEmpty);
    await viewModel.removeFromPlanner();
    expect(reminders.scheduled, isEmpty);
  });

  group('the picture', () {
    ScheduleLook look() => viewModel.schedule!.look;

    setUp(() => viewModel.create());

    test('changes are taken back one by one, and made again', () {
      final night = scheduleDesignOf('night')!;
      final soft = scheduleDesignOf('soft')!;
      viewModel
        ..setDesign(night)
        ..setDesign(soft)
        ..setLook(look().copyWith(size: ScheduleSize.square));
      expect((viewModel.canUndo, viewModel.canRedo), (true, false));

      viewModel.undo();
      expect((look().design, look().size), (soft, ScheduleSize.phone));
      viewModel.undo();
      expect(look().design, night);
      viewModel.undo();
      expect(look(), const ScheduleLook());
      expect(viewModel.canUndo, isFalse);
      viewModel.undo();
      expect(look(), const ScheduleLook());

      viewModel
        ..redo()
        ..redo()
        ..redo();
      expect((look().design, look().size), (soft, ScheduleSize.square));
      expect(viewModel.canRedo, isFalse);
    });

    test('a slider moved all the way is one change', () {
      for (var tenths = 1; tenths <= 9; tenths++) {
        viewModel.setDesign(
          look().design.copyWith(corners: tenths / 10),
          part: 'corners',
        );
      }
      viewModel.endPart();
      viewModel.setDesign(look().design.copyWith(corners: 0), part: 'corners');
      viewModel.undo();
      expect(look().design.corners, 0.9);
      viewModel.undo();
      expect(look(), const ScheduleLook());
    });

    test('another schedule has changes of its own', () async {
      viewModel.setDesign(scheduleDesignOf('night')!);
      final first = viewModel.schedule!.id;
      await viewModel.create();
      expect(viewModel.canUndo, isFalse);
      viewModel.show(first);
      viewModel.undo();
      expect(look().design.id, 'night');
    });

    test('a surprise is another design, with the same words', () {
      viewModel.setLook(look().copyWith(heading: 'BSIT 2A', note: 'Go!'));
      final had = {look().design.id};
      for (var i = 0; i < 20; i++) {
        final before = look();
        viewModel.surprise();
        expect(look().design, isNot(before.design));
        expect(look().design.backdrop, isNot(ScheduleBackdrop.photo));
        expect((look().heading, look().note), ('BSIT 2A', 'Go!'));
        had.add(look().design.id);
      }
      expect(had.length, greaterThan(10));
    });

    test('a design is kept with its words, renamed and deleted', () async {
      viewModel
        ..setDesign(scheduleDesignOf('blossom')!.copyWith(corners: 0.1))
        ..setLook(look().copyWith(heading: 'My week', note: ''));
      final saved = (await viewModel.saveDesign('  Pink \n one '))!;
      expect(saved.name, 'Pink one');
      expect(viewModel.ownDesigns, [saved]);
      expect(saved.design.corners, 0.1);
      expect((saved.design.heading, saved.design.note), ('My week', ''));

      await viewModel.renameDesign(saved.id, 'Mine');
      expect(viewModel.ownDesigns.single.name, 'Mine');
      // There the next time too.
      viewModel.dispose();
      await pumpEventQueue();
      viewModel = await open();
      expect(viewModel.ownDesigns.single.design, saved.design);

      await viewModel.deleteDesign(saved.id);
      expect(viewModel.ownDesigns, isEmpty);
      expect(look().design.corners, 0.1);
    });

    test('there is room for so many designs of their own', () async {
      for (var i = 0; i < OwnScheduleDesign.most; i++) {
        expect(await viewModel.saveDesign('Design $i'), isNotNull);
      }
      expect(await viewModel.saveDesign('One more'), isNull);
      expect(viewModel.ownDesigns, hasLength(OwnScheduleDesign.most));
    });

    test('the next schedule starts out looking like the last', () async {
      viewModel
        ..setDesign(scheduleDesignOf('ocean')!)
        ..setLook(
          look().copyWith(
            heading: 'My week',
            subtitle: 'First term',
            size: ScheduleSize.square,
          ),
        );
      await viewModel.create();
      expect(look().design.id, 'ocean');
      expect((look().heading, look().size), ('My week', ScheduleSize.square));
      // About the term before.
      expect(look().subtitle, isNull);
    });

    group("with the user's photo", () {
      late Directory folder;

      setUp(() async {
        folder = await Directory.systemTemp.createTemp('photo');
        final photo = File('${folder.path}/beach.png');
        await photo.writeAsBytes(
          img.encodePng(img.Image(width: 30, height: 60)),
        );
        picker.photo = photo.path;
      });

      tearDown(() => folder.delete(recursive: true));

      test('it goes behind the picture, and is taken back', () async {
        viewModel.setDesign(scheduleDesignOf('blossom')!);
        expect(await viewModel.choosePhoto(), isTrue);
        final id = look().photo!.id;
        expect(look().design.backdrop, ScheduleBackdrop.photo);
        expect(look().design.id, 'blossom');
        expect(viewModel.photo, isA<OpenedPhoto>());
        expect(photoStore.files.keys, ['$id.jpg']);
        // The copy the phone's picker made isn't needed any more.
        expect(picker.forgotten, [picker.photo]);

        final drawn = <OpenedPhoto?>[];
        await viewModel.drawPicture((
          schedule, {
          photo,
          pixels,
          zoom = 1,
        }) async {
          drawn.add(photo);
          return Uint8List(0);
        });
        expect(drawn, [viewModel.photo]);

        viewModel.undo();
        expect((look().photo, viewModel.photo), (null, null));
        expect(look().design, scheduleDesignOf('blossom')!);
        viewModel.redo();
        expect(viewModel.photo, isNotNull);
      });

      test('none is taken if they back out', () async {
        picker.photo = null;
        expect(await viewModel.choosePhoto(), isFalse);
        expect(look(), const ScheduleLook());
        expect(viewModel.canUndo, isFalse);
      });

      test('one that is no picture changes nothing', () async {
        for (final bytes in ['not a picture'.codeUnits, fakeImage(30, 60)]) {
          await File(picker.photo!).writeAsBytes(bytes);
          await expectLater(
            viewModel.choosePhoto(),
            throwsA(isA<NotAPictureException>()),
          );
          expect(look(), const ScheduleLook());
          expect(photoStore.files, isEmpty);
          expect(viewModel.isBusy, isFalse);
        }
        expect(picker.forgotten, [picker.photo, picker.photo]);
      });

      test('one the phone cannot open changes nothing either', () async {
        viewModel.dispose();
        viewModel = await open(decoder: _NoDecoder());
        await expectLater(
          viewModel.choosePhoto(),
          throwsA(isA<NotAPictureException>()),
        );
        expect(look(), const ScheduleLook());
      });

      test('those no picture shows are deleted the next time', () async {
        await viewModel.choosePhoto();
        final first = look().photo!.id;
        await viewModel.choosePhoto();
        final second = look().photo!.id;
        // Kept while the screen is open, to go back to.
        expect(photoStore.files.keys, ['$first.jpg', '$second.jpg']);
        viewModel.undo();
        expect(look().photo!.id, first);
        expect(viewModel.photo, isNotNull);
        viewModel
          ..redo()
          ..dispose();
        await pumpEventQueue();

        viewModel = await open();
        await pumpEventQueue();
        expect(photoStore.files.keys, ['$second.jpg']);
        expect(viewModel.photo, isNotNull);
      });

      test('a picture whose photo is gone shows without it', () async {
        await viewModel.choosePhoto();
        viewModel.dispose();
        await pumpEventQueue();
        viewModel = await open(decoder: _NoDecoder());
        await pumpEventQueue();
        expect(look().photo, isNotNull);
        expect(viewModel.photo, isNull);
        expect(
          await viewModel.drawPicture(
            (_, {photo, pixels, zoom = 1}) async => Uint8List(1),
          ),
          isNotNull,
        );
      });
    });
  });
}
