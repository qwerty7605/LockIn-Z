import 'package:flutter_test/flutter_test.dart';
import 'package:lockin_z/data/services/device_info.dart';
import 'package:lockin_z/domain/models/problem_report.dart';

void main() {
  test("reads the phone's facts as DeviceFacts.kt gives them", () {
    final at = DateTime(2026, 12, 27, 8);
    final facts = DeviceInfo.read({
      'version': '1.0.0',
      'build': 2001,
      'updatedAt': at.millisecondsSinceEpoch,
      'maker': 'Xiaomi',
      'model': '2412DPC0AG',
      'android': '16',
      'memory': 8000000000,
      'freeRoom': 5,
      'closings': [
        {'at': at.millisecondsSinceEpoch, 'reason': 4, 'inUse': true},
        {'at': at.millisecondsSinceEpoch, 'reason': 6, 'inUse': false},
        // The user closed it, or Android updated it.
        {'at': at.millisecondsSinceEpoch, 'reason': 10, 'inUse': true},
        // Its memory was needed: while it was in use, and while it wasn't.
        {'at': at.millisecondsSinceEpoch, 'reason': 3, 'inUse': true},
        {'at': at.millisecondsSinceEpoch, 'reason': 3, 'inUse': false},
      ],
      'crashes': [
        {
          'kind': 'java.lang.IllegalStateException',
          'part': 'Android',
          'places': ['a.b.c:1'],
          'at': at.millisecondsSinceEpoch,
        },
      ],
    });

    expect(facts.system, 'Android 16');
    expect(facts.model, 'Xiaomi 2412DPC0AG');
    expect(facts.appVersion, '1.0.0 (2001)');
    expect(facts.updatedAt, at);
    expect(facts.memory, 8000000000);
    expect(facts.freeRoom, 5);
    expect(facts.closings, [
      (at: at, reason: ClosingReason.crash),
      (at: at, reason: ClosingReason.stuck),
      (at: at, reason: ClosingReason.noMemory),
    ]);
    expect(facts.crashes.single.kind, 'java.lang.IllegalStateException');
    expect(facts.crashes.single.places, ['a.b.c:1']);
  });

  test("doesn't say the maker twice", () {
    String? model(String? maker, String? model) =>
        DeviceInfo.read({'maker': maker, 'model': model}).model;

    expect(model('HUAWEI', 'Huawei P60'), 'Huawei P60');
    expect(model('samsung', 'SM-X200'), 'samsung SM-X200');
    expect(model(null, 'SM-X200'), 'SM-X200');
    expect(model('samsung', null), 'samsung');
    expect(model(null, null), isNull);
  });
}
