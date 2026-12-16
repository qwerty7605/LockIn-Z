import 'dart:async';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/notebook_repository.dart';
import 'package:lockin_z/ui/notebooks/view_models/notebook_list_view_model.dart';

void main() {
  late AppDatabase db;
  late NotebookListViewModel viewModel;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    viewModel = NotebookListViewModel(NotebookRepository(db));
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
