import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/day_reminder.dart';
import '../../domain/models/holiday_settings.dart';
import '../../domain/models/outside_text.dart';
import '../../domain/models/outside_values.dart';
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

  /// The setting the kinds of entry are kept in.
  static const kindsKey = 'plan_kinds';

  /// The setting the user's choices for holidays are kept in.
  static const holidaysKey = 'holidays';

  /// Every entry, earliest first, with its kind as the user has it, and the
  /// holidays if they're shown. Emits again after each change to the
  /// entries, the kinds or the holidays.
  Stream<List<PlanItem>> watchItems() {
    final query = _db.select(_db.planItems)
      ..orderBy([(item) => OrderingTerm.asc(item.startsAt)]);
    return _latest(
      _latest(query.watch(), watchKinds(), _toModels),
      watchHolidays(),
      _withHolidays,
    );
  }

  /// The same, once.
  Future<List<PlanItem>> items() async {
    final query = _db.select(_db.planItems)
      ..orderBy([(item) => OrderingTerm.asc(item.startsAt)]);
    return _withHolidays(
      _toModels(await query.get(), await kinds()),
      await holidays(),
    );
  }

  /// The user's choices for holidays. Emits again when they change.
  Stream<HolidaySettings> watchHolidays() =>
      _settingRow(holidaysKey)
          .watchSingleOrNull()
          .map((row) => row?.value)
          .distinct()
          .map(_holidaysFrom);

  Future<HolidaySettings> holidays() async =>
      _holidaysFrom((await _settingRow(holidaysKey).getSingleOrNull())?.value);

  Future<void> saveHolidays(HolidaySettings settings) => _db
      .into(_db.settings)
      .insertOnConflictUpdate(
        SettingRow(key: holidaysKey, value: jsonEncode(settings.toJson())),
      );

  static HolidaySettings _holidaysFrom(String? value) {
    if (value == null) return const HolidaySettings();
    try {
      return HolidaySettings.fromJson(jsonDecode(value));
    } on FormatException {
      return const HolidaySettings();
    }
  }

  /// [items] with the holidays [settings] show among them, all of them
  /// earliest first.
  List<PlanItem> _withHolidays(List<PlanItem> items, HolidaySettings settings) {
    if (!settings.on) return items;
    final all = <PlanItem>[];
    final holidays = settings.itemsAround(_clock().toLocal()).iterator;
    var more = holidays.moveNext();
    for (final item in items) {
      while (more && !holidays.current.startsAt.isAfter(item.startsAt)) {
        all.add(holidays.current);
        more = holidays.moveNext();
      }
      all.add(item);
    }
    while (more) {
      all.add(holidays.current);
      more = holidays.moveNext();
    }
    return all;
  }

  /// The kinds of entry, in the user's order. Emits again when they change.
  Stream<List<PlanKind>> watchKinds() =>
      _settingRow(kindsKey)
          .watchSingleOrNull()
          .map((row) => row?.value)
          .distinct()
          .map(_kindsFrom);

  Future<List<PlanKind>> kinds() async =>
      _kindsFrom((await _settingRow(kindsKey).getSingleOrNull())?.value);

  /// Saves [kind]: a new kind if its ID is empty, otherwise the kind with
  /// its ID. Returns it as saved.
  Future<PlanKind> saveKind(PlanKind kind) async {
    final kinds = await this.kinds();
    final label = _cleanKindLabel(kind.label);
    if (kind.id.isEmpty) {
      if (kinds.length >= PlanKind.maxKinds) {
        throw StateError('At most ${PlanKind.maxKinds} kinds');
      }
      final added = PlanKind(
        id: _uuid.v7(),
        label: label,
        color: kind.color,
        canBeDone: kind.canBeDone,
        isDeadline: kind.isDeadline,
        isDayOff: kind.isDayOff,
        stopsOnDaysOff: kind.stopsOnDaysOff,
        hidden: kind.hidden,
      );
      await _writeKinds([...kinds, added]);
      return added;
    }
    final saved = kind.copyWith(label: label);
    final index = kinds.indexOf(kind);
    await _writeKinds(
      index < 0 ? [...kinds, saved] : ([...kinds]..[index] = saved),
    );
    return saved;
  }

  /// Moves the kind at [from] to [to] in the order.
  Future<void> moveKind(int from, int to) async {
    final kinds = [...await this.kinds()];
    if (from < 0 || from >= kinds.length) return;
    final kind = kinds.removeAt(from);
    kinds.insert(to.clamp(0, kinds.length), kind);
    await _writeKinds(kinds);
  }

  /// Deletes the kind [id], one the user made; its entries become events.
  /// The built-in kinds can only be hidden.
  Future<void> deleteKind(String id) async {
    if (PlanKind.builtIn.any((kind) => kind.id == id)) return;
    await _db.transaction(() async {
      await (_db.update(
        _db.planItems,
      )..where((row) => row.kind.equals(id))).write(
        PlanItemsCompanion(
          kind: Value(PlanKind.event.id),
          updatedAt: Value(_clock()),
        ),
      );
      await _writeKinds([
        for (final kind in await kinds())
          if (kind.id != id) kind,
      ]);
    });
  }

  /// The kinds, for backups.
  Future<List<Object?>> kindsToJson() async => [
    for (final kind in await kinds()) kind.toJson(),
  ];

  /// Adds the kinds in a backup's [json], made by [kindsToJson], that
  /// aren't here. Those here stay as they are.
  Future<void> restoreKinds(Object? json) async {
    final here = await kinds();
    final added = [
      for (final kind in PlanKind.listFromJson(json))
        if (!here.contains(kind)) kind,
    ];
    if (added.isEmpty) return;
    await _writeKinds([...here, ...added].take(PlanKind.maxKinds).toList());
  }

  SimpleSelectStatement<$SettingsTable, SettingRow> _settingRow(String key) =>
      _db.select(_db.settings)..where((row) => row.key.equals(key));

  Future<void> _writeKinds(List<PlanKind> kinds) => _db
      .into(_db.settings)
      .insertOnConflictUpdate(
        SettingRow(
          key: kindsKey,
          value: jsonEncode([for (final kind in kinds) kind.toJson()]),
        ),
      );

  static List<PlanKind> _kindsFrom(String? value) {
    if (value == null) return PlanKind.builtIn;
    try {
      return PlanKind.listFromJson(jsonDecode(value));
    } on FormatException {
      return PlanKind.builtIn;
    }
  }

  static String _cleanKindLabel(String label) {
    final trimmed = label.trim();
    return trimmed.isEmpty
        ? 'Untitled'
        : firstPart(trimmed, PlanKind.maxLabelLength);
  }

  /// [first]'s and [second]'s latest values, as [combine] makes them, once
  /// both have one, and again each time either changes.
  static Stream<R> _latest<A, B, R>(
    Stream<A> first,
    Stream<B> second,
    R Function(A, B) combine,
  ) {
    late final StreamController<R> controller;
    StreamSubscription<A>? firstSubscription;
    StreamSubscription<B>? secondSubscription;
    (A,)? a;
    (B,)? b;
    void emit() {
      if ((a, b) case ((final a,)?, (final b,)?)) controller.add(combine(a, b));
    }

    controller = StreamController<R>(
      onListen: () {
        firstSubscription = first.listen((value) {
          a = (value,);
          emit();
        }, onError: controller.addError);
        secondSubscription = second.listen((value) {
          b = (value,);
          emit();
        }, onError: controller.addError);
      },
      onPause: () {
        firstSubscription?.pause();
        secondSubscription?.pause();
      },
      onResume: () {
        firstSubscription?.resume();
        secondSubscription?.resume();
      },
      onCancel: () async {
        await firstSubscription?.cancel();
        await secondSubscription?.cancel();
      },
    );
    return controller.stream;
  }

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
      alarm: item.alarm,
      subjectId: item.subjectId,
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

  /// Puts [item], which was deleted, back as it was.
  Future<void> putBack(PlanItem item) =>
      _db.into(_db.planItems).insertOnConflictUpdate(_toRow(item));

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
          row = _withinReach(PlanItemRow.fromJson(entry));
        } on Object {
          continue;
        }
        final here = await (_db.select(
          _db.planItems,
        )..where((item) => item.id.equals(row.id))).getSingleOrNull();
        if (here != null && !row.updatedAt.isAfter(here.updatedAt)) continue;
        final notebookId = row.notebookId;
        final isLinked = notebookIds.contains(notebookId);
        await _db
            .into(_db.planItems)
            .insertOnConflictUpdate(
              (isLinked ? row : row.copyWith(notebookId: const Value(null)))
              // Also what's empty now, such as a reminder that was removed.
              .toCompanion(false),
            );
      }
    });
  }

  /// The longest note kept from a backup, in characters.
  static const _longestNote = 100000;

  /// The longest before an entry a reminder can be, in minutes: a year. For
  /// what lasts all day it can also be later that day.
  static const _longestBefore = 366 * _day;
  static const _day = 24 * 60;

  /// [row] from a backup, with times the phone can count with.
  static PlanItemRow _withinReach(PlanItemRow row) => row.copyWith(
    title: firstPart(row.title, longestName),
    note: firstPart(row.note, _longestNote),
    startsAt: safeTime(row.startsAt),
    endsAt: Value(switch (row.endsAt) {
      final end? => safeTime(end),
      null => null,
    }),
    remindBefore: Value(switch (row.remindBefore) {
      final minutes? => minutes.clamp(
        row.allDay ? 1 - _day : 0,
        _longestBefore,
      ),
      null => null,
    }),
    createdAt: safeTime(row.createdAt),
    updatedAt: safeTime(row.updatedAt),
  );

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
    kind: item.kind.id,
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
    alarm: item.alarm,
    subjectId: item.subjectId,
    createdAt: item.createdAt,
    updatedAt: item.updatedAt,
  );

  static List<PlanItem> _toModels(
    List<PlanItemRow> rows,
    List<PlanKind> kinds,
  ) {
    final byId = {for (final kind in kinds) kind.id: kind};
    return [
      for (final row in rows)
        _toModel(row, byId[row.kind] ?? PlanKind.unknown(row.kind)),
    ];
  }

  static PlanItem _toModel(PlanItemRow row, PlanKind kind) => PlanItem(
    id: row.id,
    title: row.title,
    kind: kind,
    startsAt: row.startsAt.toUtc(),
    endsAt: row.endsAt?.toUtc(),
    allDay: row.allDay,
    repeat: _repeatOf(row),
    notebookId: row.notebookId,
    done: row.done,
    note: row.note,
    remindBefore: switch (row.remindBefore) {
      null => null,
      final minutes when row.allDay => DayReminder.fixed(
        Duration(minutes: minutes),
      ),
      final minutes => Duration(minutes: minutes),
    },
    alarm: row.alarm ?? false,
    subjectId: row.subjectId,
    createdAt: row.createdAt.toUtc(),
    updatedAt: row.updatedAt.toUtc(),
  );
}
