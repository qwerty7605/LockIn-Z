import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/app_look.dart';

void main() {
  test('starts light, in the app colors, with words as the phone has '
      'them', () {
    const look = AppLook();

    expect(look.color, isNull);
    expect(look.dark, DarkLook.never);
    expect(look.wordSize, 1);
    expect(look.toJson(), isEmpty);
  });

  test('is saved and read back as it was', () {
    final look = const AppLook()
        .withColor(0xFF2F6FD6)
        .withDark(DarkLook.withPhone)
        .withWordSize(1.15);

    expect(AppLook.fromJson(look.toJson()), look);
    expect(look.withColor(null).color, isNull);
    expect(look.withColor(null).dark, DarkLook.withPhone);
  });

  test('word sizes snap to those offered', () {
    expect(const AppLook().withWordSize(1.4).wordSize, 1.3);
    expect(const AppLook().withWordSize(0.5).wordSize, 0.85);
    expect(const AppLook().withWordSize(1.1).wordSize, 1.15);
  });

  test('keeps what it can of a damaged look', () {
    expect(AppLook.fromJson(null), const AppLook());
    expect(
      AppLook.fromJson({'dark': 'dusk', 'wordSize': 'big'}),
      const AppLook(),
    );
    expect(AppLook.fromJson({'color': 0x2F6FD6}).color, 0xFF2F6FD6);
  });
}
