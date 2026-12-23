import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/friend.dart';

void main() {
  test('codes are 3 to 5 letters or digits, in capitals', () {
    expect(FriendName.cleanTag('PH1'), 'PH1');
    expect(FriendName.cleanTag(' ph1 '), 'PH1');
    expect(FriendName.cleanTag('4821'), '4821');
    expect(FriendName.cleanTag('Study'), 'STUDY');
    for (final text in [
      '',
      'PH',
      'PHILIP',
      'PH 1',
      'PH#1',
      'PH-1',
      'ÉTÉ',
      'РН1', // Cyrillic
      '\u{1F984}\u{1F984}\u{1F984}',
      'PH1\nPH2',
    ]) {
      expect(FriendName.cleanTag(text), isNull, reason: text);
    }
  });

  test('knows a number the server gave from a code of their own', () {
    bool given(String tag) =>
        FriendName(id: 'me', name: 'Mia', tag: tag).hasGivenTag;
    expect(given('4821'), isTrue);
    expect(given('PH1'), isFalse);
    expect(given('482'), isFalse);
  });
}
