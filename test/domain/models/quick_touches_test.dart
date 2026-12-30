import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/domain/models/quick_touches.dart';

void main() {
  test('two fingers undo and three redo until changed', () {
    const touches = QuickTouches();
    expect(touches[QuickTouch.twoFingerTap], QuickTouchAction.undo);
    expect(touches[QuickTouch.threeFingerTap], QuickTouchAction.redo);
    expect(touches[QuickTouch.fingerHold], QuickTouchAction.nothing);
    expect(touches.used, {QuickTouch.twoFingerTap, QuickTouch.threeFingerTap});
    expect(touches.isDefault, isTrue);
  });

  test('changes are kept, and going back to the usual forgets them', () {
    final changed = const QuickTouches()
        .withAction(QuickTouch.twoFingerTap, QuickTouchAction.nothing)
        .withAction(QuickTouch.threeFingerSwipeLeft, QuickTouchAction.nextPage);
    expect(changed.used, {
      QuickTouch.threeFingerTap,
      QuickTouch.threeFingerSwipeLeft,
    });

    final read = QuickTouches.fromJson(changed.toJson());
    expect(read, changed);
    expect(read[QuickTouch.threeFingerSwipeLeft], QuickTouchAction.nextPage);

    final back = changed
        .withAction(QuickTouch.twoFingerTap, QuickTouchAction.undo)
        .withAction(QuickTouch.threeFingerSwipeLeft, QuickTouchAction.nothing);
    expect(back.isDefault, isTrue);
  });

  test("touches and actions that can't be read are left out", () {
    final read = QuickTouches.fromJson(const {
      'fourFingerTap': 'undo',
      'fingerHold': 'fly',
      'threeFingerSwipeUp': 'allPages',
    });
    expect(read.used, contains(QuickTouch.threeFingerSwipeUp));
    expect(read[QuickTouch.fingerHold], QuickTouchAction.nothing);
    expect(QuickTouches.fromJson('undo'), const QuickTouches());
  });
}
