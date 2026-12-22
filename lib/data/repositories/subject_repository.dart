import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import '../../domain/models/subject.dart';
import '../database/app_database.dart';

/// Reads and writes the user's subjects, kept as one setting.
class SubjectRepository {
  SubjectRepository(this._db, {this._uuid = const Uuid()});

  final AppDatabase _db;
  final Uuid _uuid;

  /// The setting the subjects are kept in.
  static const key = 'subjects';

  /// The subjects, in the user's order. Emits again when they change.
  Stream<List<Subject>> watchSubjects() => _row()
      .watchSingleOrNull()
      .map((row) => row?.value)
      .distinct()
      .map(_subjectsFrom);

  Future<List<Subject>> subjects() async =>
      _subjectsFrom((await _row().getSingleOrNull())?.value);

  /// Saves [subject]: a new one if its ID is empty, otherwise the subject
  /// with its ID. Returns it as saved.
  Future<Subject> save(Subject subject) async {
    final subjects = await this.subjects();
    final name = Subject.clean(
      subject.name,
      Subject.maxNameLength,
      fallback: 'Untitled',
    );
    final code = Subject.clean(subject.code, Subject.maxCodeLength);
    if (subject.id.isEmpty) {
      if (subjects.length >= Subject.maxSubjects) {
        throw StateError('At most ${Subject.maxSubjects} subjects');
      }
      final added = Subject(
        id: _uuid.v7(),
        name: name,
        color: subject.color,
        code: code,
      );
      await _write([...subjects, added]);
      return added;
    }
    final saved = subject.copyWith(name: name, code: code);
    final index = subjects.indexOf(subject);
    await _write(
      index < 0 ? [...subjects, saved] : ([...subjects]..[index] = saved),
    );
    return saved;
  }

  /// Moves the subject at [from] to [to] in the order.
  Future<void> move(int from, int to) async {
    final subjects = [...await this.subjects()];
    if (from < 0 || from >= subjects.length) return;
    final subject = subjects.removeAt(from);
    subjects.insert(to.clamp(0, subjects.length), subject);
    await _write(subjects);
  }

  /// Deletes the subject [id]. Planner entries for it keep their place
  /// without it; the time studied stays in the totals.
  Future<void> delete(String id) async {
    await _db.transaction(() async {
      await (_db.update(_db.planItems)
            ..where((row) => row.subjectId.equals(id)))
          .write(const PlanItemsCompanion(subjectId: Value(null)));
      await _write([
        for (final subject in await subjects())
          if (subject.id != id) subject,
      ]);
    });
  }

  /// The subjects, for backups.
  Future<List<Object?>> toJson() async => [
    for (final subject in await subjects()) subject.toJson(),
  ];

  /// Adds the subjects in a backup's [json], made by [toJson], that aren't
  /// here. Those here stay as they are.
  Future<void> restore(Object? json) async {
    final here = await subjects();
    final added = [
      for (final subject in Subject.listFromJson(json))
        if (!here.contains(subject)) subject,
    ];
    if (added.isEmpty) return;
    await _write([...here, ...added].take(Subject.maxSubjects).toList());
  }

  SimpleSelectStatement<$SettingsTable, SettingRow> _row() =>
      _db.select(_db.settings)..where((row) => row.key.equals(key));

  Future<void> _write(List<Subject> subjects) => _db
      .into(_db.settings)
      .insertOnConflictUpdate(
        SettingRow(
          key: key,
          value: jsonEncode([for (final subject in subjects) subject.toJson()]),
        ),
      );

  static List<Subject> _subjectsFrom(String? value) {
    if (value == null) return const [];
    try {
      return Subject.listFromJson(jsonDecode(value));
    } on FormatException {
      return const [];
    }
  }
}
