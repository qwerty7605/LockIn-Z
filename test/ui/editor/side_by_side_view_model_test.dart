import 'dart:ui';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/opened_file_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';
import 'package:lockin_z/domain/models/library.dart';
import 'package:lockin_z/domain/models/notebook_start.dart';
import 'package:lockin_z/domain/models/side_by_side.dart';
import 'package:lockin_z/ui/editor/view_models/side_by_side_view_model.dart';

import '../../helpers/opened_files.dart';

void main() {
  late AppDatabase db;
  late NotebookRepository notebooks;
  late SettingsRepository settings;
  late OpenedFileRepository openedFiles;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    notebooks = NotebookRepository(db);
    settings = SettingsRepository(db);
    openedFiles = OpenedFileRepository(files: FakeOpenedFiles());
  });
  tearDown(() => db.close());

  Future<SideBySideViewModel> open() async {
    final viewModel = SideBySideViewModel(
      notebookRepository: notebooks,
      settingsRepository: settings,
      openedFileRepository: openedFiles,
    );
    addTearDown(viewModel.dispose);
    await pumpEventQueue();
    expect(viewModel.isLoaded, isTrue);
    return viewModel;
  }

  test(
    'shows the line where it is dragged, and keeps where it is left',
    () async {
      await settings.setSideBySide(const SideBySideSettings(share: 0.4));
      final viewModel = await open();
      var changes = 0;
      viewModel.addListener(() => changes++);
      expect(viewModel.settings.share, 0.4);

      viewModel.dragLine(0.6);
      expect((viewModel.lineAt, viewModel.settings.share), (0.6, 0.6));
      // Past the least each gets, it still says where the finger is.
      viewModel.dragLine(0.05);
      expect(viewModel.lineAt, 0.05);
      expect(viewModel.settings.share, SideBySideSettings.leastShare);
      viewModel.letLineGo(keep: false);
      expect((viewModel.lineAt, viewModel.settings.share), (null, 0.4));
      await pumpEventQueue();
      expect((await settings.sideBySide()).share, 0.4);

      viewModel
        ..dragLine(0.7)
        ..letLineGo();
      await pumpEventQueue();
      expect((await settings.sideBySide()).share, 0.7);
      // Letting go again does nothing.
      changes = 0;
      viewModel.letLineGo();
      expect(changes, 0);

      viewModel.evenOut();
      await pumpEventQueue();
      expect((await settings.sideBySide()).share, 0.5);
      expect(changes, 1);
    },
  );

  test('turns them for screens held the same way only', () async {
    final viewModel = await open();
    const upright = Size(800, 1200);
    const sideways = Size(1200, 800);
    viewModel.setStacked(true, room: sideways);
    await pumpEventQueue();
    final saved = await settings.sideBySide();
    expect((saved.stackedOn(upright), saved.stackedOn(sideways)), (true, true));
    viewModel.setStacked(false, room: upright);
    expect(viewModel.settings.stackedOn(upright), isFalse);
    expect(viewModel.settings.stackedOn(sideways), isTrue);
  });

  test('tells which one the user is in, for what other apps share', () async {
    final viewModel = await open();
    openedFiles
      ..openNotebook('biology', viewModel, (_) async {})
      ..openNotebook('chemistry', viewModel, (_) async {});
    var changes = 0;
    viewModel
      ..addListener(() => changes++)
      ..use('biology');
    expect((viewModel.inUse, openedFiles.inUse), ('biology', 'biology'));
    // Nothing moves for that, unless there's room for one only.
    expect(changes, 0);
    viewModel.show('chemistry');
    expect((viewModel.inUse, openedFiles.inUse), ('chemistry', 'chemistry'));
    expect(changes, 1);
  });

  test('offers the other notebooks, not those in Recently deleted', () async {
    final biology = await notebooks.createNotebook('Biology');
    await notebooks.createNotebook('Chemistry');
    final deleted = await notebooks.createNotebook('Physics');
    await notebooks.moveToBin(deleted.id);
    final viewModel = await open();
    final others = await viewModel.othersThan(biology.id);
    expect([for (final each in others.notebooks) each.title], ['Chemistry']);
  });

  group('a new notebook for notes', () {
    test('is named after the one it is for, on the paper picked last, in the '
        'same folder', () async {
      final biology = await notebooks.createNotebook('Biology');
      await settings.setNotebookStart(
        const NotebookStart(paper: PagePaper(style: PaperStyle.grid)),
      );
      final school = Folder(
        id: 'school',
        name: 'School',
        createdAt: DateTime.utc(2026),
      );
      await settings.setLibrary(
        const Library().withFolder(school).withNotebookIn(biology.id, 'school'),
      );
      final viewModel = await open();

      final notes = await viewModel.createNotesFor(biology.id);
      expect(notes.title, 'Notes on Biology');
      expect((await settings.library()).folderOf(notes.id), 'school');
      final page = (await PageRepository(db).getPages(notes.id)).single;
      expect(page.paper.style, PaperStyle.grid);
    });

    test(
      'is on the home screen when the other is, also if that is gone',
      () async {
        final biology = await notebooks.createNotebook('Biology');
        final viewModel = await open();
        final notes = await viewModel.createNotesFor(biology.id);
        expect((await settings.library()).folderOf(notes.id), isNull);
        expect((await viewModel.createNotesFor('gone')).title, 'Notes');
      },
    );
  });
}
