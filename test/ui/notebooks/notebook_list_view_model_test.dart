import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/data/repositories/page_repository.dart';
import 'package:lockin_z/data/repositories/pdf_repository.dart';
import 'package:lockin_z/ui/notebooks/view_models/notebook_list_view_model.dart';

import '../../helpers/pdf.dart';
import '../../helpers/recording.dart';

void main() {
  late AppDatabase db;
  late MemoryPdfStore pdfStore;
  late FakeRecordingParts recordingParts;
  late NotebookListViewModel viewModel;

  NotebookListViewModel open({PdfRepository? pdfRepository}) =>
      NotebookListViewModel(
        notebookRepository: NotebookRepository(db),
        pdfRepository:
            pdfRepository ??
            PdfRepository(db, pdfStore, reader: FakePdfReader()),
        recordingRepository: recordingParts.repository(db),
      );

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    pdfStore = MemoryPdfStore();
    recordingParts = FakeRecordingParts();
    viewModel = open();
  });

  tearDown(() async {
    viewModel.dispose();
    await db.close();
  });

  test('starts loading, then shows an empty list', () async {
    expect(viewModel.isLoading, isTrue);

    await _nextChange(viewModel);

    expect(viewModel.isLoading, isFalse);
    expect(viewModel.hasError, isFalse);
    expect(viewModel.notebooks, isEmpty);
  });

  test('follows creates, renames and deletes', () async {
    await _nextChange(viewModel);

    var changed = _nextChange(viewModel);
    final notebook = await viewModel.createNotebook('Biology');
    await changed;
    expect(viewModel.notebooks.single.title, 'Biology');

    changed = _nextChange(viewModel);
    await viewModel.renameNotebook(notebook.id, 'Biology 101');
    await changed;
    expect(viewModel.notebooks.single.title, 'Biology 101');

    changed = _nextChange(viewModel);
    await viewModel.deleteNotebook(notebook.id);
    await changed;
    expect(viewModel.notebooks, isEmpty);
  });

  test('imports a PDF as a notebook named after the file', () async {
    await _nextChange(viewModel);
    final states = <bool>[];
    viewModel.addListener(() => states.add(viewModel.isImporting));

    final notebook = await viewModel.importPdf(
      '/Download/Week 1.pdf',
      fileName: 'Week 1.pdf',
    );

    expect(notebook!.title, 'Week 1');
    expect(states.first, isTrue);
    expect(viewModel.isImporting, isFalse);
    final pages = await PageRepository(db).getPages(notebook.id);
    expect(pages.single.pdf, isNotNull);
    expect(pdfStore.files.values, ['/Download/Week 1.pdf']);
  });

  test('returns nothing for files that are not PDFs', () async {
    viewModel.dispose();
    viewModel = open(
      pdfRepository: PdfRepository(db, pdfStore, reader: FakePdfReader(null)),
    );

    final notebook = await viewModel.importPdf('/a.pdf', fileName: 'a.pdf');

    expect(notebook, isNull);
    expect(viewModel.isImporting, isFalse);
    expect(pdfStore.files, isEmpty);
  });

  test('deleting a notebook deletes its PDF', () async {
    final kept = await viewModel.importPdf('/a.pdf', fileName: 'a.pdf');
    final deleted = await viewModel.importPdf('/b.pdf', fileName: 'b.pdf');

    await viewModel.deleteNotebook(deleted!.id);

    final keptPage = (await PageRepository(db).getPages(kept!.id)).single;
    expect(pdfStore.files.keys, [keptPage.pdf!.fileId]);
  });

  test('deleting a notebook deletes its recordings', () async {
    final notebooks = NotebookRepository(db);
    final kept = await notebooks.createNotebook('Kept');
    final deleted = await notebooks.createNotebook('Deleted');
    final recordings = recordingParts.repository(db);
    final keptRecording = await recordings.startRecording(kept.id);
    await keptRecording.stop();
    await (await recordings.startRecording(deleted.id)).stop();

    await viewModel.deleteNotebook(deleted.id);

    expect(recordingParts.store.files, {
      '/recordings/${keptRecording.recording.id}.m4a',
    });
  });
}

/// Completes the next time [notifier] notifies its listeners.
Future<void> _nextChange(ChangeNotifier notifier) {
  final completer = Completer<void>();
  void listener() {
    notifier.removeListener(listener);
    completer.complete();
  }

  notifier.addListener(listener);
  return completer.future;
}
