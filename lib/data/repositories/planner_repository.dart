import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/plan_item.dart';
import '../database/app_database.dart';

/// Reads and writes planner entries.
class PlannerRepository {
  PlannerRepository(
    this._db, {
    this._uuid = const Uuid(),
    DateTime Function()? clock,
  }) : _clock = clock ?? (() => DateTime.now().toUtc());

  final AppDatabase _db;
  final Uuid _uuid;
  final DateTime Function() _clock;

  /// Every entry, earliest first. Emits again after each change.
  Stream<List<PlanItem>> watchItems() {
    final query = _db.select(_db.planItems)
      ..orderBy([(item) => OrderingTerm.asc(item.startsAt)]);
    return query.watch().map((rows) => rows.map(_toModel).toList());
  }

  Future<List<PlanItem>> items() async => [
    for (final row in await _db.select(_db.planItems).get()) _toModel(row),
  ];

  /// Adds an entry like [item], with a new ID, and returns it.
  Future<PlanItem> add(PlanItem item) async {
    final now = _clock();
    final added = PlanItem(
      id: _uuid.v7(),
      title: _cleanTitle(item.title),
      kind: item.kind,
      startsAt: item.startsAt,
      endsAt: item.endsAt,
      allDay: item.allDay,
      repeatsWeekly: item.repeatsWeekly,
      notebookId: item.notebookId,
      done: item.done,
      note: item.note.trim(),
      remindBefore: item.remindBefore,
      createdAt: now,
      updatedAt: now,
    );
    await _db.into(_db.planItems).insert(_toRow(added));
    return added;
  }

  Future<void> update(PlanItem item) async {
    await (_db.update(
      _db.planItems,
    )..where((row) => row.id.equals(item.id))).write(
      _toRow(
        item.copyWith(
          title: _cleanTitle(item.title),
          note: item.note.trim(),
          updatedAt: _clock(),
        ),
      ).toCompanion(false),
    );
  }

  Future<void> setDone(String id, bool done) async {
    await (_db.update(_db.planItems)..where((row) => row.id.equals(id))).write(
      PlanItemsCompanion(done: Value(done), updatedAt: Value(_clock())),
    );
  }

  Future<void> delete(String id) async {
    await (_db.delete(_db.planItems)..where((row) => row.id.equals(id))).go();
  }

  static String _cleanTitle(String title) {
    final trimmed = title.trim();
    return trimmed.isEmpty ? 'Untitled' : trimmed;
  }

  static PlanItemRow _toRow(PlanItem item) => PlanItemRow(
    id: item.id,
    title: item.title,
    kind: item.kind,
    startsAt: item.startsAt,
    endsAt: item.endsAt,
    allDay: item.allDay,
    repeatsWeekly: item.repeatsWeekly,
    notebookId: item.notebookId,
    done: item.done,
    note: item.note,
    remindBefore: item.remindBefore?.inMinutes,
    createdAt: item.createdAt,
    updatedAt: item.updatedAt,
  );

  static PlanItem _toModel(PlanItemRow row) => PlanItem(
    id: row.id,
    title: row.title,
    kind: row.kind,
    startsAt: row.startsAt.toUtc(),
    endsAt: row.endsAt?.toUtc(),
    allDay: row.allDay,
    repeatsWeekly: row.repeatsWeekly,
    notebookId: row.notebookId,
    done: row.done,
    note: row.note,
    remindBefore: row.remindBefore == null
        ? null
        : Duration(minutes: row.remindBefore!),
    createdAt: row.createdAt.toUtc(),
    updatedAt: row.updatedAt.toUtc(),
  );
}
