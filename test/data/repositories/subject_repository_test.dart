import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/planner_repository.dart';
import 'package:lockin_z/data/repositories/subject_repository.dart';
import 'package:lockin_z/domain/models/plan_item.dart';
import 'package:lockin_z/domain/models/subject.dart';

void main() {
  late AppDatabase db;
  late SubjectRepository subjects;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    subjects = SubjectRepository(db);
  });
  tearDown(() => db.close());

  test('subjects are added, renamed, moved and kept in order', () async {
    expect(await subjects.subjects(), isEmpty);
    final math = await subjects.save(
      const Subject(
        id: '',
        name: '  Math   21 ',
        color: 0xFF1E5BD8,
        code: ' M21 ',
      ),
    );
    expect(math.id, isNotEmpty);
    expect(math.name, 'Math 21');
    expect(math.code, 'M21');
    final bio = await subjects.save(
      const Subject(id: '', name: 'Biology', color: 0xFF2E7D32),
    );
    await subjects.save(math.copyWith(name: 'Calculus'));
    expect((await subjects.subjects()).map((s) => s.name), [
      'Calculus',
      'Biology',
    ]);
    await subjects.move(1, 0);
    expect(await subjects.subjects(), [bio, math]);
    expect(await subjects.watchSubjects().first, [bio, math]);
  });

  test('deleting a subject unlinks its planner entries', () async {
    final math = await subjects.save(
      const Subject(id: '', name: 'Math', color: 0xFF1E5BD8),
    );
    final now = DateTime.utc(2026, 12, 22);
    await PlannerRepository(db).add(
      PlanItem(
        id: '',
        title: 'Math class',
        kind: PlanKind.lesson,
        startsAt: now,
        subjectId: math.id,
        createdAt: now,
        updatedAt: now,
      ),
    );
    expect((await PlannerRepository(db).items()).single.subjectId, math.id);
    await subjects.delete(math.id);
    expect(await subjects.subjects(), isEmpty);
    expect((await PlannerRepository(db).items()).single.subjectId, isNull);
  });

  test('restoring adds subjects that are missing, and keeps these', () async {
    final math = await subjects.save(
      const Subject(id: '', name: 'Math', color: 0xFF1E5BD8),
    );
    final backup = [
      math.copyWith(name: 'Old name').toJson(),
      const Subject(id: 'bio', name: 'Biology', color: 0xFF2E7D32).toJson(),
      'damaged',
    ];
    await subjects.restore(backup);
    final restored = await subjects.subjects();
    expect(restored.map((s) => s.name), ['Math', 'Biology']);
  });
}
