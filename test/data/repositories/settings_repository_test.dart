import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/database/app_database.dart';
import 'package:lockin_z/data/repositories/settings_repository.dart';

void main() {
  late AppDatabase db;
  late SettingsRepository settings;

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    settings = SettingsRepository(db);
  });

  tearDown(() => db.close());

  test('fingers draw and no pen is known at first', () async {
    expect(await settings.drawWithFinger(), isTrue);
    expect(await settings.penDetected(), isFalse);
  });

  test('remembers changes', () async {
    await settings.setDrawWithFinger(false);
    await settings.setPenDetected();

    final reopened = SettingsRepository(db);
    expect(await reopened.drawWithFinger(), isFalse);
    expect(await reopened.penDetected(), isTrue);
  });
}
