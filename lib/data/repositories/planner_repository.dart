import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/plan_item.dart';
import '../../domain/models/repeat.dart';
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
      repeat: item.repeat,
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

  /// Every entry, for backups.
  Future<List<Object?>> toJson() async => [
    for (final row in await _db.select(_db.planItems).get()) row.toJson(),
  ];

  /// Adds the entries from a backup's [json], made by [toJson]. Where an
  /// entry is here already, the one changed last stays. A link to a
  /// notebook that isn't here is dropped, and damaged entries are left out.
  Future<void> restore(Object? json) async {
    if (json is! List<Object?>) return;
    final notebookIds = {
      for (final row in await _db.select(_db.notebooks).get()) row.id,
    };
    await _db.transaction(() async {
      for (final entry in json) {
        if (entry is! Map<String, Object?>) continue;
        final PlanItemRow row;
        try {
          row = PlanItemRow.fromJson(entry);
        } on Object {
          continue;
        }
        final here = await (_db.select(
          _db.planItems,
        )..where((item) => item.id.equals(row.id))).getSingleOrNull();
        if (here != null && !row.updatedAt.isAfter(here.updatedAt)) continue;
        final notebookId = row.notebookId;
        await _db
            .into(_db.planItems)
            .insertOnConflictUpdate(
              notebookId == null || notebookIds.contains(notebookId)
                  ? row
                  : row.copyWith(notebookId: const Value(null)),
            );
      }
    });
  }

  static Repeat? _repeatOf(PlanItemRow row) {
    if (!row.repeatsWeekly) return null;
    final rule = row.repeatRule;
    if (rule == null) return Repeat.weekly;
    try {
      return Repeat.fromJson(jsonDecode(rule)) ?? Repeat.weekly;
    } on FormatException {
      return Repeat.weekly;
    }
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
    repeatsWeekly: item.repeat != null,
    repeatRule: switch (item.repeat) {
      final repeat? => jsonEncode(repeat.toJson()),
      null => null,
    },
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
    repeat: _repeatOf(row),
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
