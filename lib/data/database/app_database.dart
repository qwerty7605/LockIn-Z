import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

part 'app_database.g.dart';

// IDs are UUIDs made on the device, so records stay unique when notebooks
// move between devices. Times are stored in UTC as ISO-8601 text (see
// build.yaml), which keeps text ordering the same as time ordering.

/// A notebook: the top-level item the user creates and names.
@DataClassName('NotebookRow')
class Notebooks extends Table {
  TextColumn get id => text()();
  TextColumn get title => text()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

/// One page of a notebook. Deleting the notebook deletes its pages.
@DataClassName('PageRow')
@TableIndex(name: 'pages_by_notebook', columns: {#notebookId, #position})
class Pages extends Table {
  TextColumn get id => text()();
  TextColumn get notebookId =>
      text().references(Notebooks, #id, onDelete: KeyAction.cascade)();

  /// Zero-based place of the page in its notebook.
  IntColumn get position => integer()();
  DateTimeColumn get createdAt => dateTime()();
  DateTimeColumn get updatedAt => dateTime()();

  @override
  Set<Column> get primaryKey => {id};
}

@DriftDatabase(tables: [Notebooks, Pages])
class AppDatabase extends _$AppDatabase {
  /// Opens the app's database file. Tests pass an in-memory [executor].
  AppDatabase([QueryExecutor? executor])
    : super(executor ?? driftDatabase(name: 'lockin_z'));

  @override
  int get schemaVersion => 1;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    beforeOpen: (details) async {
      // SQLite ignores foreign keys unless each connection turns them on.
      await customStatement('PRAGMA foreign_keys = ON');
    },
  );
}
